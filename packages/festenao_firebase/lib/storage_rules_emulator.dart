/// Cloud Storage security rules in the firebase emulator.
///
/// [StorageRulesEmulator] runs the storage and auth emulators of a `demo-`
/// project on the rules under test, and gives storage clients of the
/// Firebase api: anonymous, signed in, or owner (bypassing the rules).
library;

export 'src/emulator/storage_rules_emulator.dart'
    show
        StorageRulesEmulator,
        StorageRulesEmulatorUser,
        storageRulesEmulatorDefaultProjectId,
        storageRulesEmulatorDefaultStoragePort,
        storageRulesEmulatorDefaultAuthPort;
export 'storage_rules.dart';
