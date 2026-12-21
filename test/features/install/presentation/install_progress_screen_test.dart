import 'package:fav/core/errors/app_exception.dart';
import 'package:fav/core/theme/app_theme.dart';
import 'package:fav/features/install/application/install_controller.dart';
import 'package:fav/features/install/application/run_polling_controller.dart';
import 'package:fav/features/install/domain/install_run.dart';
import 'package:fav/features/install/domain/install_step.dart';
import 'package:fav/features/install/domain/package_snapshot.dart';
import 'package:fav/features/install/presentation/install_progress_screen.dart';
import 'package:fav/features/servers/data/hive_server_repository.dart';
import 'package:fav/l10n/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../support/server_fakes.dart';

/// [InstallController] pinned to a fixed state, bypassing the real deps.
class _FixedInstallController extends InstallController {
  _FixedInstallController(this._initial, {this.runLog = ''});

  final InstallFlowState _initial;

  /// Canned log returned by [fetchRunLog].
  final String runLog;

  @override
  InstallFlowState build() => _initial;

  @override
  Future<String> fetchRunLog() async => runLog;
}

class _EmptyPollingController extends RunPollingController {
  @override
  RunPollingState build() => const RunPollingState();
}

void main() {
  Future<AppLocalizations> loadEn() {
    return AppLocalizations.delegate.load(const Locale('en'));
  }

  Future<void> pumpFailure(
    WidgetTester tester,
    InstallFailure failure, {
    String runLog = '',
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          installControllerProvider.overrideWith(
            () => _FixedInstallController(failure, runLog: runLog),
          ),
          serverRepositoryProvider.overrideWithValue(FakeServerRepository()),
        ],
        child: MaterialApp(
          theme: lightTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const InstallProgressScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> pumpSuccess(
    WidgetTester tester,
    InstallFlowState success,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          installControllerProvider.overrideWith(
            () => _FixedInstallController(success),
          ),
          serverRepositoryProvider.overrideWithValue(FakeServerRepository()),
          runPollingControllerProvider.overrideWith(
            _EmptyPollingController.new,
          ),
        ],
        child: MaterialApp(
          theme: lightTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const InstallProgressScreen(),
        ),
      ),
    );
    // Running steps animate indefinitely; render their current state without
    // waiting for an activity indicator to settle.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
  }

  InstallRun hardeningRun(StepStatus stepStatus) => InstallRun(
    runId: 'hardening-status',
    serverId: 'server-1',
    status: RunStatus.running,
    steps: [
      InstallStep(
        key: 'hardening',
        status: stepStatus,
        label: 'Apply hardening',
      ),
    ],
    scriptWasModified: false,
    startedAt: DateTime(2026, 10, 6),
  );

  for (final status in [
    StepStatus.pending,
    StepStatus.running,
    StepStatus.done,
  ]) {
    testWidgets('server protection $status never claims SSH hardening', (
      tester,
    ) async {
      final l10n = await loadEn();
      await pumpSuccess(tester, InstallRunning(hardeningRun(status)));
      expect(
        find.text(l10n.stepHardening),
        findsNWidgets(status == StepStatus.running ? 2 : 1),
      );
      expect(find.text('Apply hardening'), findsNothing);
      expect(find.text(l10n.hardeningApplied), findsNothing);
      expect(find.text(l10n.installSuccessTitle), findsNothing);
    });
  }

  testWidgets('app hardening remains in progress until verified', (
    tester,
  ) async {
    final l10n = await loadEn();
    await pumpSuccess(tester, InstallHardening(hardeningRun(StepStatus.done)));
    expect(find.text(l10n.hardeningInProgress), findsOneWidget);
    expect(find.text(l10n.hardeningApplied), findsNothing);
    expect(find.text(l10n.installSuccessTitle), findsNothing);
  });

  for (final applied in [false, true]) {
    testWidgets('verified hardening $applied controls the success claim', (
      tester,
    ) async {
      final l10n = await loadEn();
      await pumpSuccess(
        tester,
        InstallSuccess(
          run: hardeningRun(StepStatus.done),
          rootSshDisabled: false,
          hardeningApplied: applied,
          monitoringInstalled: false,
        ),
      );
      expect(
        find.text(l10n.hardeningApplied),
        applied ? findsOneWidget : findsNothing,
      );
      expect(find.text(l10n.installSuccessTitle), findsOneWidget);
      expect(find.text(l10n.hardeningIncompleteTitle), findsNothing);
    });
  }

  for (final failed in [false, true]) {
    testWidgets('package details after installation (failure: $failed)', (
      tester,
    ) async {
      final l10n = await loadEn();
      final run = hardeningRun(StepStatus.done).copyWith(
        status: failed ? RunStatus.failed : RunStatus.success,
        packagesBefore: PackageSnapshot.parse({
          for (final name in installerPackages) name: null,
        }, hardening: false),
        packagesAfter: failed
            ? null
            : PackageSnapshot.parse({
                for (final name in installerPackages)
                  name: name == 'wireguard-tools' ? '1.0.20210914-1' : null,
              }, hardening: false),
      );
      if (failed) {
        await pumpFailure(
          tester,
          InstallFailure(
            error: const AppException(ErrorCode.runStepFailed),
            run: run,
          ),
        );
      } else {
        await pumpSuccess(
          tester,
          InstallSuccess(
            run: run,
            rootSshDisabled: false,
            hardeningApplied: false,
            monitoringInstalled: false,
          ),
        );
      }
      final heading = find.text(l10n.packageVersions);
      await tester.scrollUntilVisible(heading, 100);
      expect(find.text('wireguard-tools'), findsNothing);
      await tester.tap(heading);
      await tester.pumpAndSettle();
      expect(find.text('wireguard-tools'), findsOneWidget);
      expect(find.text('fail2ban'), findsNothing);
      expect(find.text(l10n.packageObservationTimes), findsOneWidget);
      expect(
        find.text(
          failed
              ? '${l10n.packageAbsent} → ${l10n.packageUnknown}'
              : '${l10n.packageAbsent} → 1.0.20210914-1',
        ),
        findsWidgets,
      );
      expect(tester.takeException(), isNull);
    });
  }

  Future<void> expandTechnicalDetails(
    WidgetTester tester,
    AppLocalizations l10n,
  ) async {
    await tester.scrollUntilVisible(find.text(l10n.errorTechnicalDetails), 100);
    await tester.tap(find.text(l10n.errorTechnicalDetails));
    await tester.pumpAndSettle();
  }

  testWidgets(
    'groups hardening warnings under an explicit incomplete outcome',
    (tester) async {
      final l10n = await loadEn();
      final run = InstallRun(
        runId: 'hardening-warning',
        serverId: 'server-1',
        status: RunStatus.success,
        steps: const [],
        scriptWasModified: false,
        startedAt: DateTime(2026, 10, 6),
      );
      await pumpSuccess(
        tester,
        InstallSuccess(
          run: run,
          rootSshDisabled: false,
          hardeningApplied: false,
          monitoringInstalled: false,
          lockoutWarning: const AppException(ErrorCode.lockoutAborted),
          hardeningWarning: const AppException(ErrorCode.lockoutAborted),
        ),
      );

      expect(find.text(l10n.hardeningIncompleteTitle), findsOneWidget);
      expect(find.text(l10n.installSuccessTitle), findsNothing);
      expect(find.text(l10n.hardeningApplied), findsNothing);
      expect(find.byIcon(Icons.warning_amber), findsOneWidget);
      expect(
        find.text('${l10n.antiLockoutWarning}\n\n${l10n.hardeningWarning}'),
        findsOneWidget,
      );
      expect(
        tester
            .getTopLeft(
              find.text(
                '${l10n.antiLockoutWarning}\n\n${l10n.hardeningWarning}',
              ),
            )
            .dy,
        lessThan(600),
      );
    },
  );

  testWidgets(
    'a pre-launch failure hides View full log but keeps the cleanup (F11)',
    (tester) async {
      final l10n = await loadEn();
      // run == null: the failure happened before any run was launched, so
      // there is no remote log to fetch — the sheet would only show "–".
      await pumpFailure(
        tester,
        const InstallFailure(
          error: AppException(ErrorCode.authInvalidCredentials),
        ),
      );

      expect(find.text(l10n.installFailedTitle), findsOneWidget);
      await expandTechnicalDetails(tester, l10n);

      expect(find.text(l10n.runViewLog), findsNothing);
      expect(find.text(l10n.actionCleanup), findsOneWidget);
    },
  );

  testWidgets('a failure of a launched run still offers View full log', (
    tester,
  ) async {
    final l10n = await loadEn();
    await pumpFailure(
      tester,
      InstallFailure(
        error: const AppException(ErrorCode.runStepFailed),
        run: InstallRun(
          runId: 'aabbcc-run',
          serverId: 'server-1',
          status: RunStatus.failed,
          steps: const [],
          scriptWasModified: false,
          startedAt: DateTime(2026, 8, 19),
        ),
      ),
    );

    expect(find.text(l10n.packageVersions), findsNothing);
    await expandTechnicalDetails(tester, l10n);

    expect(find.text(l10n.runViewLog), findsOneWidget);
  });

  testWidgets(
    'copying the run log scrubs identities; the on-screen view stays raw',
    (tester) async {
      // What leaves the device (clipboard, share sheet) must hold the same
      // bar as the bug-report scrubber; the visible sheet is an on-device
      // diagnostic and stays verbatim (audit L6).
      final clipboardCalls = <MethodCall>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            clipboardCalls.add(call);
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );

      final l10n = await loadEn();
      await pumpFailure(
        tester,
        InstallFailure(
          error: const AppException(ErrorCode.runStepFailed),
          run: InstallRun(
            runId: 'aabbcc-run',
            serverId: 'server-1',
            status: RunStatus.failed,
            steps: const [],
            scriptWasModified: false,
            startedAt: DateTime(2026, 8, 19),
          ),
        ),
        runLog: 'SSH exec: chown favops@203.0.113.5 done',
      );

      await expandTechnicalDetails(tester, l10n);
      await tester.tap(find.text(l10n.runViewLog));
      await tester.pumpAndSettle();

      // The sheet shows the raw log.
      expect(find.textContaining('favops@203.0.113.5'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.copy_outlined));
      await tester.pumpAndSettle();

      final copied =
          (clipboardCalls.single.arguments as Map<Object?, Object?>)['text']!
              as String;
      expect(copied, contains('<user>@<ip>'));
      expect(copied, isNot(contains('favops')));
      expect(copied, isNot(contains('203.0.113.5')));
    },
  );
}
