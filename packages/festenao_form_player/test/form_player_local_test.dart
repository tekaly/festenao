import 'dart:async';

import 'package:festenao_form/festenao_form.dart';
import 'package:festenao_form_common/festenao_form_api.dart'
    show ApiFormAddEntryResult, ApiFormGetResult, CvFormAnswerError;
import 'package:festenao_form_player/festenao_form_player.dart';
import 'package:tekartik_prefs/prefs_light.dart';
import 'package:test/test.dart';

/// A server answering each send with [onSend], counting them.
class _SendApi implements FormPlayerApi {
  final Future<ApiFormAddEntryResult> Function(String formId) onSend;
  final sent = <String>[];

  _SendApi(this.onSend);

  @override
  Future<ApiFormGetResult> getForm({
    required String projectId,
    required String formId,
  }) => throw UnimplementedError();

  @override
  Future<ApiFormAddEntryResult> addEntry({
    required String projectId,
    required String formId,
    required String uid,
    required DateTime userTimestamp,
    required List<CvFormAnswer> answers,
    int? formVersion,
  }) {
    sent.add(formId);
    return onSend(formId);
  }
}

ApiFormAddEntryResult _stored() => ApiFormAddEntryResult()..entryId.v = 'e1';

ApiFormAddEntryResult _refused() => ApiFormAddEntryResult()
  ..errors.v = [
    CvFormAnswerError()
      ..questionId.v = 'name'
      ..code.v = formAnswerErrorRequired,
  ];

FormPlayerPendingEntry _entry(String formId, {String time = '2026-12-06'}) =>
    FormPlayerPendingEntry()
      ..projectId.v = 'p1'
      ..formId.v = formId
      ..uid.v = 'r1'
      ..userTimestamp.v = '${time}T10:00:00.000Z'
      ..formVersion.v = 1
      ..answers.v = [
        CvFormAnswer()
          ..id.v = 'remark'
          ..text.v = 'Bien',
      ];

