import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:festenao_common/festenao_firestore.dart';
import 'package:festenao_form/festenao_form.dart';
import 'package:tekaly_sdb_synced/synced_sdb_firestore.dart'
    show SyncedSourceFirestore;
import 'package:tekaly_sdb_synced/synced_sdb_internals.dart'
    show SyncedDataSourceRef, SyncedDataSourceRefExt;
import 'package:tekartik_firebase_firestore/utils/copy_utils.dart';

import 'form_constants.dart';
import 'form_fs_models.dart';
import 'form_sheet_models.dart';

/// The root document of the forms of a festenao project:
/// `app/<app>/project/<projectId>/data/<dataId>` ([formDataIdDefault] when
/// null), the root of the synced tree holding the form records.
///
/// In the `data` subtree of the project, the definitions follow its access
/// rules: its members read them, its writers change them, anyone reads them
/// when the project is public. The entries are elsewhere
/// ([FormFirestoreDatabase]).
CvDocumentReference<CvFirestoreDocument> festenaoProjectFormRootDocument({
  required String app,
  required String projectId,
  String? dataId,
}) => CvDocumentReference<CvFirestoreDocument>(
  'app/$app/project/$projectId/data/${dataId ?? formDataIdDefault}',
);

/// The id of the entry a respondent ([uid]) sent at [userTimestamp]: the
/// same entry sent twice has one id, so it is stored once.
String formEntryId({required String uid, required String userTimestamp}) {
  var digest = sha256.convert(utf8.encode('$uid\n$userTimestamp'));
  // 15 bytes: 20 characters, no padding.
  return base64Url.encode(digest.bytes.sublist(0, 15));
}

/// What [FormFirestoreDatabase.putEntry] did.
enum FormEntryPutResult {
  /// Stored as a new entry.
  added,

  /// Stored in place of the entry sent before with other answers.
  changed,

  /// The same answers as the entry stored: left as it is.
  unchanged,

  /// Other answers than the entry stored, whose day to change it is over:
  /// left as it is.
  tooLate,
}

/// What [FormFirestoreDatabase.deleteEntry] did.
enum FormEntryDeleteResult {
  /// Deleted, its answers taken out of the summary.
  deleted,

  /// No such entry, or not the one of this respondent.
  notFound,

  /// The respondent's day to withdraw it is over.
  tooLate,
}

/// The forms of an app on the server: the definition of a form, read in the
/// synced tree of its project, and its results (the entries and their
/// summary), kept in `app/<app>/form_result`.
///
/// The results are outside the projects on purpose: the rules open the
/// whole tree of a project to its members and, when it is public, to
/// anyone, and an entry holds what someone answered. No rule opens
/// `form_result`: the server reads and writes it, the writers of a project
/// get its entries through the api.
class FormFirestoreDatabase {
  /// The firestore.
  final Firestore firestore;

  /// The app (`app/<app>`).
  final String app;

  /// The forms of [app] in [firestore].
  FormFirestoreDatabase({required this.firestore, required this.app}) {
    initFormFsBuilders();
    initFormSheetBuilders();
  }

  /// The summary of a form, `app/<app>/form_result/<projectId>/<dataId>/<formId>`.
  CvDocumentReference<FsFormSummary> summaryRef(FormRef ref) =>
      CvDocumentReference<CvFirestoreDocument>('app/$app')
          .collection<CvFirestoreDocument>(formResultCollectionId)
          .doc(ref.projectId)
          .collection<FsFormSummary>(ref.dataId)
          .doc(ref.formId);

  /// The entries of a form, below its summary.
  CvCollectionReference<FsFormEntry> entryCollection(FormRef ref) =>
      summaryRef(ref).collection<FsFormEntry>(formEntryCollectionId);

  /// The entry [entryId] of a form.
  CvDocumentReference<FsFormEntry> entryRef(FormRef ref, String entryId) =>
      entryCollection(ref).doc(entryId);

