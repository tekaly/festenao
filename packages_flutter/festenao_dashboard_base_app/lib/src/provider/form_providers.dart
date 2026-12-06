/// The form providers: the forms of a project (its `data/form` synced
/// database, opened like the content one) and the api client that reads
/// their answers.
///
/// The definitions live at `app/<app>/project/<projectId>/data/form`
/// (synced, the project rules), the answers on the server only
/// (`form/entry_list`, the writers of the project).
library;

import 'package:festenao_common/api/festenao_api_client.dart';
import 'package:festenao_common/data/festenao_media_sdb_synchronizer.dart'
    show SyncedMediaCacheOptions;
import 'package:festenao_dashboard_base_app/src/provider/sdb_db_providers.dart';
import 'package:festenao_form_common/festenao_form_common.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tkcms_common/tkcms_api.dart';

var _formContentOptionsAdded = false;

/// Declares how the `form` data id of a project is opened (its schema, no
/// media prefetched); called by [formCatalogProvider], idempotent.
void dashboardFormInitContentOptions() {
  if (_formContentOptionsAdded) {
    return;
  }
  _formContentOptionsAdded = true;
  SdbProjectContent.addContentOptions(
    SdbProjectContentOptions(
      dataId: formDataIdDefault,
      openDatabaseOptions: formOpenDatabaseOptions,
      mediaCacheOptions: const SyncedMediaCacheOptions.lru(),
    ),
  );
}

/// The forms of the project [projectId]: its `form` synced database, kept
/// open and synchronized with the other project databases.
final formCatalogProvider = FutureProvider.family<FormCatalogSdb, String>((
  ref,
  projectId,
) async {
  dashboardFormInitContentOptions();
  var content = await ref.watch(
    projectContentProvider(projectId, formDataIdDefault).future,
  );
  await content.ready;
  return FormCatalogSdb(db: await content.syncedSdb.database);
}, name: 'formCatalog');

/// The api service the answers of the forms are read through, null when
/// the app has none (the forms are edited without it, their answers are
/// not shown).
///
/// Defaults to the global festenao api service; an app overrides it with
/// its own.
final formApiServiceProvider = Provider<TkCmsApiServiceBaseV2?>(
  (ref) => globalFestenaoApiServiceOrNull,
  name: 'formApiService',
);

/// The form api client of the project [projectId], null without api
/// service.
final formApiClientProvider = Provider.family<FormApiClient?, String>((
  ref,
  projectId,
) {
  var apiService = ref.watch(formApiServiceProvider);
  if (apiService == null) {
    return null;
  }
  return FormApiClient(apiService: apiService, projectId: projectId);
}, name: 'formApiClient');
