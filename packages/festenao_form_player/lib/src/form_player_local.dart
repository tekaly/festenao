import 'dart:convert';

import 'package:cv/cv.dart';
import 'package:festenao_form/festenao_form.dart';
import 'package:festenao_form_common/festenao_form_api.dart'
    show ApiFormAddEntryResult, ApiFormAddEntryResultExt, ApiFormGetResult;
import 'package:tekartik_prefs/prefs_light.dart';

import 'form_player_api.dart';

/// Answers sent and not yet acknowledged by the server: kept on the device
/// ([FormPlayerLocal]) until they are, sent again with the same [uid] and
/// [userTimestamp] (the server keeps one entry).
class FormPlayerPendingEntry extends CvModelBase {
  /// The project of the form.
  final projectId = CvField<String>('projectId');

  /// The form.
  final formId = CvField<String>('formId');

  /// The respondent id the answers were sent with.
  final uid = CvField<String>('uid');

  /// When the answers were first sent, on the device (ISO 8601, UTC).
  final userTimestamp = CvField<String>('userTimestamp');

  /// The version of the form that was played.
  final formVersion = CvField<int>('formVersion');

  /// The answers.
  final answers = CvModelListField<CvFormAnswer>('answers');

  /// The server refused the answers (the form changed since): sent again
  /// only from the page of the form, which shows them to be checked.
  final refused = CvField<bool>('refused');

  @override
  CvFields get fields => [
    projectId,
    formId,
    uid,
    userTimestamp,
    formVersion,
    answers,
    refused,
  ];
}

/// Helpers of [FormPlayerPendingEntry].
extension FormPlayerPendingEntryExt on FormPlayerPendingEntry {
  /// Whether this entry answers the form [formId] of [projectId].
  bool isOf({required String projectId, required String formId}) =>
      this.projectId.v == projectId && this.formId.v == formId;

  /// Whether [other] is the same entry (same form, respondent and time).
  bool isSameEntry(FormPlayerPendingEntry other) =>
      isOf(projectId: other.projectId.v ?? '', formId: other.formId.v ?? '') &&
      uid.v == other.uid.v &&
      userTimestamp.v == other.userTimestamp.v;

  /// The time of [userTimestamp], now when it does not parse.
  DateTime get userDateTime =>
      DateTime.tryParse(userTimestamp.v ?? '') ?? DateTime.now();
}

/// What became of a [FormPlayerLocal.send].
enum FormPlayerSendStatus {
  /// The server stored the entry: it is forgotten.
  stored,

  /// The server refused the answers (the form changed since they were
  /// given): the entry is kept, marked [FormPlayerPendingEntry.refused].
  refused,

  /// The form is gone or takes no answers any more: the entry is forgotten.
  gone,

  /// The send failed otherwise (the network, the server busy): the entry is
  /// kept, to be sent again.
  failed,
}

/// The outcome of a [FormPlayerLocal.send].
class FormPlayerSendResult {
  /// What became of the entry.
  final FormPlayerSendStatus status;

  /// The answer of the server when it answered ([FormPlayerSendStatus.stored]
  /// or [FormPlayerSendStatus.refused]).
  final ApiFormAddEntryResult? result;

  /// The failure ([FormPlayerSendStatus.gone] or
  /// [FormPlayerSendStatus.failed]).
  final Object? error;

  /// An outcome of [status], with the [result] of the server or the
  /// [error].
  const FormPlayerSendResult(this.status, {this.result, this.error});
}

/// What the page of the forms keeps on the device, in a [KvStore] (the
/// local storage of the browser): the forms read, so that a form opens
/// again when the network fails, and the answers not acknowledged yet
/// ([FormPlayerPendingEntry], at most one per form), sent again at the next
/// visit. A store that fails (a private window) never stops the page: it
/// then keeps nothing.
class FormPlayerLocal {
  /// Where the values are kept, as json texts.
  final KvStore store;

  /// The sends in progress, by entry: one send of an entry at a time.
  final _sending = <String, Future<FormPlayerSendResult>>{};

  /// The values of the page kept in [store].
  FormPlayerLocal(this.store) {
    initFormBuilders();
  }

  /// Kept in memory, for this run only (a page without storage, a test).
  FormPlayerLocal.memory() : this(PrefsMemory().kvStore);

  /// The key of the pending entries.
  static const _pendingKey = 'pending';

  /// The key of the form [formId] of [projectId].
  static String _formKey(String projectId, String formId) =>
      'form:${Uri.encodeComponent(projectId)}:${Uri.encodeComponent(formId)}';

  Future<Object?> _readJson(String key) async {
    try {
      var text = await store.getString(key);
      return text == null ? null : jsonDecode(text);
    } catch (_) {
      return null;
    }
  }

  Future<void> _writeJson(String key, Object? value) async {
    try {
      await store.setString(key, value == null ? null : jsonEncode(value));
    } catch (_) {
      // Nothing kept.
    }
  }

  /// The form [formId] of [projectId] as last read ([writeForm]), null when
  /// none was kept.
  Future<ApiFormGetResult?> readForm({
    required String projectId,
    required String formId,
  }) async {
    var map = await _readJson(_formKey(projectId, formId));
    if (map is! Map) {
      return null;
    }
    try {
      return ApiFormGetResult()..fromMap(map);
    } catch (_) {
      return null;
    }
  }

  /// Keeps the form [formId] of [projectId] as just read ([result]); a null
  /// [result] forgets it.
  Future<void> writeForm({
    required String projectId,
    required String formId,
    required ApiFormGetResult? result,
  }) => _writeJson(_formKey(projectId, formId), result?.toMap());

