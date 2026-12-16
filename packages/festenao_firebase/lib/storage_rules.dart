/// Cloud Storage security rules as code.
///
/// Build a rules file imperatively with [StorageRules] (functions, nested
/// match blocks, allow statements over the expression tree of the firestore
/// rules), write it with `toRulesText()`, evaluate it with the simulator
/// (`storage_rules_sim.dart`) or run it in the emulator
/// (`storage_rules_emulator.dart`).
library;

export 'src/rules/rules_builder.dart'
    show RulesMethod, RulesMatch, RulesFunction, RulesFunctionScope, RulesAllow;
export 'src/rules/rules_expression.dart';
export 'src/rules/rules_writer.dart' show storageRulesToText;
export 'src/rules/storage_rules_builder.dart'
    show
        StorageRules,
        storageBucket,
        firestoreService,
        firestoreGet,
        firestoreExists,
        firestoreDocPath;
