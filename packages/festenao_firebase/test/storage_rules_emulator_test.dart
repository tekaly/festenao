@TestOn('vm')
library;

import 'dart:io';

import 'package:festenao_firebase/storage_rules_test_runner.dart';
import 'package:test/test.dart';

import 'storage_rules_suite.dart';

/// The sample storage rules on the firebase emulator (the real rules
/// engine).
Future<void> main() async {
  if (!await StorageRulesEmulator.isSupported()) {
    test('firebase emulator not supported', () {
      stderr.writeln('firebase emulator not supported');
    });
    return;
  }
  group('emulator', () {
    runSampleStorageRulesTests(
      (rules) => StorageRulesEmulatorTestContext.create(rules: rules),
    );
  }, timeout: const Timeout(Duration(minutes: 5)));
}