void main() {
  late FormPlayerLocal local;

  setUp(() {
    local = FormPlayerLocal.memory();
  });

  test('a form kept, then forgotten with its answers', () async {
    expect(await local.readForm(projectId: 'p1', formId: 'f1'), isNull);
    await local.writeForm(
      projectId: 'p1',
      formId: 'f1',
      result: ApiFormGetResult()
        ..open.v = true
        ..form.v = (CvFormDefinition()
          ..name.v = 'Sondage'
          ..questions.v = [
            CvFormQuestion()
              ..id.v = 'remark'
              ..type.v = formQuestionTypeText,
          ]),
    );
    var kept = (await local.readForm(projectId: 'p1', formId: 'f1'))!;
    expect(kept.open.v, isTrue);
    expect(kept.form.v!.questionList.single.id.v, 'remark');
    // Another project, same form id.
    expect(await local.readForm(projectId: 'p2', formId: 'f1'), isNull);

    await local.addPending(_entry('f1'));
    await local.addPending(_entry('f2'));
    await local.forgetForm(projectId: 'p1', formId: 'f1');
    expect(await local.readForm(projectId: 'p1', formId: 'f1'), isNull);
    expect([for (var e in await local.readPending()) e.formId.v], ['f2']);
  });

  test('one pending entry per form, removed only itself', () async {
    await local.addPending(_entry('f1'));
    await local.addPending(_entry('f2'));
    var newer = _entry('f1', time: '2026-12-07');
    await local.addPending(newer);
    var pending = await local.readPending();
    expect([for (var e in pending) e.formId.v], ['f2', 'f1']);
    expect(pending.last.answers.v!.single.text.v, 'Bien');
    expect(
      (await local.readPendingOf(
        projectId: 'p1',
        formId: 'f1',
      ))!.userTimestamp.v,
      newer.userTimestamp.v,
    );
    // The older one of f1 is no longer there: nothing removed.
    await local.removePending(_entry('f1'));
    expect(await local.readPending(), hasLength(2));
    await local.removePending(newer);
    expect([for (var e in await local.readPending()) e.formId.v], ['f2']);
  });

  test(
    'sent: stored and gone forgotten, failed kept, refused marked',
    () async {
      var api = _SendApi(
        (formId) async => switch (formId) {
          'stored' => _stored(),
          'refused' => _refused(),
          'closed' => throw FormPlayerClosedException(
            projectId: 'p1',
            formId: formId,
          ),
          'deleted' => throw FormPlayerNotFoundException(
            projectId: 'p1',
            formId: formId,
          ),
          _ => throw StateError('offline'),
        },
      );
      Future<FormPlayerSendStatus> send(String formId) async =>
          (await local.send(api, _entry(formId))).status;
      expect(await send('stored'), FormPlayerSendStatus.stored);
      expect(await send('closed'), FormPlayerSendStatus.gone);
      expect(await send('deleted'), FormPlayerSendStatus.gone);
      expect(await send('offline'), FormPlayerSendStatus.failed);
      expect(await send('refused'), FormPlayerSendStatus.refused);
      var pending = await local.readPending();
      expect([for (var e in pending) e.formId.v], ['offline', 'refused']);
      expect([for (var e in pending) e.refused.v], [null, isTrue]);

      // At the next start: the failed one sent again, not the refused one.
      api.sent.clear();
      await local.sendPending(api);
      expect(api.sent, ['offline']);
      // The form shown skipped (its page sends its own).
      api.sent.clear();
      await local.sendPending(
        api,
        skip: (entry) => entry.isOf(projectId: 'p1', formId: 'offline'),
      );
      expect(api.sent, isEmpty);
    },
  );

  test('corrected too late: sent as a new entry, once', () async {
    var times = <String?>[];
    var stored = '2026-12-06T10:00:00.000Z';
    var online = true;
    late FormPlayerPendingEntry entry;
    var api = _SendApi((formId) async {
      times.add(entry.userTimestamp.v);
      if (entry.userTimestamp.v == stored) {
        throw FormPlayerTooLateException(projectId: 'p1', formId: formId);
      }
      return online ? _stored() : throw StateError('offline');
    });
    entry = _entry('f1');
    expect((await local.send(api, entry)).status, FormPlayerSendStatus.stored);
    expect(times, hasLength(2));
    expect(times.first, stored);
    expect(entry.userDateTime.isAfter(DateTime.utc(2026, 12, 7)), isTrue);
    expect(await local.readPending(), isEmpty);

    // The new entry not sent: kept with its own time.
    online = false;
    entry = _entry('f1');
    expect((await local.send(api, entry)).status, FormPlayerSendStatus.failed);
    var pending = (await local.readPending()).single;
    expect(pending.userTimestamp.v, entry.userTimestamp.v);
    expect(pending.userTimestamp.v, isNot(stored));

    // Refused as too late again and again: given up, kept.
    stored = '';
    var always = _SendApi(
      (formId) async =>
          throw FormPlayerTooLateException(projectId: 'p1', formId: formId),
    );
    entry = _entry('f2');
    expect(
      (await local.send(always, entry)).status,
      FormPlayerSendStatus.failed,
    );
    expect(always.sent, hasLength(2));
  });

  test('the same entry sent twice at once: one send', () async {
    var answer = Completer<ApiFormAddEntryResult>();
    var api = _SendApi((_) => answer.future);
    var first = local.send(api, _entry('f1'));
    var second = local.send(api, _entry('f1'));
    // Kept before the answer.
    await Future<void>.delayed(Duration.zero);
    expect(await local.readPending(), hasLength(1));
    answer.complete(_stored());
    expect((await first).status, FormPlayerSendStatus.stored);
    expect((await second).status, FormPlayerSendStatus.stored);
    expect(api.sent, ['f1']);
    expect(await local.readPending(), isEmpty);
  });

  test('a store that fails: nothing kept, nothing thrown', () async {
    var broken = FormPlayerLocal(
      KvStore(
        getString: (_) async => throw StateError('no storage'),
        setString: (_, _) async => throw StateError('no storage'),
      ),
    );
    await broken.addPending(_entry('f1'));
    expect(await broken.readPending(), isEmpty);
    var api = _SendApi((_) async => _stored());
    expect(
      (await broken.send(api, _entry('f1'))).status,
      FormPlayerSendStatus.stored,
    );
    // Not json: ignored.
    var memory = PrefsMemory();
    await memory.setString('pending', '[{"formId": 3}, "x"]');
    expect(await FormPlayerLocal(memory.kvStore).readPending(), isEmpty);
  });
}