  /// The entries not acknowledged yet, oldest first.
  Future<List<FormPlayerPendingEntry>> readPending() async {
    var list = await _readJson(_pendingKey);
    if (list is! List) {
      return [];
    }
    var entries = <FormPlayerPendingEntry>[];
    for (var map in list) {
      if (map is Map) {
        try {
          var entry = FormPlayerPendingEntry()..fromMap(map);
          if (entry.projectId.v != null &&
              entry.formId.v != null &&
              entry.uid.v != null &&
              entry.userTimestamp.v != null) {
            entries.add(entry);
          }
        } catch (_) {
          // Not an entry: skipped.
        }
      }
    }
    return entries;
  }

  Future<void> _writePending(List<FormPlayerPendingEntry> entries) =>
      _writeJson(
        _pendingKey,
        entries.isEmpty ? null : [for (var entry in entries) entry.toMap()],
      );

  /// The entry not acknowledged yet of the form [formId] of [projectId],
  /// null when there is none.
  Future<FormPlayerPendingEntry?> readPendingOf({
    required String projectId,
    required String formId,
  }) async {
    for (var entry in await readPending()) {
      if (entry.isOf(projectId: projectId, formId: formId)) {
        return entry;
      }
    }
    return null;
  }

  /// Keeps [entry] until it is acknowledged, in place of the one of its
  /// form.
  Future<void> addPending(FormPlayerPendingEntry entry) async {
    var entries = await readPending();
    entries.removeWhere(
      (other) => other.isOf(
        projectId: entry.projectId.v ?? '',
        formId: entry.formId.v ?? '',
      ),
    );
    entries.add(entry);
    await _writePending(entries);
  }

  /// Forgets [entry] (and only it: a newer entry of its form stays).
  Future<void> removePending(FormPlayerPendingEntry entry) async {
    var entries = await readPending();
    var count = entries.length;
    entries.removeWhere((other) => other.isSameEntry(entry));
    if (entries.length != count) {
      await _writePending(entries);
    }
  }

  /// Forgets everything kept of the form [formId] of [projectId] (it no
  /// longer exists): its definition and its pending entry.
  Future<void> forgetForm({
    required String projectId,
    required String formId,
  }) async {
    await writeForm(projectId: projectId, formId: formId, result: null);
    var entries = await readPending();
    var count = entries.length;
    entries.removeWhere(
      (entry) => entry.isOf(projectId: projectId, formId: formId),
    );
    if (entries.length != count) {
      await _writePending(entries);
    }
  }

  /// Sends [entry] through [api] (kept first, see [addPending]) and keeps
  /// the store in step with the outcome ([FormPlayerSendStatus]). Never
  /// throws. A second call for the same entry while it is being sent gets
  /// the outcome of the first.
  ///
  /// Corrected too late to change the one stored before
  /// ([FormPlayerTooLateException]), it is sent as a new entry: its
  /// [FormPlayerPendingEntry.userTimestamp] is then the time of this send.
  Future<FormPlayerSendResult> send(
    FormPlayerApi api,
    FormPlayerPendingEntry entry,
  ) {
    var key = jsonEncode([
      entry.projectId.v,
      entry.formId.v,
      entry.uid.v,
      entry.userTimestamp.v,
    ]);
    return _sending[key] ??= _send(api, entry).whenComplete(() {
      _sending.remove(key);
    });
  }

  Future<FormPlayerSendResult> _send(
    FormPlayerApi api,
    FormPlayerPendingEntry entry, {
    bool asNew = false,
  }) async {
    await addPending(entry);
    FormPlayerSendResult outcome;
    try {
      var result = await api.addEntry(
        projectId: entry.projectId.v!,
        formId: entry.formId.v!,
        uid: entry.uid.v!,
        userTimestamp: entry.userDateTime,
        answers: entry.answers.v ?? const <CvFormAnswer>[],
        formVersion: entry.formVersion.v,
      );
      outcome = FormPlayerSendResult(
        result.isStored
            ? FormPlayerSendStatus.stored
            : FormPlayerSendStatus.refused,
        result: result,
      );
    } on FormPlayerNotFoundException catch (e) {
      outcome = FormPlayerSendResult(FormPlayerSendStatus.gone, error: e);
    } on FormPlayerClosedException catch (e) {
      outcome = FormPlayerSendResult(FormPlayerSendStatus.gone, error: e);
    } on FormPlayerTooLateException catch (e) {
      if (!asNew) {
        entry.userTimestamp.v = DateTime.timestamp().toIso8601String();
        return await _send(api, entry, asNew: true);
      }
      outcome = FormPlayerSendResult(FormPlayerSendStatus.failed, error: e);
    } catch (e) {
      outcome = FormPlayerSendResult(FormPlayerSendStatus.failed, error: e);
    }
    switch (outcome.status) {
      case FormPlayerSendStatus.stored:
      case FormPlayerSendStatus.gone:
        await removePending(entry);
      case FormPlayerSendStatus.refused:
        if (!(entry.refused.v ?? false)) {
          entry.refused.v = true;
          await addPending(entry);
        }
      case FormPlayerSendStatus.failed:
        break;
    }
    return outcome;
  }

  /// Sends again, through [api], the entries not acknowledged yet, but
  /// those refused (their form shows them to be checked) and those [skip]
  /// leaves out (the form shown: its page sends its own). One after the
  /// other; never throws.
  Future<void> sendPending(
    FormPlayerApi api, {
    bool Function(FormPlayerPendingEntry entry)? skip,
  }) async {
    for (var entry in await readPending()) {
      if ((entry.refused.v ?? false) || (skip?.call(entry) ?? false)) {
        continue;
      }
      await send(api, entry);
    }
  }
}
