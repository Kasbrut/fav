import 'package:fav/core/diagnostics/installer_step_key.dart';
import 'package:fav/core/errors/app_exception.dart';
import 'package:logger/logger.dart';
import 'package:meta/meta.dart';

/// Which APT operation produced an observation. A status read must never
/// appear to be a new installation.
enum AptPhase {
  /// Read-only package check for the FAV catalog.
  check,

  /// Separate read-only simulation of system upgrades.
  systemPreview,

  /// Refresh indexes and prepare a proposal.
  prepare,

  /// Apply a reviewed proposal and check the result.
  apply,

  /// Recover the last server-side status without performing an update.
  status,
}

/// Closed list of application events. Never derive names from remote output.
enum DiagnosticKind {
  /// An application error was reported to the user.
  errorReported(Level.error),

  /// A remote installer step started.
  remoteStepRunning,

  /// A remote installer step finished.
  remoteStepDone,

  /// The installer skipped this step.
  remoteStepSkipped,

  /// The installer reported a failed step.
  remoteStepError(Level.error),

  /// At least one new warning appeared in installer state.
  remoteWarning(Level.warning),

  /// No installation in progress.
  installIdle,

  /// Installation preflight or staging started.
  installPreparing,

  /// The connected host matches the planned installation release.
  installTargetVerified,

  /// Effective script selection passed integrity and review checks.
  installScriptsSelected,

  /// Waiting for explicit reinstall confirmation.
  installConfirmation,

  /// An existing installation run is being resumed.
  installResuming,

  /// Polling the installer.
  installRunning,

  /// Verifying access before disabling root login.
  installAntiLockout,

  /// Applying optional hardening.
  installHardening,

  /// The main installer finished successfully.
  installSucceeded,

  /// The user stopped the flow.
  installCancelled,

  /// The installation failed.
  installFailed(Level.error),

  /// A nonessential stage failed after a successful install.
  installWarning(Level.warning),

  /// Package data was missing before staging.
  packageBaselineMissing(Level.warning),

  /// Package data was missing at installer exit.
  packageResultMissing(Level.warning),

  /// No update was proposed with the available indexes.
  aptEmpty.apt(),

  /// Indexes or installed versions are stale, missing or incomplete.
  aptIncomplete.apt(Level.warning),

  /// The read-only simulation found a matching plan.
  aptMatched.apt(),

  /// A privileged proposal is ready, without implying consent.
  aptReady.apt(),

  /// The package manager is busy.
  aptBusy.apt(Level.warning),

  /// Some packages are held.
  aptHeld.apt(Level.warning),

  /// A plan no longer matches the expected actions.
  aptChanged.apt(Level.warning),

  /// The simulation could not be verified.
  aptUnavailable.apt(Level.warning),

  /// The server health check failed.
  aptHealth.apt(Level.error),

  /// Maintenance failed before committing.
  aptFailed.apt(Level.error),

  /// Outcome could not be established.
  aptUnknown.apt(Level.warning),

  /// Installation and checks completed.
  aptDone.apt(),

  /// Updates completed with a pending reboot.
  aptReboot.apt(Level.warning);

  const DiagnosticKind([this.level = Level.info]) : isApt = false;
  const DiagnosticKind.apt([this.level = Level.info]) : isApt = true;

  /// APT events always include a typed phase.
  final bool isApt;

  /// Severity used by the existing application logger.
  final Level level;
}

/// Allowlisted payload. The logger supplies time and severity. No free text,
/// exception objects, package versions, run IDs or server identities.
@immutable
final class DiagnosticEvent {
  /// Creates a typed event with an optional stable application error code.
  const DiagnosticEvent(this.kind, {this.code, this.step, this.phase});

  /// The application event.
  final DiagnosticKind kind;

  /// Safe catalogue entry without failure details or underlying causes.
  final ErrorCode? code;

  /// Optional installer step from the shared list.
  final InstallerStepKey? step;

  /// Optional maintenance phase, never an action supplied by the server.
  final AptPhase? phase;

  /// Fields eligible for local diagnostic storage.
  Map<String, String> toMap() => {
    'event': kind.name,
    'level': kind.level.name,
    if (phase != null) 'phase': phase!.name,
    if (step != null) 'step': step!.value,
    if (code != null) 'code': code!.id,
  };

  /// Send the typed event through the same filter as other application logs.
  void record(Logger logger) => logger.log(kind.level, this);

  @override
  String toString() =>
      [kind.name, ?phase?.name, ?step?.value, ?code?.id].join(' ');
}
