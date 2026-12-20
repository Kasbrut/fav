import 'package:fav/features/peers/application/first_peer_label.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('first peer follows app language or system language', (
    tester,
  ) async {
    tester.platformDispatcher.localesTestValue = const [Locale('fr', 'FR')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    expect(firstPeerLabel(null), 'Premier client');
    expect(firstPeerLabel(const Locale('it')), 'Primo client');
  });
}