  /// Whether the project [projectId] exists and is not deleted (one marked
  /// deleted keeps its data until its purge).
  Future<bool> hasProject(String projectId) async {
    var project = await firestore.doc('app/$app/project/$projectId').get();
    return project.exists &&
        project.data[tkCmsFsEntityModel.deleted.name] != true;
  }

  /// The definition of a form as its project stores it now, whatever its
  /// status; null when there is none (never created, or deleted).
  ///
  /// One document read: the record of the form in the synced tree of the
  /// project ([festenaoProjectFormRootDocument]).
  Future<CvFormDefinition?> readForm(FormRef ref) async {
    var source = SyncedSourceFirestore(
      firestore: firestore,
      rootPath: festenaoProjectFormRootDocument(
        app: app,
        projectId: ref.projectId,
        dataId: ref.dataId,
      ).path,
    );
    var record = await source.getSourceRecord(
      SyncedDataSourceRef(
        store: formStoreName,
        key: ref.formId,
      ).fixedSourceSyncId(),
    );
    var data = record?.record.v;
    var value = data?.value.v;
    if (data == null || data.isDeleted || value == null) {
      return null;
    }
    // Only what a definition holds: the times of the record stay there.
    var definition = CvFormDefinition();
    var names = {for (var field in definition.fields) field.name};
    return definition..fromMap({
      for (var entry in value.entries)
        if (names.contains(entry.key)) entry.key: entry.value,
    });
  }

  /// The sheet of a form, below its summary
  /// (`.../<formId>/export/sheet`).
  CvDocumentReference<FsFormSheet> sheetRef(FormRef ref) => summaryRef(
    ref,
  ).collection<FsFormSheet>(formExportCollectionId).doc(formSheetDocumentId);

  /// The link of the spreadsheet [spreadsheetId] to its form,
  /// `app/<app>/form_sheet/<spreadsheetId>`.
  CvDocumentReference<FsFormSpreadsheetLink> spreadsheetLinkRef(
    String spreadsheetId,
  ) => CvDocumentReference<CvFirestoreDocument>('app/$app')
      .collection<FsFormSpreadsheetLink>(formSpreadsheetLinkCollectionId)
      .doc(spreadsheetId);

  /// The reports of the forms of [app], `app/<app>/form_report`.
  CvCollectionReference<FsFormReport> get reportCollection =>
      CvDocumentReference<CvFirestoreDocument>(
        'app/$app',
      ).collection<FsFormReport>(formReportCollectionId);

  /// Stores [report] (a new id); the report stored.
  Future<FsFormReport> addReport(FsFormReport report) =>
      reportCollection.add(firestore, report);

  /// The reports of the app, the last stored first: [limit] of them, those
  /// stored [before] a time (the `created` of the last of a page).
  Future<List<FsFormReport>> getReports({int? limit, Timestamp? before}) async {
    var query = reportCollection.query().orderBy(
      FsFormReport().created.name,
      descending: true,
    );
    if (before != null) {
      query = query.startAfter(values: [before]);
    }
    if (limit != null) {
      query = query.limit(limit);
    }
    return await query.get(firestore);
  }

  /// Marks the report [reportId] [handled] (or not) by [userId] at [now];
  /// the report as stored, null when there is none.
  Future<FsFormReport?> setReportHandled(
    String reportId, {
    required bool handled,
    required String userId,
    required DateTime now,
  }) async {
    var ref = reportCollection.doc(reportId);
    return await firestore.cvRunTransaction((transaction) async {
      var report = await transaction.refGet(ref);
      if (!report.exists) {
        return null;
      }
      report
        ..handled.v = handled ? true : null
        ..handledAt.v = Timestamp.fromDateTime(now)
        ..handledBy.v = userId;
      transaction.refSet(ref, report);
      return report;
    });
  }

  /// The sheet of a form, null when it has none.
  Future<FsFormSheet?> getSheet(FormRef ref) async {
    var sheet = await sheetRef(ref).get(firestore);
    return sheet.exists ? sheet : null;
  }

