import 'package:fav/core/diagnostics/installer_step_key.dart';
import 'package:fav/core/errors/app_exception.dart';
import 'package:logger/logger.dart';
import 'package:meta/meta.dart';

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
  packageResultMissing(Level.warning);

  const DiagnosticKind([this.level = Level.info]);

  /// Severity used by the existing application logger.
  final Level level;
}

/// Allowlisted payload. The logger supplies time and severity. No free text,
/// exception objects, package versions, run IDs or server identities.
@immutable
final class DiagnosticEvent {
  /// Creates a typed event with an optional stable application error code.
  const DiagnosticEvent(this.kind, {this.code, this.step});

  /// The application event.
  final DiagnosticKind kind;

  /// Safe catalogue entry without failure details or underlying causes.
  final ErrorCode? code;

  /// Optional installer step from the shared list.
  final InstallerStepKey? step;

  /// Fields eligible for local diagnostic storage.
  Map<String, String> toMap() => {
    'event': kind.name,
    'level': kind.level.name,
    if (step != null) 'step': step!.value,
    if (code != null) 'code': code!.id,
  };

  /// Send the typed event through the same filter as other application logs.
  void record(Logger logger) => logger.log(kind.level, this);

  @override
  String toString() => [kind.name, ?step?.value, ?code?.id].join(' ');
}
