/// Test support: the same storage rules test suite on the simulator and on
/// the emulator.
///
/// [StorageRulesTestContext] abstracts what a storage rules test needs
/// (seeded files, a current user, the checks of what it may do),
/// implemented by [StorageRulesSimTestContext] (memory) and
/// [StorageRulesEmulatorTestContext] (emulator).
library;

export 'src/test/storage_rules_test_context.dart'
    show
        StorageRulesTestContext,
        StorageRulesTestContextBuilder,
        StorageRulesSimTestContext,
        StorageRulesEmulatorTestContext,
        storageRulesTestPassword;
export 'storage_rules_emulator.dart';
export 'storage_rules_sim.dart';
