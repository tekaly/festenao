import 'package:festenao_admin_base_app/screen/screen_bloc_import.dart';
import 'package:festenao_admin_base_app/sembast/projects_db_bloc.dart';
import 'package:festenao_common/data/festenao_firestore.dart' as fs;
import 'package:festenao_common/data/festenao_firestore.dart';
import 'package:festenao_common/data/src/import.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart';
// ignore: depend_on_referenced_packages
import 'package:tekaly_sembast_synced/synced_db_internals.dart';
import 'package:tekaly_sembast_synced/synced_db_storage.dart';
import 'package:tkcms_common/tkcms_audi.dart';
import 'package:tkcms_common/tkcms_content.dart';

class AdminExportEditScreenBlocState {
  final FsExport? fsExport;
  final DbSyncMetaInfo metaInfo;

  AdminExportEditScreenBlocState({this.fsExport, required this.metaInfo});
}

class AdminExportEditData {
  final FsExport fsExport;
  final bool export;
  final bool publishDev;
  final bool publish;

  AdminExportEditData({
    required this.fsExport,
    this.export = false,
    this.publishDev = false,
    this.publish = false,
  });
}

abstract class AdminExportBlocMixinInterface {
  FestenaoAdminAppProjectContext get projectContext;
}

mixin AdminExportBlocMixin implements AdminExportBlocMixinInterface {
  String get _firestoreRootPath => projectContext.firestorePath;
  @override
  FestenaoAdminAppProjectContext get projectContext;
  String get firestoreExportCollectionPath =>
      url.join(_firestoreRootPath, firestoreExportPathPart);

  String get firestoreMetaCollectionPath =>
      url.join(_firestoreRootPath, firestoreExportMetaPathPart);
}

