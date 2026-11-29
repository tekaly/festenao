import 'package:festenao_common/data/object_storage.dart';
import 'package:tekartik_app_media/mime_type.dart';
import 'package:tekartik_common_utils/common_utils_import.dart';
import 'package:tkcms_common/tkcms_server.dart';

import '../src/data/storage/gdrive_api_service.dart';
import 'festenao_object_storage_download_stream.dart';

export 'festenao_object_storage_download_stream.dart';

/// Options for Object storage handler.
class FestenaoObjectStorageHandlerOptions {
  /// The delegate
  final ObjectStorage objectStorage;

  /// When set, `gdrive/getDownloadUrl` answers the api's own stream url
  /// (a token, served by [FestenaoObjectStorageDownloadStream]) instead of
  /// the storage's url (drive's `webContentLink`, which a browser cannot
  /// fetch).
  final FestenaoObjectStorageDownloadStream? downloadStream;

  /// True to refuse the commands that write (upload, delete): a server that
  /// only reads the storage.
  final bool readOnly;

  /// The commands that need a signed in user (`GdriveApiService.listCommand`
  /// to keep a folder from being browsed by anybody, say). The user only
  /// comes with the callable transport.
  final Set<String> authenticatedCommands;

  /// The most `gdrive/download` answers at once, a whole file or a part
  /// ([objectStorageApiDownloadMaxSize] by default): more is refused
  /// (`invalid-argument`) rather than taken in memory.
  final int maxDownloadSize;

  /// Creates a new [FestenaoObjectStorageHandlerOptions] with [objectStorage] delegate.
  const FestenaoObjectStorageHandlerOptions({
    required this.objectStorage,
    this.readOnly = false,
    this.authenticatedCommands = const {},
    this.downloadStream,
    this.maxDownloadSize = objectStorageApiDownloadMaxSize,
  });
}