  static bool _linkIsOf(FsFormSpreadsheetLink link, FormRef ref) =>
      link.projectId.v == ref.projectId &&
      link.dataId.v == ref.dataId &&
      link.formId.v == ref.formId;

  /// Links the spreadsheet of [sheet] to the form [ref] and stores [sheet]
  /// as its sheet, in one transaction; the spreadsheet linked before, if
  /// any, is released. False, nothing written, when the spreadsheet is
  /// linked to another form.
  Future<bool> linkSheet(FormRef ref, FsFormSheet sheet) async {
    var spreadsheetId = sheet.spreadsheetId.v!;
    var sheetRef = this.sheetRef(ref);
    var linkRef = spreadsheetLinkRef(spreadsheetId);
    return await firestore.cvRunTransaction((txn) async {
      var link = await txn.refGet(linkRef);
      if (link.exists && !_linkIsOf(link, ref)) {
        return false;
      }
      var previous = await txn.refGet(sheetRef);
      var previousId = previous.exists ? previous.spreadsheetId.v : null;
      FsFormSpreadsheetLink? previousLink;
      if (previousId != null && previousId != spreadsheetId) {
        previousLink = await txn.refGet(spreadsheetLinkRef(previousId));
      }
      if (previousLink != null &&
          previousLink.exists &&
          _linkIsOf(previousLink, ref)) {
        txn.refDelete(spreadsheetLinkRef(previousId!));
      }
      txn.refSet(
        linkRef,
        FsFormSpreadsheetLink()
          ..projectId.v = ref.projectId
          ..dataId.v = ref.dataId
          ..formId.v = ref.formId,
      );
      txn.refSet(sheetRef, sheet);
      return true;
    });
  }

  /// Removes the sheet of the form [ref] and releases its spreadsheet.
  Future<void> unlinkSheet(FormRef ref) async {
    var sheetRef = this.sheetRef(ref);
    await firestore.cvRunTransaction((txn) async {
      var sheet = await txn.refGet(sheetRef);
      if (!sheet.exists) {
        return;
      }
      if (sheet.spreadsheetId.v case var spreadsheetId?) {
        var linkRef = spreadsheetLinkRef(spreadsheetId);
        var link = await txn.refGet(linkRef);
        if (link.exists && _linkIsOf(link, ref)) {
          txn.refDelete(linkRef);
        }
      }
      txn.refDelete(sheetRef);
    });
  }

  /// Changes the sheet of the form [ref] by [update], in a transaction,
  /// only while it is still linked to [spreadsheetId] (an unlink or another
  /// spreadsheet meanwhile wins). The sheet stored, null when left as it
  /// is.
  Future<FsFormSheet?> updateSheet(
    FormRef ref,
    String spreadsheetId,
    void Function(FsFormSheet sheet) update,
  ) async {
    var sheetRef = this.sheetRef(ref);
    return await firestore.cvRunTransaction((txn) async {
      var sheet = await txn.refGet(sheetRef);
      if (!sheet.exists || sheet.spreadsheetId.v != spreadsheetId) {
        return null;
      }
      update(sheet);
      txn.refSet(sheetRef, sheet);
      return sheet;
    });
  }

  /// Stores [entry] ([putEntry]); the stored entry, its path set.
  Future<FsFormEntry> addEntry(FormRef ref, FsFormEntry entry) async =>
      (await putEntry(ref, entry)).entry;

  /// [putEntry], telling whether the entry was [added] (false: it was
  /// stored already, [entry] is the one stored now).
  Future<({FsFormEntry entry, bool added})> storeEntry(
    FormRef ref,
    FsFormEntry entry,
  ) async {
    var (entry: stored, :result) = await putEntry(ref, entry);
    return (entry: stored, added: result == FormEntryPutResult.added);
  }

