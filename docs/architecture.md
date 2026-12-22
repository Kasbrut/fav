# Architecture

FAV is a Flutter application for provisioning and managing a WireGuard server
over SSH. The application targets Android and iOS first, and also carries
desktop platform projects for macOS, Linux and Windows.

## Project layout

The codebase is feature-first and layered. Within a feature, dependencies point
inward:

```
presentation -> application -> domain <- data
```

- `presentation` contains screens and widgets.
- `application` contains Riverpod controllers and orchestration of use cases.
- `domain` contains entities, value objects and repository interfaces; it does
  not depend on Flutter.
- `data` contains SSH, persistence, asset and repository implementations.

Shared concerns live under `lib/core/`: routing, persistence, cryptography,
error mapping, logging, theming and reusable widgets.

## Provisioning flow

The app connects to a Debian or Ubuntu server over SSH, uploads an
integrity-checked bundle of shell scripts, and starts the installer in detached
mode. The installer writes a JSON state file, an exit file and a log on the
server. The app polls those files, so it can show progress and recover a run
after a connection loss or app restart.

The installer is split into small numbered modules. It creates or uses a
management account, configures WireGuard and forwarding, installs optional
monitoring, and can apply optional SSH hardening. Peer creation and revocation,
monitoring and server teardown are separate SSH-driven operations.

## Local data

FAV stores server metadata, runs, peer metadata, monitoring events and editable
script overrides in encrypted Hive boxes. The encryption key is kept in the
operating system's secure storage. SSH private keys and generated client
profiles are also stored through secure-storage-backed repositories rather than
in the normal database.

Server login passwords are requested for the operation that needs them and are
not saved as application data. A new management-user password can temporarily
exist in the remote install parameters while provisioning is in progress; the
installer removes those parameters immediately after reading them.

## Tests and automation

The `test/` tree contains Dart unit and widget tests. The installer and peer
shell scripts are covered by BATS tests in `test/scripts/`. GitHub Actions runs
formatting, static analysis, Dart tests and the BATS suite. See
[testing.md](testing.md) for the local verification workflow.

## Installation stages

| Module | Responsibility |
| --- | --- |
| 00 probe | Reject unsupported distribution IDs or kernels |
| 10 install packages | Install WireGuard tools, iptables and sudo through APT |
| 20 create user | Optional management account, sudo membership and initial password |
| 25 / 26 deploy keys | App public key and optional user public keys |
| 30 generate keys | Server key and first-client keys |
| 40 write configuration | Back up existing config; write interface, first peer and firewall hooks |
| 50 / 60 networking | Enable IPv4 forwarding and runtime NAT/FORWARD rules |
| 70 / 80 services | Start WireGuard; optionally install/configure fail2ban |
| 90 / 99 completion | Check service/port health and generate the first profile |

`ConfigEnvWriter` renders escaped parameters; the contract is documented in
[the provisioner reference](../lib/features/install/data/provisioner/README.md).
Root/password SSH restrictions run afterwards through separate verified
sessions, not inside the detached account-creation module. Monitoring and
teardown also have separate application services.

The orchestrator serializes installer runs with a server lock, writes state
atomically and records its exit status. The app polls state/exit files with a
bounded retry budget. Post-install work can still fail after the detached
installer completes; controllers expose these outcomes separately.

## Persistence and ownership

| Store | Contents |
| --- | --- |
| `servers` | Addresses, usernames, metadata, installed options and key references |
| `runs` | Run IDs, progress, timestamps and recovery information |
| `peers` | Labels, addresses and public-key metadata |
| `monitoring_events` | Peer connection history with seven-day retention |
| `diagnostics_v1` | Typed events retained for up to seven days within a 10 MiB budget |
| `scripts` | User-edited overrides |
| `preferences` | Theme, language, app lock and recent error codes |
| Secure storage | Database encryption key, app SSH key seeds, host-key pins and client profiles |

Controllers own short-lived SSH connections or explicitly transfer them to a
polling/terminal controller. Passwords must not enter persisted entities,
provider state intended for long-term retention, command-line arguments or
logs. Teardown retries ask for a new password.

## Package observations

FAV reads the installed versions of the explicit installation packages before
staging and on the terminal SSH poll, including unsuccessful runs. The filter
runs on the server. It includes fail2ban only when hardening was requested.
These observations use the existing encrypted run history. Legacy, partial
or unreadable data means unknown. A package that appeared between observations
could also have been installed by another process. This history alone must
never authorize package updates or removal.

## Package maintenance

The read-only package check uses the server’s existing indexes. Preparing a
plan is a separate privileged operation. The helper in
[`lib/assets/maintenance/apt.py`](../lib/assets/maintenance/apt.py) refreshes
the indexes and resolves the chosen scope. Applying the plan requires another
confirmation. The worker checks the plan under lock and refuses a changed or
expired proposal. The latest operation record lives in `/run/fav-apt` until
replaced or lost at reboot. See the [operator guide](user-guide.md#server-updates).

## Diagnostic journal

[`DiagnosticJournal`](../lib/core/diagnostics/diagnostic_journal.dart) accepts
typed events and serializes writes, reads, pruning and erasure. It decodes a
snapshot in one pass, yielding periodically while keeping queued operations
in order. The preview and ZIP share the same selection. Remote command output
and free-form log messages are excluded. Review the
[storage and export boundaries](security-model.md#credentials-and-keys)
before adding an event type.

## Script integrity and portability

The installer/monitor/teardown bundle and peer scripts have separate SHA-256
baselines (`script_integrity.dart` and `peer_script_source.dart`). Refresh the
appropriate baseline after reviewing any script change; tests compare actual
asset bytes. `.gitattributes` forces LF on shell assets so Windows checkouts
produce the same hashes and executable scripts as Linux/macOS.

All 15 numbered installer modules ship once under `common/modules/`.
Each retains its `modules/<filename>` upload path and original storage ID.
For example, the physical asset `common/modules/10_install_pkgs.sh` maps to
`modules/10_install_pkgs.sh` for upload and existing shared overrides.
The editor also exposes distribution and release paths. These are local
overrides with distinct IDs, never additional executable files on the server.
For example, Debian 13 uses its own customization, then the Debian one,
then the shared one, then the verified original. A selected customization
pending review blocks staging. Removing a scoped customization restores
inheritance. Unrecognized backup keys remain inactive.

New installations verify the release on the active SSH connection and again
after reinstall confirmation. The run stores the selected ID and VERSION_ID
for recovery alongside the effective bundle hash. Older runs without a target
continue to resolve only shared scripts. SSH recovery stays outside this
selection mechanism.

Keep platform-specific I/O behind injected services (SSH, secure storage,
sharing, device authentication). Tests use fakes; native plugin behaviour needs
platform smoke testing. `local_auth` does not implement Linux authentication,
and unsigned Apple builds cannot verify the configured Keychain entitlements.