/// Handler for Festenao object storage commands.
class FestenaoObjectStorageHandler
    implements FestenaoApiHandler, ApiCommandCatalogProvider {
  /// Options for the handler.
  final FestenaoObjectStorageHandlerOptions options;

  ObjectStorage get _objectStorage => options.objectStorage;

  static const _commands = {
    GdriveApiService.listCommand,
    GdriveApiService.getItemCommand,
    GdriveApiService.uploadCommand,
    GdriveApiService.downloadCommand,
    GdriveApiService.deleteCommand,
    GdriveApiService.getDownloadUrlCommand,
  };

  /// Creates a new [FestenaoObjectStorageHandler] with the given [options].
  FestenaoObjectStorageHandler({required this.options});

  /// The commands it serves: for a signed in user the ones of
  /// [FestenaoObjectStorageHandlerOptions.authenticatedCommands], for anyone
  /// the others; upload and delete are left out in
  /// [FestenaoObjectStorageHandlerOptions.readOnly] (always refused).
  @override
  List<ApiCommandDef> get commandDefs {
    // The nested item of the results needs its builder.
    initGdriveApiBuilders();
    ApiCommandDef def(
      String name,
      String description, {
      bool readOnly = false,
      required CvModel Function() newQuery,
      required CvModel Function() newResult,
    }) => ApiCommandDef(
      name: name,
      description: description,
      access: options.authenticatedCommands.contains(name)
          ? ApiCommandAccess.user
          : ApiCommandAccess.public,
      readOnly: readOnly,
      newQuery: newQuery,
      newResult: newResult,
    );
    return [
      def(
        GdriveApiService.listCommand,
        'Lists the items at path in the object storage, maxResults of them '
        'from pageToken; answers the token of the next page.',
        readOnly: true,
        newQuery: GdriveApiListQuery.new,
        newResult: GdriveApiListResult.new,
      ),
      def(
        GdriveApiService.getItemCommand,
        'Answers the item at path: its name, size, mime type, whether it is '
        'a folder and when it was modified.',
        readOnly: true,
        newQuery: GdriveApiGetItemQuery.new,
        newResult: GdriveApiGetItemResult.new,
      ),
      if (!options.readOnly)
        def(
          GdriveApiService.uploadCommand,
          'Uploads content (base64) as name at path, of mimeType (binary by '
          'default); answers the item created.',
          newQuery: GdriveApiUploadQuery.new,
          newResult: GdriveApiUploadResult.new,
        ),
      def(
        GdriveApiService.downloadCommand,
        'Answers the content at path (base64): the whole file, or the part '
        'of size bytes from start; more than the download size of the server '
        'is refused.',
        readOnly: true,
        newQuery: GdriveApiDownloadQuery.new,
        newResult: GdriveApiDownloadResult.new,
      ),
      if (!options.readOnly)
        def(
          GdriveApiService.deleteCommand,
          'Deletes the item at path.',
          newQuery: GdriveApiDeleteQuery.new,
          newResult: GdriveApiDeleteResult.new,
        ),
      def(
        GdriveApiService.getDownloadUrlCommand,
        'Answers a url downloading the item at path (the api\'s own stream '
        'url when the server has one, the storage\'s otherwise).',
        readOnly: true,
        newQuery: GdriveApiGetDownloadUrlQuery.new,
        newResult: GdriveApiGetDownloadUrlResult.new,
      ),
    ];
  }

  /// Handles the command if it's an object storage command, otherwise returns null.
  @override
  Future<ApiResult?> onCommandOrNull(ApiRequest apiRequest) async {
    var command = apiRequest.command.v!;
    if (!_commands.contains(command)) {
      return null;
    }
    if (options.readOnly &&
        (command == GdriveApiService.uploadCommand ||
            command == GdriveApiService.deleteCommand)) {
      throw ApiException(
        error: ApiError()
          ..code.v = HttpsErrorCode.permissionDenied
          ..noRetry.v = true
          ..message.v = 'Read only storage',
      );
    }
    if (options.authenticatedCommands.contains(command) &&
        apiRequest.userId.v == null) {
      throw ApiException(
        error: ApiError()
          ..code.v = HttpsErrorCode.unauthenticated
          ..noRetry.v = true
          ..message.v = 'User not authenticated',
      );
    }
    switch (command) {
      case GdriveApiService.listCommand:
        return await onListCommand(apiRequest);
      case GdriveApiService.getItemCommand:
        return await onGetItemCommand(apiRequest);
      case GdriveApiService.uploadCommand:
        return await onUploadCommand(apiRequest);
      case GdriveApiService.downloadCommand:
        return await onDownloadCommand(apiRequest);
      case GdriveApiService.deleteCommand:
        return await onDeleteCommand(apiRequest);
      case GdriveApiService.getDownloadUrlCommand:
        return await onGetDownloadUrlCommand(apiRequest);
    }

    return null;
  }

  GdriveApiItem _toApiItem(ObjectStorageMeta meta) {
    return GdriveApiItem()
      ..name.v = meta.name
      ..path.v = meta.path
      ..size.v = meta.size
      ..mimeType.v = meta.mimeType
      ..isLocation.v = meta.isLocation
      ..modified.v = meta.modified?.toUtc().toIso8601String();
  }

  /// Handles the list command.
  Future<ApiResult> onListCommand(ApiRequest apiRequest) async {
    var query = apiRequest.query<GdriveApiListQuery>();
    var response = await _objectStorage.list(
      query.path.v!,
      pageToken: query.pageToken.v,
      maxResults: query.maxResults.v,
    );
    return GdriveApiListResult()
      ..items.v = response.items.map(_toApiItem).toList()
      ..nextPageToken.v = response.nextPageToken;
  }

  /// Handles the get item command.
  Future<ApiResult> onGetItemCommand(ApiRequest apiRequest) async {
    var query = apiRequest.query<GdriveApiGetItemQuery>();
    var meta = await _objectStorage.getItem(query.path.v!);
    return GdriveApiGetItemResult()..item.v = _toApiItem(meta);
  }

  /// Handles the upload command.
  Future<ApiResult> onUploadCommand(ApiRequest apiRequest) async {
    var query = apiRequest.query<GdriveApiUploadQuery>();
    var data = Uint8List.fromList(base64Decode(query.content.v!));
    var mimeType = query.mimeType.v;
    var meta = await _objectStorage.upload(
      query.path.v!,
      name: query.name.v!,
      data: data,
      mimeType: mimeType ?? mimeTypeOctetStream,
    );
    return GdriveApiUploadResult()..item.v = _toApiItem(meta);
  }

  /// Handles the download command.
  Future<ApiResult> onDownloadCommand(ApiRequest apiRequest) async {
    var query = apiRequest.query<GdriveApiDownloadQuery>();
    var path = query.path.v!;
    var start = query.start.v;
    var size = query.size.v;
    var max = options.maxDownloadSize;
    Never tooBig(String what) => throw ApiException(
      error: ApiError()
        ..code.v = HttpsErrorCode.invalidArgument
        ..noRetry.v = true
        ..message.v =
            '$what, more than the $max bytes of a download: '
            'ask for parts (start, size)',
    );
    Uint8List data;
    if (start != null && size != null) {
      if (size > max) {
        tooBig('A part of $size bytes');
      }
      data = await _objectStorage.downloadPart(path, start, size);
    } else {
      var total = (await _objectStorage.getItem(path)).size;
      if (total != null && total > max) {
        tooBig('A file of $total bytes');
      }
      data = await _objectStorage.download(path);
    }
    return GdriveApiDownloadResult()..content.v = base64Encode(data);
  }

  /// Handles the get download url command.
  Future<ApiResult> onGetDownloadUrlCommand(ApiRequest apiRequest) async {
    var query = apiRequest.query<GdriveApiGetDownloadUrlQuery>();
    var path = query.path.v!;
    var downloadStream = options.downloadStream;
    var url = downloadStream != null
        ? downloadStream.downloadUrl(path).toString()
        : await _objectStorage.getDownloadUrl(path);
    return GdriveApiGetDownloadUrlResult()..url.v = url;
  }

  /// Handles the delete command.
  Future<ApiResult> onDeleteCommand(ApiRequest apiRequest) async {
    var query = apiRequest.query<GdriveApiDeleteQuery>();
    await _objectStorage.delete(query.path.v!);
    return GdriveApiDeleteResult();
  }
}

/// Handler for Festenao api commands commands.
abstract class FestenaApiHandler {
  /// Handles the command if it's an object storage command, otherwise returns null.
  Future<ApiResult?> onCommandOrNull(ApiRequest apiRequest);
}