  /// Stores [entry] (its project, form, version, respondent, times and
  /// answers set) and counts it in the summary unless it is a test, in one
  /// transaction. Its id is [formEntryId]: a respondent sending again with
  /// the same user timestamp sends the same entry.
  ///
  /// Sent again with other answers (corrected after a send that seemed to
  /// fail), it replaces the entry stored and the summary is corrected; it
  /// keeps its first `created`, so its time in the list and the day the
  /// respondent has to withdraw it do not move. After that day
  /// ([formEntryWithdrawDelay]) the stored entry no longer changes
  /// ([FormEntryPutResult.tooLate]). Sent again once deleted, it is a new
  /// entry.
  ///
  /// The answers are compared as [form] (the one [entry] was checked
  /// against, when given) reads them: the answer to a question removed from
  /// the form since is not a change.
  ///
  /// Returns the entry stored now, its path set.
  Future<({FsFormEntry entry, FormEntryPutResult result})> putEntry(
    FormRef ref,
    FsFormEntry entry, {
    CvFormDefinitionMixin? form,
  }) async {
    var entryRef = this.entryRef(
      ref,
      formEntryId(uid: entry.uid.v!, userTimestamp: entry.userTimestamp.v!),
    );
    var summaryRef = this.summaryRef(ref);
    var answers = entry.answers.v ?? const <CvFormAnswer>[];
    var sent = entry.created.v!;
    return await firestore.cvRunTransaction((txn) async {
      var existing = await txn.refGet(entryRef);
      if (!existing.exists) {
        entry.created.v = sent;
        if (!entry.isTest) {
          var summary = await txn.refGet(summaryRef);
          _setSummaryRef(summary, ref);
          formSummaryApply(summary, answers);
          summary.lastEntry.v = sent;
          txn.refSet(summaryRef, summary);
        }
        txn.refSet(entryRef, entry);
        return (
          entry: entry..path = entryRef.path,
          result: FormEntryPutResult.added,
        );
      }

      var before = existing.answers.v ?? const <CvFormAnswer>[];
      if (existing.isTest == entry.isTest &&
          _sameAnswers(
            form == null ? before : formValidateAnswers(form, before).answers,
            answers,
          )) {
        return (entry: existing, result: FormEntryPutResult.unchanged);
      }
      if (_isWithdrawDelayOver(existing, sent.toDateTime())) {
        return (entry: existing, result: FormEntryPutResult.tooLate);
      }
      if (!existing.isTest || !entry.isTest) {
        var summary = await txn.refGet(summaryRef);
        _setSummaryRef(summary, ref);
        if (existing.isTest) {
          formSummaryApply(summary, answers);
          summary.lastEntry.v ??= existing.created.v;
        } else if (entry.isTest) {
          formSummaryApply(summary, before, sign: -1);
        } else {
          formSummaryReplace(summary, before: before, after: answers);
        }
        txn.refSet(summaryRef, summary);
      }
      entry.created.v = existing.created.v;
      txn.refSet(entryRef, entry);
      return (
        entry: entry..path = entryRef.path,
        result: FormEntryPutResult.changed,
      );
    });
  }

  /// Whether [before] and [after] answer the same questions the same way.
  static bool _sameAnswers(
    List<CvFormAnswer> before,
    List<CvFormAnswer> after,
  ) {
    var beforeById = formAnswersById(before);
    var afterById = formAnswersById(after);
    return beforeById.length == afterById.length &&
        afterById.entries.every(
          (entry) => entry.value == beforeById[entry.key],
        );
  }

  /// Whether the respondent of [entry] may no longer withdraw nor change it
  /// at [now].
  static bool _isWithdrawDelayOver(FsFormEntry entry, DateTime now) {
    var created = entry.created.v?.toDateTime();
    return created == null || now.difference(created) > formEntryWithdrawDelay;
  }

  static void _setSummaryRef(FsFormSummary summary, FormRef ref) {
    summary
      ..projectId.v = ref.projectId
      ..dataId.v = ref.dataId
      ..formId.v = ref.formId;
  }

