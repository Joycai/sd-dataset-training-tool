import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// Also run on Linux CI, where Xcode and plutil are unavailable.
void main() {
  for (final file in ['DebugProfile', 'Release']) {
    test('$file sandbox allows Downloads and user-selected exports', () {
      final plist = File(
        'macos/Runner/$file.entitlements',
      ).readAsStringSync().replaceAll(RegExp(r'<!--.*?-->', dotAll: true), '');
      for (final permission in [
        'app-sandbox',
        'files.downloads.read-write',
        'files.user-selected.read-write',
      ]) {
        final key = RegExp.escape('com.apple.security.$permission');
        final entry = RegExp('<key>\\s*$key\\s*</key>\\s*');
        final matchesForKey = entry.allMatches(plist);
        expect(
          matchesForKey,
          hasLength(1),
          reason: 'Expected one $permission entry in $file.entitlements',
        );
        expect(
          plist.substring(matchesForKey.single.end),
          matches(RegExp(r'^<true\s*/>')),
          reason: '$permission must be enabled in $file.entitlements',
        );
      }
    });
  }

  test('Runner signs each configuration with the intended entitlements', () {
    final project = File(
      'macos/Runner.xcodeproj/project.pbxproj',
    ).readAsStringSync();
    final configs = project.split('isa = XCBuildConfiguration;').skip(1);
    final runner = configs.where(
      (block) => block.contains('INFOPLIST_FILE = Runner/Info.plist;'),
    );
    final signing = <String, String>{};
    for (final block in runner) {
      final name = RegExp(r'name = (\w+);').firstMatch(block)![1]!;
      final entitlement = RegExp(
        r'CODE_SIGN_ENTITLEMENTS = ([^;]+);',
      ).allMatches(block).single[1]!;
      signing[name] = entitlement;
    }
    expect(signing, {
      'Debug': 'Runner/DebugProfile.entitlements',
      'Profile': 'Runner/DebugProfile.entitlements',
      'Release': 'Runner/Release.entitlements',
    });
  });
}