class AdminExportEditScreenBloc
    extends AutoDisposeStateBaseBloc<AdminExportEditScreenBlocState>
    with AdminExportBlocMixin {
  late final _dbBloc = audiAddDisposable(
    AdminAppProjectContextDbBloc(projectContext: projectContext),
  );
  @override
  final FestenaoAdminAppProjectContext projectContext;

  ByProjectIdAdminAppProjectContext get byIdProjectContext =>
      (projectContext as ByProjectIdAdminAppProjectContext);

  String get projectId => byIdProjectContext.projectId;
  //String get userId => byIdProjectContext.userId;
  final String? exportId;

  Firestore get firestore => projectContext.firestore;
  late var storage = projectContext.storage;

  @override
  String get firestoreExportCollectionPath =>
      url.join(_firestoreRootPath, firestoreExportPathPart);

  @override
  String get firestoreMetaCollectionPath =>
      url.join(_firestoreRootPath, firestoreExportMetaPathPart);

  @override
  String get _firestoreRootPath => projectContext.firestorePath;

  //late var exportFirestoreRootPath = projectContext.firestorePath;

  String get exportStorageDirPath =>
      url.join(projectContext.storagePath, storageDataPathPart);
  late GrabbedContentDb _grabbedContentDb;
  ContentDb get festenaoDb => _grabbedContentDb.contentDb;

  AdminExportEditScreenBloc({
    required this.projectContext,
    required this.exportId,
  }) {
    () async {
      try {
        if (kDebugMode) {
          print(
            'firestoreExportCollectionPath: $firestoreExportCollectionPath',
          );
          print('storageRootPath: $exportStorageDirPath');
        }
        var syncedDb = await _dbBloc.grabSyncedDb();

        var metaInfo = (await syncedDb.getSyncMetaInfo())!;

        if (exportId == null) {
          // Creation

          var changeId = metaInfo.lastChangeId.v!;
          // Find existing export
          var fsExport =
              (await firestore
                      .collection(firestoreExportCollectionPath)
                      .where(fsExportModel.changeId.name, isEqualTo: changeId)
                      .cvGet<FsExport>())
                  .firstOrNull;
          fsExport ??= FsExport()
            ..changeId.fromCvField(metaInfo.lastChangeId)
            ..version.fromCvField(metaInfo.sourceVersion);
          add(
            AdminExportEditScreenBlocState(
              fsExport: fsExport,
              metaInfo: metaInfo,
            ),
          );
        } else {
          var export = await firestore.cvGet<FsExport>(
            url.join(firestoreExportCollectionPath, exportId),
          );
          add(
            AdminExportEditScreenBlocState(
              fsExport: export,
              metaInfo: metaInfo,
            ),
          );
        }
      } catch (e, st) {
        if (kDebugMode) {
          print(e);
          print(st);
        }
        addError(e);
        return;
      }
    }();
  }

  Future<void> save(AdminExportEditData data) async {
    var projectContext = this.projectContext;
    var fsExport = data.fsExport;
    var exportId = fsExport.idOrNull;
    var changeId = fsExport.changeId.v!;

    var export = data.export;
    if (export || data.publish || data.publishDev) {
      // The storage export and meta are written from the database as it is
      // now: only the export of the current change can be exported or
      // published (the storage meta would name a change never exported).
      var metaInfo = await (await _dbBloc.grabSyncedDb()).getSyncMetaInfo();
      if (metaInfo?.lastChangeId.v != changeId ||
          metaInfo?.sourceVersion.v != fsExport.version.v) {
        throw StateError(
          'Export $changeId (version ${fsExport.version.v}) is not the current '
          'change ${metaInfo?.lastChangeId.v} '
          '(version ${metaInfo?.sourceVersion.v}): export it again to '
          'publish it',
        );
      }
    }
    exportId ??= (await firestore.cvAdd(
      firestoreExportCollectionPath,
      fsExport,
    )).id;

    if (kDebugMode) {
      print('firestoreExportCollectionPath: $firestoreExportCollectionPath');
      print('storageRootPath: $exportStorageDirPath');
    }

    var syncedDb = await _dbBloc.grabSyncedDb();

    /// The export files and metas are revalidated on each read (`no-cache`,
    /// not the Storage default of an hour): a meta changes at each publish,
    /// and an export file name holds no source version, a source reset
    /// rewrites it.
    SyncedDbStorageExportContext storageExportContext({
      String? metaBasenameSuffix,
    }) => SyncedDbStorageExportContext(
      storage: projectContext.storage,
      bucketName: projectContext.storageBucket,
      rootPath: exportStorageDirPath,
      metaBasenameSuffix: metaBasenameSuffix,
      exportCacheControl: syncedDbStorageExportMetaCacheControl,
      metaCacheControl: syncedDbStorageExportMetaCacheControl,
    );

    // var exportInfo = await syncedDb.exportInMemory();
    if (export) {
      fsExport.size.v = (await syncedDb.exportDatabaseToStorage(
        exportContext: storageExportContext(),
        noMeta: true,
      )).exportSize;
    }
    var meta = FestenaoExportMeta()
      ..lastChangeId.fromCvField(fsExport.changeId)
      ..sourceVersion.fromCvField(fsExport.version)
      ..lastTimestamp.v = Timestamp.now().toIso8601String();

    Future<void> writeFirestoreMeta(String path) async {
      await firestore.doc(path).set(meta.toMap());
    }

    var firestoreInfoPath = firestoreMetaCollectionPath;
    if (data.publishDev) {
      await writeFirestoreMeta(
        url.join(firestoreInfoPath, getFirestorePublishMetaDocumentName(true)),
      );
      await syncedDb.exportDatabaseToStorage(
        exportContext: storageExportContext(metaBasenameSuffix: '_dev'),
        metaOnly: true,
      );
    }
    if (data.publish) {
      await writeFirestoreMeta(
        url.join(firestoreInfoPath, getFirestorePublishMetaDocumentName(false)),
      );
      await syncedDb.exportDatabaseToStorage(
        exportContext: storageExportContext(),
        metaOnly: true,
      );
    }
    var map = fsExport.toMap();
    // Set timestamp
    map[fsExportModel.timestamp.name] = fs.FieldValue.serverTimestamp;

    // Delete other
    var toDelete = <String?>[];
    var existingExports = await firestore
        .collection(firestoreExportCollectionPath)
        .where(fsExportModel.changeId.name, isEqualTo: changeId)
        .cvGet<FsExport>();
    for (var export in existingExports) {
      if (export.id != exportId) {
        toDelete.add(export.id);
      }
    }
    await firestore.cvRunTransaction((transaction) {
      for (var id in toDelete) {
        transaction.delete(
          firestore.doc(url.join(firestoreExportCollectionPath, id!)),
        );
      }
      transaction.set(
        firestore.doc(url.join(firestoreExportCollectionPath, exportId!)),
        map,
        SetOptions(merge: true),
      );
    });
  }
}
