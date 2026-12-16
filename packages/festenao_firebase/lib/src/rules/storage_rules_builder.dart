import 'rules_builder.dart';
import 'rules_expression.dart';
import 'rules_writer.dart';

/// A Cloud Storage rules file, built imperatively: the twin of
/// [FirestoreRules] for `service firebase.storage`.
///
/// Every rule lives in the `/b/{bucket}/o` block ([objects]); a match
/// pattern is an object name pattern (`/app/{app}/media/{path=**}`). The
/// conditions use the same expressions as the firestore rules, plus
/// [firestoreGet] and [firestoreExists] (cross-service rules) and the
/// object members (`request.resource.size`, `request.resource.contentType`,
/// `resource.name`...).
///
/// ```dart
/// var rules = StorageRules();
/// rules.match('/public/get/{path=**}', (m) {
///   m.allow([RulesMethod.get], true);
/// });
/// print(rules.toRulesText());
/// ```
class StorageRules {
  /// The `rules_version`, `'2'` by default (needed by `{path=**}` and the
  /// cross-service rules).
  final String rulesVersion;

  /// Comments written after the version line, before the service block.
  final List<String> headerComments = [];

  /// The `/b/{bucket}/o` block every rule lives in.
  final RulesMatch objects = RulesMatch('/b/{bucket}/o');

  /// Creates an empty rules file.
  StorageRules({this.rulesVersion = '2'});

  /// Adds a header comment (multi-line allowed).
  void headerComment(String text) => headerComments.add(text);

  /// Adds a comment to the objects block.
  void comment(String text) => objects.comment(text);

  /// Adds a blank line to the objects block.
  void blankLine() => objects.blankLine();

  /// Adds a match block to the objects block; [pattern] is an object name
  /// pattern, [build] adds its content.
  RulesMatch match(String pattern, [void Function(RulesMatch match)? build]) =>
      objects.match(pattern, build);

  /// Declares a function [name] of [params] in the objects block, [body]
  /// returning its expression.
  RulesFunction function(
    String name,
    List<String> params,
    Object? Function(RulesFunctionScope f) body,
  ) => objects.function(name, params, body);

  /// Adds the `match /{allPaths=**} { allow read, write: if false; }` block
  /// (explicit default, everything is denied anyway).
  void denyAll() {
    match('/{allPaths=**}', (m) {
      m.allow([RulesMethod.read, RulesMethod.write], false);
    });
  }

  /// All the declared functions, by name (duplicates throw).
  Map<String, RulesFunction> get functionsByName {
    var map = <String, RulesFunction>{};
    for (var function in objects.allFunctions) {
      if (map.containsKey(function.name)) {
        throw StateError('Function ${function.name} declared twice');
      }
      map[function.name] = function;
    }
    return map;
  }

  /// The rules file text.
  String toRulesText() => storageRulesToText(this);

  @override
  String toString() => toRulesText();
}

/// The `bucket` wildcard bound by the `/b/{bucket}/o` match of
/// [StorageRules].
const RulesExpr storageBucket = RulesVar('bucket');

/// The `firestore` service of the cross-service storage rules.
const RulesExpr firestoreService = RulesVar('firestore');

/// `firestore.get(path)` in storage rules: the document at [path] of the
/// default database, null when it does not exist. [path] is usually built
/// with [firestoreDocPath]. Two documents at most per request.
RulesExpr firestoreGet(Object path) => firestoreService.call('get', [path]);

/// `firestore.exists(path)` in storage rules: whether the document at [path]
/// exists.
RulesExpr firestoreExists(Object path) =>
    firestoreService.call('exists', [path]);

/// A document path of the default database for [firestoreGet] and
/// [firestoreExists]: `/databases/(default)/documents/<segments>` (storage
/// rules have no `database` wildcard).
///
/// Each item of [segments] is a literal `String` (a string with `/` is
/// split), or a [RulesExpr] (written interpolated as `$(expr)`).
RulesPath firestoreDocPath(List<Object> segments) {
  var all = <Object>[];
  for (var segment in segments) {
    if (segment is String) {
      all.addAll(segment.split('/').where((part) => part.isNotEmpty));
    } else {
      all.add(rulesExpr(segment));
    }
  }
  return RulesPath(['databases', '(default)', 'documents', ...all]);
}
