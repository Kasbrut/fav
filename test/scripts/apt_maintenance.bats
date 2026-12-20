# The worker is an immutable app asset. These tests run without root or APT.
setup() {
  export APT_WORKER="$BATS_TEST_DIRNAME/../../lib/assets/maintenance/apt.py"
}

@test "APT worker accepts the exact reviewed plan only once and expires it" {
  python3 -IBS - "$APT_WORKER" "$BATS_TEST_TMPDIR" <<'PY'
import base64, json, os, sys, time
from pathlib import Path
from unittest.mock import patch
src = Path(sys.argv[1]).read_bytes()
ns = {"__name__": "library"}
exec(compile(src, sys.argv[1], "exec"), ns)
root = Path(sys.argv[2]) / "test"
root.mkdir(mode=0o700)
ns.update(ROOT=root, WORKER=root/"worker", STATUS=root/"status", active=lambda: False)
started = []
ns["call"] = lambda *cmd: started.append(cmd)
request = dict(action="prepare", id="a", system=False)
plan = {"sudo": ["1","2"]}
def save(age):
    ns["store"](dict(request=request, plan=plan, state="ready",
                     created=time.monotonic()-age))
def send(**changes):
    body = dict(request, action="apply", digest=ns["hashlib"].sha256(
        b'{"sudo":["1","2"]}').hexdigest())
    body.update(changes)
    ns["launch"](base64.b64encode(src), base64.b64encode(json.dumps(body).encode()))
with patch.object(os, "stat", wraps=os.stat) as stat:
    original = stat._mock_wraps
    def owned(*args, **kwargs):
        result = original(*args, **kwargs)
        values = list(result)
        values[4] = 0
        return os.stat_result(values)
    stat.side_effect = owned
    save(601)
    send()
    save(0)
    send(id="b")
    send(system=True)
    send(digest="wrong")
    assert not started
    send()
    send()
    assert len(started)==1 and started[0][0]=="systemd-run"
PY
}

@test "APT maintenance leaves existing operations and lock files intact" {
  python3 -IBS - "$APT_WORKER" "$BATS_TEST_TMPDIR" <<'PY'
import sys
from pathlib import Path
from contextlib import ExitStack
ns = {"__name__":"library"}
exec(Path(sys.argv[1]).read_text(), ns)
lock = Path(sys.argv[2]) / "lock"
lock.write_text("unchanged")
with ExitStack() as stack:
    ns["exclusive"](stack, lock)
    try:
        ns["exclusive"](stack, lock)
    except ns["Blocked"] as reason:
        assert str(reason) == "busy"
    else:
        raise AssertionError("concurrent lock accepted")
with ExitStack() as stack:
    ns["exclusive"](stack, lock)
assert lock.read_text()=="unchanged"
PY
}
