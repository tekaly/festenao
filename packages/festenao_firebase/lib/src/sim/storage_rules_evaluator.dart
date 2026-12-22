part of 'rules_evaluator.dart';

/// A storage object as seen by the rules: `resource` (the existing object)
/// and `request.resource` (the object after the write).
class StorageRulesObject {
  /// The full object name (`app/a/media/photo.png`).
  final String name;

  /// The bucket name.
  final String bucket;

  /// The size in bytes.
  final int size;

  /// The content type (`image/png`), null when not set.
  final String? contentType;

  /// The custom metadata.
  final Map<String, String> metadata;

  /// `Cache-Control`, null when not set.
  final String? cacheControl;

  /// `Content-Disposition`, null when not set.
  final String? contentDisposition;

  /// `Content-Encoding`, null when not set.
  final String? contentEncoding;

  /// `Content-Language`, null when not set.
  final String? contentLanguage;

  /// The MD5 hash (base64), null when not known.
  final String? md5Hash;

  /// The creation time.
  final Timestamp timeCreated;

  /// The last update time.
  final Timestamp updated;

  /// Creates an object of [name] in [bucket] (`bucket` by default), [size]
  /// bytes, the times default to now.
  StorageRulesObject({
    required this.name,
    this.bucket = 'bucket',
    this.size = 0,
    this.contentType,
    Map<String, String>? metadata,
    this.cacheControl,
    this.contentDisposition,
    this.contentEncoding,
    this.contentLanguage,
    this.md5Hash,
    Timestamp? timeCreated,
    Timestamp? updated,
  }) : metadata = metadata ?? const {},
       timeCreated = timeCreated ?? Timestamp.now(),
       updated = updated ?? timeCreated ?? Timestamp.now();

  /// The members readable by the rules (`resource.size`...).
  Map<String, Object?> get _members => {
    'name': name,
    'bucket': bucket,
    'size': size,
    'contentType': contentType,
    'metadata': metadata,
    'cacheControl': cacheControl,
    'contentDisposition': contentDisposition,
    'contentEncoding': contentEncoding,
    'contentLanguage': contentLanguage,
    'md5Hash': md5Hash,
    'timeCreated': timeCreated,
    'updated': updated,
  };

  @override
  String toString() => 'StorageObject($bucket/$name, $size bytes)';
}

/// A storage request to evaluate.
class StorageRulesRequest {
  /// The concrete method (`get`, `list`, `create`, `update` or `delete`): an
  /// upload is a `create`, over an existing object ([resource]) too, `update`
  /// is a change of the metadata only.
  final RulesMethod method;

  /// The object name; for `list`, the prefix listed (`app/a/media`, without
  /// the trailing `/`).
  final String name;

  /// The bucket name.
  final String bucket;

  /// The user, null when signed out.
  final FirestoreRulesAuth? auth;

  /// The existing object (`resource`), null when it does not exist (or for
  /// `list`).
  final StorageRulesObject? resource;

  /// The object after the write (`request.resource`), null for reads and
  /// deletes.
  final StorageRulesObject? requestResource;

  /// The request time.
  final Timestamp time;

  /// Creates a request for [method] on [name] in [bucket] (`bucket` by
  /// default) by [auth] (null: signed out).
  StorageRulesRequest({
    required this.method,
    required this.name,
    required this.auth,
    this.bucket = 'bucket',
    this.resource,
    this.requestResource,
    Timestamp? time,
  }) : time = time ?? Timestamp.fromDateTime(DateTime.now());

  @override
  String toString() =>
      '${method.name} $bucket/$name ${auth?.uid ?? '<anonymous>'}';
}

/// Evaluates [StorageRules] against requests, with the semantics of
/// [RulesEvaluator] (any matching `allow` grants, evaluation errors deny):
/// an object name, or the prefix of a `list`, matches the patterns of the
/// `/b/{bucket}/o` block, `firestore.get()` and `firestore.exists()` read the
/// documents through a [RulesDocumentReader], two documents at most per
/// request (the limit of the cross-service rules).
///
/// A `list` matches its prefix itself, as in the storage emulator, not an
/// object under it: listing `user/a` matches `/user/{uid}/{path=**}` (an
/// empty `path`) and `/user/{uid}`, not `/user/{uid}/{file}`.
class StorageRulesEvaluator {
  /// The rules.
  final StorageRules rules;

  /// Max distinct firestore documents accessed per request.
  final int accessCallLimit;

  late final Map<String, RulesFunction> _functions = rules.functionsByName;

  /// Creates an evaluator for [rules].
  StorageRulesEvaluator(this.rules, {this.accessCallLimit = 2});

  /// Evaluates [request]; [firestore] reads the documents of
  /// `firestore.get()` (an access is an evaluation error without it).
  Future<RulesDecision> evaluate(
    StorageRulesRequest request, {
    RulesDocumentReader? firestore,
  }) async {
    var segments = request.name.split('/').where((s) => s.isNotEmpty).toList();
    if (request.method != RulesMethod.list && segments.isEmpty) {
      throw ArgumentError.value(request.name, 'name', 'An object name');
    }
    var auth = request.auth;
    var context = _EvalContext(
      functions: _functions,
      limit: accessCallLimit,
      globals: {
        'request': {
          'auth': auth == null ? null : {'uid': auth.uid, 'token': auth.token},
          'resource': request.requestResource,
          'method': request.method.name,
          'path': RulesPathValue(['b', request.bucket, 'o', ...segments]),
          'time': request.time,
        },
        'resource': request.resource,
        'firestore': const _FirestoreServiceValue(),
      },
      reader: firestore,
    );
    var matches = <_MatchedBlock>[];
    _collectMatches(
      rules.objects,
      segments,
      {'bucket': request.bucket},
      matches,
      root: true,
    );
    return _decide(context, matches, request.method);
  }
}
