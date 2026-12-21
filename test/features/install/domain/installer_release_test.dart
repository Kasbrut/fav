import 'dart:io';

import 'package:fav/features/install/domain/installer_release.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the remote probe and the app allow exactly the same releases', () {
    final probe = File(
      'lib/assets/scripts/common/modules/00_probe.sh',
    ).readAsLinesSync();
    final arm = probe.singleWhere((line) => line.trim().endsWith(') ;;'));
    final patterns = arm.trim().split(')').first.split(' | ');
    expect(
      patterns,
      unorderedEquals([
        for (final entry in installerReleases.entries)
          for (final version in entry.value) '${entry.key}:$version',
      ]),
    );
    expect(supportsInstallation('ubuntu', '24.04'), isTrue);
    expect(supportsInstallation('debian', '13'), isTrue);
    expect(supportsInstallation('ubuntu', ''), isFalse);
    expect(supportsInstallation('ubuntu', '24.04.1'), isFalse);
    expect(supportsInstallation('debian', '24.04'), isFalse);
    expect(supportsInstallation('unknown', '13'), isFalse);
  });
}
