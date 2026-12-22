import 'dart:convert';

import 'package:festenao_common/data/festenao_media_sdb.dart'
    show syncedSdbMediaSchemaStores;
import 'package:festenao_common/festenao_sdb.dart';
import 'package:festenao_form/festenao_form.dart';

import 'form_constants.dart';

/// A stored form: its definition ([CvFormDefinitionMixin]) and when it was
/// created and last changed. Its id is the form id of the api and of the
/// entries.
class SdbForm extends ScvStringRecordBase with CvFormDefinitionMixin {
  /// When it was created.
  final created = CvField<SdbTimestamp>('created');

  /// When it was last changed.
  final updated = CvField<SdbTimestamp>('updated');

  @override
  CvFields get fields => [...formDefinitionFields, created, updated];
}

/// The form model, for its field names.
final sdbFormModel = SdbForm();

/// The store of the forms.
final formStore = scvStringStoreFactory.store<SdbForm>(formStoreName);

/// The schema of [formStore], to add to the schema of a project database
/// that holds forms next to its own stores.
final formStoreSchema = formStore.schema();

/// The open options of a project database that only holds forms (data id
/// `formDataIdDefault`): [formStoreSchema] and the stores every festenao
/// synced database needs.
final formOpenDatabaseOptions = SdbOpenDatabaseOptions(
  version: 1,
  schema: SdbDatabaseSchema(
    stores: [formStoreSchema, ...syncedSdbMediaSchemaStores],
  ),
);

var _buildersInitialized = false;

/// Registers the form models, the stored one included (idempotent).
void initFormSdbBuilders() {
  if (_buildersInitialized) {
    return;
  }
  _buildersInitialized = true;
  initFormBuilders();
  cvAddConstructors([SdbForm.new]);
}

/// The forms of a database: any [SdbDatabase] whose schema includes
/// [formStoreSchema], a synced project database or a local one.
class FormCatalogSdb {
  /// The database.
  final SdbDatabase db;

  /// The forms of [db].
  FormCatalogSdb({required this.db}) {
    initFormSdbBuilders();
  }

  static int _compare(SdbForm a, SdbForm b) {
    var cmp = (b.updated.v ?? b.created.v ?? SdbTimestamp(0, 0)).compareTo(
      a.updated.v ?? a.created.v ?? SdbTimestamp(0, 0),
    );
    if (cmp != 0) {
      return cmp;
    }
    return (a.name.v ?? '').compareTo(b.name.v ?? '');
  }

  List<SdbForm> _sorted(List<SdbForm> list) => list.toList()..sort(_compare);

  /// Every form, the last changed first.
  Stream<List<SdbForm>> onForms() => formStore.onRecords(db).map(_sorted);

  /// Every form, the last changed first.
  Future<List<SdbForm>> getForms() async =>
      _sorted(await formStore.findRecords(db));

  /// The form [id], null when none.
  Stream<SdbForm?> onForm(String id) => formStore.record(id).onRecord(db);

  /// The form [id], null when none.
  Future<SdbForm?> getForm(String id) => formStore.record(id).get(db);

  /// Adds [form] (a draft unless it says otherwise) at version 1; the form
  /// with its id.
  Future<SdbForm> addForm(SdbForm form) async {
    var now = SdbTimestamp.now();
    form
      ..version.v = 1
      ..created.v = now
      ..updated.v = now;
    return await formStore.add(db, form);
  }

  /// Changes the form [id]: [update] modifies the current record. Its
  /// version is bumped and its update time set when its definition changed;
  /// nothing is written otherwise. Null when the form does not exist.
  Future<SdbForm?> updateForm(
    String id,
    void Function(SdbForm form) update,
  ) async {
    return await formStore.inTransaction(db, SdbTransactionMode.readWrite, (
      txn,
    ) async {
      var form = await formStore.record(id).get(txn);
      if (form == null) {
        return null;
      }
      var version = form.version.v ?? 0;
      var before = _definitionText(form);
      update(form);
      form.version.v = version;
      if (_definitionText(form) != before) {
        form
          ..version.v = version + 1
          ..updated.v = SdbTimestamp.now();
        await formStore.record(id).put(txn, form);
      }
      return form;
    });
  }

  /// Replaces the definition of the form [id] by [definition] (what an
  /// editor saves: every field of the definition, the ones it no longer
  /// has removed), its version aside. As [updateForm]: the version is
  /// bumped when something changed, null when the form does not exist.
  Future<SdbForm?> setFormDefinition(
    String id,
    CvFormDefinitionMixin definition,
  ) {
    var columns = [
      for (var field in definition.formDefinitionFields) field.name,
    ];
    var map = definition.toFormDefinition().toMap(columns: columns);
    return updateForm(id, (form) {
      for (var field in form.formDefinitionFields) {
        field.clear();
      }
      form.fromMap(map, columns: columns);
    });
  }

  /// The definition of [form] without its version, as a text to compare.
  static String _definitionText(SdbForm form) =>
      jsonEncode((form.toFormDefinition()..version.clear()).toMap());

  /// Deletes the form [id]. Its entries stay on the server, and so does the
  /// link of its Google sheet: unlink it first (`FormApiClient.setSheet`).
  Future<void> deleteForm(String id) => formStore.record(id).delete(db);
}
