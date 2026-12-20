"""One transient, root-owned APT transaction per host. Never retry a commit."""
import base64
from contextlib import ExitStack
import fcntl
import hashlib
import json
import os
from pathlib import Path
import platform
import re
import subprocess
import sys
import time

ROOT = Path("/run/fav-apt")
STATUS = ROOT / "status"
UNIT = "fav-apt.service"
WORKER = ROOT / "worker.py"


def call(*args, timeout=15):
    return subprocess.check_output(args, timeout=timeout, text=True).strip()


def store(data):
    tmp = ROOT / "next"
    tmp.write_text(json.dumps(data, separators=(",", ":")))
    tmp.replace(STATUS)


def active():
    return call("systemctl", "show", UNIT, "-p", "ActiveState",
                "--value") not in ("inactive", "failed")


def launch(encoded, payload):
    """Serialize acceptance. An apply consumes a matching prepared id once."""
    request = json.loads(base64.b64decode(payload))
    digest = request.pop("digest", None)
    os.umask(0o077)
    ROOT.mkdir(mode=0o700, exist_ok=True)
    if ROOT.is_symlink() or ROOT.stat().st_uid or ROOT.stat().st_mode & 0o077:
        raise PermissionError()
    with (ROOT / "lock").open("a") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        running = active()
        last = json.loads(STATUS.read_text()) if STATUS.exists() else {"state": "idle"}
        if request["action"] == "status":
            if "interface" in request and any(
                last.get("request", {}).get(k) != request[k]
                for k in ("key", "interface", "port", "release")
            ):
                print('{"state":"idle"}')
                return
            if last["state"] in ("preparing", "applying") and not running:
                last["state"] = "unknown"
            print(json.dumps(last))
            return
        if running:
            print('{"state":"busy"}')
            return
        if request["action"] == "prepare":
            data = {"request": request, "state": "preparing"}
        elif (request["action"] == "apply" and last["state"] == "ready"
              and last["request"] == dict(request, action="prepare")
              and digest == hashlib.sha256(json.dumps(
                  last["plan"], separators=(",", ":")).encode()).hexdigest()
              and 0 <= time.monotonic() - last["created"] <= 600):
            data = dict(last, state="applying")
        else:
            print('{"state":"changed"}')
            return
        WORKER.write_bytes(base64.b64decode(encoded))
        store(data)
        call("systemd-run", "--quiet", "--collect", "--unit=" + UNIT,
             "--property=Type=exec", "/usr/bin/python3", "-I", str(WORKER))
        print(json.dumps(data))


class Blocked(Exception):
    pass


def require(condition, reason="changed"):
    if not condition:
        raise Blocked(reason)


def exclusive(stack, path):
    fd = os.open(path, os.O_CREAT | os.O_WRONLY | os.O_NOFOLLOW, 0o600)
    stack.callback(os.close, fd)
    try:
        fcntl.flock(fd, fcntl.LOCK_EX | fcntl.LOCK_NB)
    except BlockingIOError as exc:
        raise Blocked("busy") from exc


def health(request):
    iface = request["interface"]
    require(re.fullmatch(r"[a-zA-Z0-9_][a-zA-Z0-9_.-]{0,14}", iface))
    require(int(Path("/sys/class/net", iface, "flags").read_text(), 16) & 1,
            "health")
    require(call("wg", "show", iface, "public-key") == request["key"]
            and call("wg", "show", iface, "listen-port") == str(request["port"]),
            "health")
    services = {unit for unit in ("ssh.service", "ssh.socket", "fail2ban.service",
                                   "wg-quick@" + iface + ".service")
                if call("systemctl", "show", unit, "-p", "ActiveState",
                        "--value") == "active"}
    require(services & {"ssh.service", "ssh.socket"}, "health")
    if "fail2ban" in request["packages"]:
        require("fail2ban.service" in services, "health")
        try:
            call("fail2ban-client", "status", "sshd")
        except subprocess.SubprocessError as exc:
            raise Blocked("health") from exc
    failed = set(call("systemctl", "--failed", "--no-legend", "--plain",
                      "--no-pager").splitlines())
    return services, failed, set(call("wg", "show", iface, "peers").split())


