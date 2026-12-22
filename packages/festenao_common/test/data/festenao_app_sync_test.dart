import 'dart:convert';

import 'package:festenao_common/data/festenao_db.dart';
import 'package:festenao_common/data/festenao_sync.dart';
import 'package:test/test.dart';

void main() {
  group('FestenaoAppSyncExport', () {
    late FestenaoDb festenaoDb;
    setUp(() {
      festenaoDb = FestenaoDb.newInMemory();
    });
    tearDown(() async {
      await festenaoDb.close();
    });

    /// An export of one artist named [name].
    Future<FestenaoExportInfo> newExport(
      String name, {
      required int sourceVersion,
      required int lastChangeId,
    }) async {
      var source = FestenaoDb.newInMemory();
      try {
        var database = await source.database;
        await (dbArtistStoreRef.record('a').cv()..name.v = name).put(database);
        await source.setSyncMetaInfo(
          database,
          source.dbSyncMetaInfoRef.cv()
            ..sourceVersion.v = sourceVersion
            ..lastChangeId.v = lastChangeId,
        );
        return await source.export();
      } finally {
        await source.close();
      }
    }

    Future<String?> syncThenRead(
      FestenaoExportInfo export, {
      required bool onlyNewer,
    }) async {
      await FestenaoAppSyncExport(
        festenaoDb,
        onlyNewer: onlyNewer,
        fetchExport: (_) async => jsonEncode(export.data),
        fetchExportMeta: () async => export.metaInfo.toMap(),
      ).sync();
      var artist = await dbArtistStoreRef
          .record('a')
          .get(await festenaoDb.database);
      return artist?.name.v;
    }

    test('onlyNewer: a bundled content older than what is there', () async {
      var bundled = await newExport('old', sourceVersion: 1, lastChangeId: 9);
      var published = await newExport('new', sourceVersion: 2, lastChangeId: 3);
      // First start: the bundled content, then the published one.
      expect(await syncThenRead(bundled, onlyNewer: true), 'old');
      expect(await syncThenRead(published, onlyNewer: false), 'new');
      // Next start.
      expect(await syncThenRead(bundled, onlyNewer: true), 'new');
      // An app update with a more recent content.
      var updated = await newExport('newer', sourceVersion: 2, lastChangeId: 4);
      expect(await syncThenRead(updated, onlyNewer: true), 'newer');
      // By default an export of another version is imported.
      expect(await syncThenRead(bundled, onlyNewer: false), 'old');
    });
  });
}
