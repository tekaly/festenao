import 'package:festenao_common/data/festenao_db.dart';
import 'package:festenao_common/data/festenao_sync.dart';
import 'package:sembast/sembast_memory.dart';
import 'package:sembast/utils/database_utils.dart';
import 'package:sembast/utils/sembast_import_export.dart';

const _debug = false;
void _log(Object? message) {
  if (_debug) {
    // ignore: avoid_print
    print('/app_sync $message');
  }
}

/// Sync either from an export or from firestore
abstract class FestenaoAppSync {
  /// The database.
  FestenaoDb get db;

  /// synchronized (down)
  Future<void> sync();
}

/// Mixin for [FestenaoAppSync].
mixin FestenaoAppSyncMixin implements FestenaoAppSync {
  @override
  late FestenaoDb db;
}

/// Type definition for fetching export meta.
typedef FestenaoAppSyncFetchExportMeta =
    Future<Map<String, Object?>> Function();

/// Type definition for fetching export string content.
typedef FestenaoAppSyncFetchExport = Future<String> Function(int changeId);

/// Sync from export
class FestenaoAppSyncExport
    with FestenaoAppSyncMixin
    implements FestenaoAppSync {
  /// Constructor for [FestenaoAppSyncExport].
  FestenaoAppSyncExport(
    FestenaoDb db, {
    required this.fetchExport,
    required this.fetchExportMeta,
    this.onlyNewer = false,
  }) {
    this.db = db;
  }

  /// Never import an export of a source version below the local one: for the
  /// content bundled in an app, older once a more recent one was downloaded.
  final bool onlyNewer;

  /// Only sync if fetch export does not return null
  final FestenaoAppSyncFetchExport fetchExport;

  /// Only sync if fetch export does not return null
  final FestenaoAppSyncFetchExportMeta fetchExportMeta;

  @override
  Future<void> sync() async {
    var meta = await db.getSyncMetaInfo();
    var newMeta = FestenaoExportMeta()..fromMap(await fetchExportMeta());
    var newLastChangeId = newMeta.lastChangeId.v!;
    var version = newMeta.sourceVersion.v ?? 0;
    var localVersion = meta?.sourceVersion.v ?? 0;
    var newerChange = newLastChangeId > (meta?.lastChangeId.v ?? 0);
    if (onlyNewer
        ? version > localVersion || (version == localVersion && newerChange)
        : meta?.sourceVersion.v != newMeta.sourceVersion.v || newerChange) {
      if (_debug) {
        _log('importing data $newMeta');
      }

      var data = await fetchExport(newLastChangeId);
      var sourceDb = await importDatabaseAny(
        data,
        newDatabaseFactoryMemory(),
        'export',
      );
      await databaseMerge(await db.database, sourceDatabase: sourceDb);
      await sourceDb.close();
    }
  }
}

/// Sync from firestore
class FestenaoAppSyncFirestore
    with FestenaoAppSyncMixin
    implements FestenaoAppSync {
  /// Constructor for [FestenaoAppSyncFirestore].
  FestenaoAppSyncFirestore(FestenaoDb db, this.sourceFirestore) {
    this.db = db;
  }

  /// The source firestore.
  final FestenaoSourceFirestore sourceFirestore;

  @override
  Future<void> sync() async {
    var sync = FestenaoDbSourceSync(db: db, source: sourceFirestore);
    var stat = await sync.syncDown();
    if (_debug) {
      _log('importing data $stat');
    }
  }
}