def resolve(cache, request, apt_pkg):
    require(not cache.broken_count and not cache.get_changes())
    if request["system"]:
        cache.upgrade(dist_upgrade=False)
    else:
        for name in request["packages"]:
            if name not in cache or not cache[name].is_installed:
                continue
            pkg = cache[name]
            if pkg.is_upgradable:
                require(pkg._pkg.selected_state != apt_pkg.SELSTATE_HOLD, "held")
                pkg.mark_install(auto_fix=False, auto_inst=False, from_user=False)
    require(not cache.broken_count)
    plan = {}
    for pkg in cache.get_changes():
        require(pkg.marked_upgrade and not pkg.marked_delete and pkg.is_installed
                and pkg.candidate and pkg.candidate.downloadable
                and pkg._pkg.selected_state != apt_pkg.SELSTATE_HOLD
                and apt_pkg.version_compare(pkg.candidate.version, pkg.installed.version) > 0
                and (request["system"] or pkg.name in request["packages"]))
        plan[pkg.name] = [pkg.installed.version, pkg.candidate.version]
    require(len(plan) <= 512 and len(json.dumps(plan)) <= 65536)
    return dict(sorted(plan.items()))


def run(data):
    import apt
    import apt_pkg
    request = data["request"]
    release = platform.freedesktop_os_release()
    require([release["ID"], release["VERSION_ID"]] == request["release"])
    before, failed, peers = health(request)
    require(not call("dpkg", "--audit"))
    preparing = data["state"] == "preparing"
    if preparing:
        call("apt-get", "-q", "-o", "APT::Update::Error-Mode=any",
             "-o", "Acquire::Retries=1", "-o", "Acquire::http::Timeout=20",
             "update", timeout=240)
    # Keep the dpkg frontend lock from resolution through the commit of
    # precisely this depcache. Never parse a second plan in a shell.
    apt_pkg.init()
    apt_pkg.config.set("DPkg::Options::", "--force-confold")
    try:
        lock = apt_pkg.SystemLock()
        with lock:
            require(not call("dpkg", "--audit"))
            with apt.Cache() as cache:
                plan = resolve(cache, request, apt_pkg)
                if preparing:
                    data.update(plan=plan, created=time.monotonic())
                    return "ready" if plan else "empty"
                require(plan and plan == data["plan"])
                require(time.monotonic() - data["created"] <= 600)
                data["committing"] = True
                store(data)
                require(cache.commit(allow_unauthenticated=False), "unknown")
    except apt_pkg.Error as exc:
        if "lock" in str(exc).lower() and not data.get("committing"):
            raise Blocked("busy") from exc
        raise
    with apt.Cache() as cache:
        require(not cache.broken_count and all(
            cache[name].installed and cache[name].installed.version == versions[1]
            for name, versions in plan.items()), "unknown")
    require(not call("dpkg", "--audit"), "unknown")
    after, now_failed, current_peers = health(request)
    require(before <= after and now_failed <= failed and peers == current_peers, "health")
    return "reboot" if Path("/run/reboot-required").exists() else "done"


def worker():
    os.environ.update(LC_ALL="C", DEBIAN_FRONTEND="noninteractive", NEEDRESTART_MODE="l")
    data = json.loads(STATUS.read_text())
    result = "unknown"
    try:
        iface = data["request"]["interface"]
        require(re.fullmatch(r"[a-z_][a-z0-9_-]{0,14}", iface))
        # Follow the same lock order as provisioning and teardown. Peer
        # operations use the per-interface WireGuard lock independently.
        with ExitStack() as stack:
            state = Path("/var/lib/wg-installer")
            state.mkdir(mode=0o750, exist_ok=True)
            exclusive(stack, state / ".wg-installer.lock")
            exclusive(stack, state / (".wg-installer-" + iface + ".lock"))
            exclusive(stack, Path("/etc/wireguard") / (iface + ".lock"))
            result = run(data)
    except Blocked as exc:
        result = str(exc)
    except Exception:
        result = "unknown" if data.get("committing") else "failed"
        raise
    finally:
        data["state"] = result
        store(data)


if __name__ == "__main__":
    if len(sys.argv) == 1:
        worker()
    else:
        launch(*sys.argv[1:])
