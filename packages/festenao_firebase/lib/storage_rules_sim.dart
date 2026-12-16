/// In-memory simulation of the Cloud Storage security rules.
///
/// [StorageRulesEvaluator] evaluates [StorageRules] the way the emulator
/// does: one [StorageRulesRequest] (an object name, a method, a user, the
/// object metadata) at a time, `firestore.get()` read through a
/// [RulesDocumentReader].
library;

export 'src/sim/rules_evaluator.dart'
    show
        StorageRulesEvaluator,
        StorageRulesRequest,
        StorageRulesObject,
        RulesDecision,
        RulesEvalError,
        RulesDocumentReader,
        FirestoreRulesAuth;
export 'storage_rules.dart';
