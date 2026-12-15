import 'dart:typed_data';

import 'mime_type.dart';

/// A file dropped or pasted: a file of the computer (desktop), a file of
/// the browser, an image of the clipboard, or bytes in memory.
///
/// The Flutter and web versions give their own; [DataTransferFile.fromBytes]
/// holds bytes in memory (a test, an image of the clipboard, a download).
abstract class DataTransferFile {
  /// For the implementations.
  DataTransferFile();

  /// A file of [bytes] in memory named [name] (empty by default); its
  /// [mimeType] is the one given, else read from [name], else from the
  /// first bytes.
  factory DataTransferFile.fromBytes(
    Uint8List bytes, {
    String name,
    String? mimeType,
  }) = _DataTransferBytesFile;

  /// The name of the file, without its folder (`song.mp3`); a made-up name
  /// for an image of the clipboard (`image.png`).
  String get name;

  /// The path of the file on the computer, null when it has none (the web,
  /// bytes in memory).
  String? get path => null;

  /// The type of its content (`audio/mpeg`), null when unknown.
  String? get mimeType;

  /// Whether it is a folder (dropped from a file manager): it has no bytes,
  /// read its files with [listFiles].
  bool get isDirectory => false;

  /// The files of this folder and of its sub folders (not the folders),
  /// sorted by their path in it; empty for a file, or where the platform
  /// cannot read the folder.
  Future<List<DataTransferFile>> listFiles() async => const [];

  /// Whether it is an image, from its [mimeType], else from its [name].
  bool get isImage =>
      !isDirectory &&
      dataTransferIsImageMimeType(
        mimeType ?? dataTransferMimeTypeFromName(name),
      );

  /// The size of the file in bytes.
  Future<int> length();

  /// The content of the file; throws for a folder.
  Future<Uint8List> readAsBytes();

  @override
  String toString() =>
      'DataTransferFile(${path ?? name}${mimeType == null ? '' : ', $mimeType'}'
      '${isDirectory ? ', folder' : ''})';
}

class _DataTransferBytesFile extends DataTransferFile {
  _DataTransferBytesFile(this._bytes, {this.name = '', String? mimeType})
    : mimeType =
          mimeType ??
          dataTransferMimeTypeFromName(name) ??
          dataTransferMimeTypeFromBytes(_bytes);

  final Uint8List _bytes;

  @override
  final String name;

  @override
  final String? mimeType;

  @override
  Future<int> length() async => _bytes.length;

  @override
  Future<Uint8List> readAsBytes() async => _bytes;
}