  /// Deletes the entry [entryId] and takes its answers out of the summary,
  /// in one transaction.
  ///
  /// With [uid], as the respondent: only their own entry, stored less than
  /// [formEntryWithdrawDelay] before [now]. Without, as an organizer.
  Future<FormEntryDeleteResult> deleteEntry(
    FormRef ref,
    String entryId, {
    String? uid,
    required DateTime now,
  }) async {
    var entryRef = this.entryRef(ref, entryId);
    var summaryRef = this.summaryRef(ref);
    return await firestore.cvRunTransaction((txn) async {
      var entry = await txn.refGet(entryRef);
      if (!entry.exists) {
        return FormEntryDeleteResult.notFound;
      }
      if (uid != null) {
        if (entry.uid.v != uid) {
          return FormEntryDeleteResult.notFound;
        }
        if (_isWithdrawDelayOver(entry, now)) {
          return FormEntryDeleteResult.tooLate;
        }
      }
      if (!entry.isTest) {
        var summary = await txn.refGet(summaryRef);
        if (summary.exists) {
          formSummaryApply(summary, entry.answers.v ?? const [], sign: -1);
          txn.refSet(summaryRef, summary);
        }
      }
      txn.refDelete(entryRef);
      return FormEntryDeleteResult.deleted;
    });
  }

  /// The entries of a form, the last stored first, [limit] at most, those
  /// stored before [before] only when set (the next page); the test ones
  /// are among them ([FormEntryMixinExt.isTest]).
  Future<List<FsFormEntry>> getEntries(
    FormRef ref, {
    int? limit,
    Timestamp? before,
  }) async {
    var query = entryCollection(
      ref,
    ).query().orderBy(_entryModel.created.name, descending: true);
    if (before != null) {
      query = query.startAfter(values: [before]);
    }
    if (limit != null) {
      query = query.limit(limit);
    }
    return await query.get(firestore);
  }

  /// Deletes what is kept about the forms of the project [projectId], whose
  /// purge it is (`FormServerHandler.onEntityPurge`): the entries (the test
  /// ones too), the summaries, the sheets and the links of their
  /// spreadsheets, which are left as they are. The reports stay, for the
  /// admins of the app: a form reported could be made to disappear with its
  /// project.
  ///
  /// The forms of a missing or deleted project take no entry
  /// ([hasProject]): nothing comes meanwhile.
  Future<void> purgeProject(String projectId) async {
    var links = CvDocumentReference<CvFirestoreDocument>('app/$app')
        .collection<FsFormSpreadsheetLink>(formSpreadsheetLinkCollectionId)
        .query()
        .where(FsFormSpreadsheetLink().projectId.name, isEqualTo: projectId);
    for (var link in await links.get(firestore)) {
      await link.ref.delete(firestore);
    }
    await firestore
        .doc('app/$app/$formResultCollectionId/$projectId')
        .recursiveDelete(firestore);
  }

  /// The summary of a form, null before its first entry.
  Future<FsFormSummary?> getSummary(FormRef ref) async {
    var summary = await summaryRef(ref).get(firestore);
    return summary.exists ? summary : null;
  }

  /// Counts the summary of a form again from all its entries and stores it:
  /// after a delete left a bound unknown, or a change of the counting.
  ///
  /// Not in a transaction: an entry stored meanwhile may be missed, run it
  /// on a closed form or again.
  Future<FsFormSummary> rebuildSummary(FormRef ref) async {
    var entries = await getEntries(ref);
    var summary = FsFormSummary();
    _setSummaryRef(summary, ref);
    formSummaryRebuild(summary, entries);
    Timestamp? last;
    for (var entry in entries) {
      var created = entry.created.v;
      if (!entry.isTest &&
          created != null &&
          (last == null || created.compareTo(last) > 0)) {
        last = created;
      }
    }
    summary.lastEntry.setValue(last);
    await summaryRef(ref).set(firestore, summary);
    return summary..path = summaryRef(ref).path;
  }
}

final _entryModel = FsFormEntry();
