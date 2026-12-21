import 'package:fav/core/theme/app_text_theme.dart';
import 'package:fav/features/monitoring/domain/connection_session.dart';
import 'package:fav/features/monitoring/presentation/history/connection_timeline_chart.dart';
import 'package:fav/features/monitoring/presentation/history/history_detail_sheet.dart';
import 'package:fav/features/peers/application/peers_controller.dart';
import 'package:fav/features/peers/data/hive_peer_repository.dart';
import 'package:fav/features/peers/domain/peer.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../support/static_peer_repository.dart';
import '../../../../support/widget_harness.dart';

Peer _peer({
  required String id,
  required String label,
  required String publicKey,
}) => Peer(
  id: id,
  serverId: 'srv',
  label: label,
  address: '10.13.13.2/32',
  publicKey: publicKey,
  createdAt: DateTime.utc(2026),
);

ConnectionSession _session(String pk, DateTime start, {DateTime? end}) =>
    ConnectionSession(peerPublicKey: pk, start: start, end: end);

void main() {
  final windowEnd = DateTime.utc(2026, 5, 27, 12);
  final windowStart = windowEnd.subtract(const Duration(hours: 1));

  testWidgets('adjacent short sessions remain individually accessible', (
    tester,
  ) async {
    final sessions = [
      _session(
        'KEY_A',
        windowStart,
        end: windowStart.add(const Duration(seconds: 2)),
      ),
      _session(
        'KEY_A',
        windowStart.add(const Duration(seconds: 3)),
        end: windowStart.add(const Duration(seconds: 7)),
      ),
    ];
    await pumpThemed(
      tester,
      ProviderScope(
        overrides: [
          peerRepositoryProvider.overrideWithValue(
            StaticPeerRepository([
              _peer(id: 'p', label: 'Phone', publicKey: 'KEY_A'),
            ]),
          ),
        ],
        child: Builder(
          builder: (context) => TextButton(
            onPressed: () => showHistorySessions(context, 'srv', sessions),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Phone'), findsNWidgets(2));
    await tester.tap(find.textContaining('0m 2s'));
    await tester.pumpAndSettle();
    expect(find.text('0m 2s'), findsOneWidget);
    expect(find.text('0m 4s'), findsNothing);
  });

  testWidgets('renders labels for known peers, short pubkey for unknown', (
    tester,
  ) async {
    final repo = StaticPeerRepository([
      _peer(id: 'p1', label: 'Phone', publicKey: 'KEY_PHONE_LONG_ENOUGH'),
    ]);
    await pumpThemed(
      tester,
      ProviderScope(
        overrides: [peerRepositoryProvider.overrideWithValue(repo)],
        child: ConnectionTimelineChart(
          serverId: 'srv',
          sessions: [
            _session(
              'KEY_PHONE_LONG_ENOUGH',
              windowStart.add(const Duration(minutes: 10)),
              end: windowStart.add(const Duration(minutes: 30)),
            ),
            _session(
              'KEY_UNKNOWN_PEER_XYZ',
              windowStart.add(const Duration(minutes: 5)),
              end: windowStart.add(const Duration(minutes: 8)),
            ),
          ],
          windowStart: windowStart,
          windowEnd: windowEnd,
        ),
      ),
    );

    expect(find.text('Phone'), findsOneWidget);
    expect(find.text('KEY_UNKN…'), findsOneWidget);
  });

  testWidgets('orders rows: labelled peers (alphabetical) before unlabelled', (
    tester,
  ) async {
    final repo = StaticPeerRepository([
      _peer(id: 'p1', label: 'Zeta', publicKey: 'KEY_Z'),
      _peer(id: 'p2', label: 'alpha', publicKey: 'KEY_A'),
    ]);
    await pumpThemed(
      tester,
      ProviderScope(
        overrides: [peerRepositoryProvider.overrideWithValue(repo)],
        child: ConnectionTimelineChart(
          serverId: 'srv',
          sessions: [
            _session('KEY_Z', windowStart.add(const Duration(minutes: 10))),
            _session('KEY_A', windowStart.add(const Duration(minutes: 20))),
            _session(
              'KEY_UNKNOWN_LONG_ENOUGH',
              windowStart.add(const Duration(minutes: 30)),
            ),
          ],
          windowStart: windowStart,
          windowEnd: windowEnd,
        ),
      ),
    );

    final alphaY = tester.getCenter(find.text('alpha')).dy;
    final zetaY = tester.getCenter(find.text('Zeta')).dy;
    final unknownY = tester.getCenter(find.text('KEY_UNKN…')).dy;
    expect(alphaY, lessThan(zetaY));
    expect(zetaY, lessThan(unknownY));
  });

  testWidgets('label uses monospace only for pubkey fallback rows', (
    tester,
  ) async {
    final repo = StaticPeerRepository([
      _peer(id: 'p1', label: 'Phone', publicKey: 'KEY_PHONE_LONG'),
    ]);
    await pumpThemed(
      tester,
      ProviderScope(
        overrides: [peerRepositoryProvider.overrideWithValue(repo)],
        child: ConnectionTimelineChart(
          serverId: 'srv',
          sessions: [
            _session(
              'KEY_PHONE_LONG',
              windowStart.add(const Duration(minutes: 5)),
            ),
            _session(
              'KEY_UNKNOWN_LONG',
              windowStart.add(const Duration(minutes: 15)),
            ),
          ],
          windowStart: windowStart,
          windowEnd: windowEnd,
        ),
      ),
    );

    final phoneText = tester.widget<Text>(find.text('Phone'));
    final unknownText = tester.widget<Text>(find.text('KEY_UNKN…'));
    expect(phoneText.style?.fontFamily, isNot(kMonospacePrimaryFont));
    expect(unknownText.style?.fontFamily, kMonospacePrimaryFont);
  });

  testWidgets('bottom-sheet title shows the label and updates on live rename', (
    tester,
  ) async {
    final peers = [
      _peer(id: 'p1', label: 'Phone', publicKey: 'KEY_PHONE_LONG'),
    ];
    await pumpThemed(
      tester,
      ProviderScope(
        overrides: [
          peerRepositoryProvider.overrideWithValue(StaticPeerRepository(peers)),
        ],
        child: ConnectionTimelineChart(
          serverId: 'srv',
          sessions: [
            _session(
              'KEY_PHONE_LONG',
              windowStart.add(const Duration(minutes: 10)),
              end: windowStart.add(const Duration(minutes: 30)),
            ),
          ],
          windowStart: windowStart,
          windowEnd: windowEnd,
        ),
      ),
    );
    final container = ProviderScope.containerOf(
      tester.element(find.byType(ConnectionTimelineChart)),
      listen: false,
    );

    // Open the session sheet by tapping the session bar (GestureDetector
    // inside the chart's Stack).
    await tester.tap(
      find
          .descendant(
            of: find.byType(ConnectionTimelineChart),
            matching: find.byType(GestureDetector),
          )
          .first,
    );
    await tester.pumpAndSettle();

    Finder inSheet(String text) => find.descendant(
      of: find.byType(BottomSheet),
      matching: find.text(text),
    );
    expect(inSheet('Phone'), findsOneWidget);
    expect(inSheet('Started'), findsOneWidget);
    expect(inSheet('Ended'), findsOneWidget);
    expect(inSheet('20m 0s'), findsOneWidget);
    expect(inSheet('RX 0B · TX 0B'), findsOneWidget);
    expect(inSheet('Event type'), findsNothing);

    // Mutate the repo and invalidate so the Consumer inside the sheet
    // rebuilds.
    peers[0] = peers.single.copyWith(label: 'Mobile');
    container.invalidate(peersControllerProvider('srv'));
    await tester.pumpAndSettle();

    // The sheet title (and the chart row behind it) now reflect the new
    // label. Both the sheet title and the chart row label update, so there
    // may be two matches for "Mobile". "Phone" must be gone entirely.
    expect(inSheet('Mobile'), findsOneWidget);
    expect(find.text('Phone'), findsNothing);
  });

  testWidgets(
    'open session detail shows its ongoing status and transfer totals',
    (tester) async {
      await pumpThemed(
        tester,
        ProviderScope(
          overrides: [
            peerRepositoryProvider.overrideWithValue(
              StaticPeerRepository(const []),
            ),
          ],
          child: ConnectionTimelineChart(
            serverId: 'srv',
            windowStart: windowStart,
            windowEnd: windowEnd,
            sessions: [
              ConnectionSession(
                peerPublicKey: 'KEY_UNKNOWN_LONG',
                start: windowStart,
                rxBytes: 1024,
                txBytes: 512,
              ),
            ],
          ),
        ),
      );
      await tester.tap(
        find
            .descendant(
              of: find.byType(ConnectionTimelineChart),
              matching: find.byType(GestureDetector),
            )
            .first,
      );
      await tester.pumpAndSettle();
      final sheet = find.byType(BottomSheet);
      expect(
        find.descendant(of: sheet, matching: find.text('In progress')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: sheet, matching: find.text('RX 1KB · TX 512B')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: sheet, matching: find.text('KEY_UNKN…')),
        findsOneWidget,
      );
    },
  );
}
