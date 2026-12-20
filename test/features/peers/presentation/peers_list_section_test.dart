import 'package:fav/core/theme/app_theme.dart';
import 'package:fav/core/widgets/app_adaptive_dialog.dart';
import 'package:fav/core/widgets/app_card.dart';
import 'package:fav/features/monitoring/application/monitor_polling_controller.dart';
import 'package:fav/features/peers/application/peers_controller.dart';
import 'package:fav/features/peers/domain/peer.dart';
import 'package:fav/features/peers/presentation/peers_list_section.dart';
import 'package:fav/features/peers/presentation/widgets/peer_rename_dialog.dart';
import 'package:fav/features/peers/presentation/widgets/peer_revoke_confirm_dialog.dart';
import 'package:fav/features/servers/domain/server.dart';
import 'package:fav/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

final _server = Server(
  id: 'srv-1',
  label: 'Work VPN',
  host: 'vpn.example.invalid',
  sshPort: 22,
  username: 'admin',
  createdAt: DateTime(2026, 8, 19),
);

final Peer _peer = Peer(
  id: 'peer-1',
  serverId: 'srv-1',
  label: 'phone-test',
  address: '10.13.13.2/32',
  publicKey: 'pk',
  createdAt: DateTime(2026, 8, 19),
);

/// [PeersController] whose revoke always succeeds, recording the calls.
class _StubPeersController extends PeersController {
  _StubPeersController(this.peers) : super('srv-1');

  final List<Peer> peers;

  int revokeCalls = 0;

  @override
  Future<List<Peer>> build() async => peers;

  @override
  Future<void> revokePeer({
    required Peer peer,
    required String password,
  }) async {
    revokeCalls++;
  }
}

/// Monitor controller that never polls: no snapshot, no timers.
class _StubMonitorController extends MonitorPollingController {
  _StubMonitorController() : super('srv-1');

  @override
  MonitorPollingState build() => const MonitorPollingState();
}

Future<BuildContext> _smallWindow(WidgetTester tester, Size size) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  await tester.pumpWidget(
    MaterialApp(
      theme: darkTheme,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('de'),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: const TextScaler.linear(2)),
        child: child!,
      ),
      home: const Scaffold(),
    ),
  );
  await tester.pumpAndSettle();
  return tester.element(find.byType(Scaffold));
}

void main() {
  testWidgets('rename handles validation, keyboard and large text on a phone', (
    tester,
  ) async {
    final context = await _smallWindow(tester, const Size(320, 480));
    final t = AppLocalizations.of(context)!;
    final result = showPeerRenameDialog(
      context: context,
      currentLabel: _peer.label,
    );
    await tester.pumpAndSettle();
    tester.view.viewInsets = const FakeViewPadding(bottom: 190);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    final field = find.byType(TextField);
    expect(tester.widget<TextField>(field).controller!.text, _peer.label);
    await tester.enterText(field, 'invalid/');
    await tester.ensureVisible(find.text(t.actionConfirm));
    await tester.pumpAndSettle();
    await tester.tap(find.text(t.actionConfirm));
    await tester.pumpAndSettle();
    expect(find.text(t.errPeerLabelInvalid), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.enterText(field, '  Home  ');
    await tester.pumpAndSettle();
    expect(find.text(t.errPeerLabelInvalid), findsNothing);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(await result, 'Home');
    expect(tester.takeException(), isNull);
  });

  testWidgets('revoke identifies the peer and can be cancelled in landscape', (
    tester,
  ) async {
    final context = await _smallWindow(tester, const Size(640, 290));
    final t = AppLocalizations.of(context)!;
    final peer = _peer.copyWith(label: 'Mobile-work-laptop-12345678901234');
    final result = showPeerRevokeConfirmDialog(context: context, peer: peer);
    await tester.pumpAndSettle();
    expect(find.byType(AppAdaptiveDialog), findsOneWidget);
    expect(find.text('${peer.label} · ${peer.address}'), findsOneWidget);
    await tester.ensureVisible(find.text(t.peerRevokeConfirmBody));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text(t.actionCancel));
    await tester.pumpAndSettle();
    await tester.tap(find.text(t.actionCancel));
    await tester.pumpAndSettle();
    expect(await result, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a successful revoke shows a confirmation snackbar', (
    tester,
  ) async {
    final controller = _StubPeersController([_peer]);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          peersControllerProvider('srv-1').overrideWith(() => controller),
          monitorPollingControllerProvider(
            'srv-1',
          ).overrideWith(_StubMonitorController.new),
        ],
        child: MaterialApp(
          theme: lightTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: SingleChildScrollView(
              child: PeersListSection(server: _server),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));

    // Overflow menu → revoke → confirm → password → confirm.
    await tester.tap(find.byTooltip(l10n.actionPeerOptions));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.actionRevokePeer));
    await tester.pumpAndSettle();
    expect(find.text('phone-test · 10.13.13.2/32'), findsOneWidget);
    expect(controller.revokeCalls, 0);
    await tester.tap(find.text(l10n.peerRevokeConfirmAction));
    await tester.pumpAndSettle();
    expect(
      find.text(l10n.passwordPromptBody('admin@vpn.example.invalid')),
      findsOneWidget,
    );
    expect(controller.revokeCalls, 0);
    await tester.enterText(find.byType(TextField), 'pw');
    await tester.tap(find.text(l10n.actionConfirm));
    await tester.pumpAndSettle();

    expect(controller.revokeCalls, 1);
    expect(find.text(l10n.peerRevokedSnack('phone-test')), findsOneWidget);
  });

  testWidgets('the empty peer card fills the available width', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          peersControllerProvider(
            'srv-1',
          ).overrideWith(() => _StubPeersController(const [])),
          monitorPollingControllerProvider(
            'srv-1',
          ).overrideWith(_StubMonitorController.new),
        ],
        child: MaterialApp(
          theme: lightTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(body: PeersListSection(server: _server)),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      tester.getSize(find.byType(AppCard)).width,
      tester.getSize(find.byType(PeersListSection)).width,
    );
  });
}
