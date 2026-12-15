import 'dart:typed_data';

/// The mime type of the common extensions of the files dropped or pasted
/// (lower case, without the dot).
const _mimeTypeByExtension = <String, String>{
  'jpg': 'image/jpeg',
  'jpeg': 'image/jpeg',
  'png': 'image/png',
  'gif': 'image/gif',
  'webp': 'image/webp',
  'bmp': 'image/bmp',
  'svg': 'image/svg+xml',
  'mp3': 'audio/mpeg',
  'm4a': 'audio/mp4',
  'aac': 'audio/aac',
  'ogg': 'audio/ogg',
  'opus': 'audio/ogg',
  'flac': 'audio/flac',
  'wav': 'audio/wav',
  'mp4': 'video/mp4',
  'webm': 'video/webm',
  'pdf': 'application/pdf',
  'zip': 'application/zip',
  'json': 'application/json',
  'txt': 'text/plain',
  'csv': 'text/csv',
  'html': 'text/html',
  'md': 'text/markdown',
};

/// The extension of [name] in lower case, without the dot (`mp3` for
/// `Song.MP3`), null when it has none.
String? dataTransferFileExtension(String name) {
  var slash = name.lastIndexOf(RegExp(r'[/\\]'));
  var base = slash < 0 ? name : name.substring(slash + 1);
  var dot = base.lastIndexOf('.');
  if (dot <= 0 || dot == base.length - 1) {
    return null;
  }
  return base.substring(dot + 1).toLowerCase();
}

/// The mime type of a file named [name] from its extension (`audio/mpeg`
/// for `song.mp3`), null when the extension is unknown.
String? dataTransferMimeTypeFromName(String name) {
  var extension = dataTransferFileExtension(name);
  return extension == null ? null : _mimeTypeByExtension[extension];
}

/// The extension of a [mimeType] (`png` for `image/png`, `jpg` for
/// `image/jpeg`), null when unknown.
String? dataTransferExtensionFromMimeType(String mimeType) {
  if (mimeType == 'image/jpeg') {
    return 'jpg';
  }
  if (mimeType == 'audio/mpeg') {
    return 'mp3';
  }
  for (var entry in _mimeTypeByExtension.entries) {
    if (entry.value == mimeType) {
      return entry.key;
    }
  }
  return null;
}

bool _startsWith(Uint8List bytes, List<int> prefix, [int offset = 0]) {
  if (bytes.length < offset + prefix.length) {
    return false;
  }
  for (var i = 0; i < prefix.length; i++) {
    if (bytes[offset + i] != prefix[i]) {
      return false;
    }
  }
  return true;
}

/// The mime type of [bytes] read from their first bytes, for the formats a
/// drop or a paste usually carries: `image/jpeg`, `image/png`, `image/gif`,
/// `image/webp`, `image/bmp`, `audio/mpeg` (an ID3 tag or an MPEG audio
/// frame), `application/pdf`, `application/zip`; null otherwise.
///
/// Use it when the name or the type given is missing or not trusted (an
/// image of the clipboard, a file with no extension).
String? dataTransferMimeTypeFromBytes(Uint8List bytes) {
  if (_startsWith(bytes, const [0xFF, 0xD8, 0xFF])) {
    return 'image/jpeg';
  }
  if (_startsWith(bytes, const [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A])) {
    return 'image/png';
  }
  if (_startsWith(bytes, 'GIF8'.codeUnits)) {
    return 'image/gif';
  }
  if (_startsWith(bytes, 'RIFF'.codeUnits) &&
      _startsWith(bytes, 'WEBP'.codeUnits, 8)) {
    return 'image/webp';
  }
  if (_startsWith(bytes, 'BM'.codeUnits) && bytes.length > 14) {
    return 'image/bmp';
  }
  if (_startsWith(bytes, '%PDF'.codeUnits)) {
    return 'application/pdf';
  }
  if (_startsWith(bytes, const [0x50, 0x4B, 0x03, 0x04])) {
    return 'application/zip';
  }
  if (_startsWith(bytes, 'ID3'.codeUnits)) {
    return 'audio/mpeg';
  }
  // An MPEG audio frame: 11 sync bits, layer III, II or I (not reserved).
  if (bytes.length >= 2 &&
      bytes[0] == 0xFF &&
      (bytes[1] & 0xE0) == 0xE0 &&
      (bytes[1] & 0x06) != 0 &&
      (bytes[1] & 0x18) != 0x08) {
    return 'audio/mpeg';
  }
  return null;
}

/// Whether [mimeType] is the one of an image (`image/...`).
bool dataTransferIsImageMimeType(String? mimeType) =>
    mimeType?.startsWith('image/') ?? false;
