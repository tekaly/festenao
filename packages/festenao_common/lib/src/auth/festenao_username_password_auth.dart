import 'package:tekartik_app_crypto/enc_map.dart';

/// The `type` of the obfuscated map of a login
/// ([FestenaoUsernamePasswordAuth.toEncMap]).
const festenaoUsernamePasswordAuthEncType = 'username_password_auth_enc';

/// What a refused map is called in an error.
const _what = 'obfuscated login';

/// True when [map] is the obfuscated map of a login
/// ([FestenaoUsernamePasswordAuth.toEncMap]): its `type`, a `password` and
/// an `enc` text. Nothing is decrypted; false for null.
bool festenaoUsernamePasswordAuthMapIsEnc(Map? map) =>
    map != null &&
    map['type'] == festenaoUsernamePasswordAuthEncType &&
    encMapIsEnc(map);

/// A login, a user name and its password: an sftp or ftp account, a basic
/// auth, the account of a service. Nothing else: where it is used (a host, a
/// port, a folder) stays in the code that uses it.
///
/// Committed in an app like a service account: obfuscated ([toEncMap], read
/// back by [FestenaoUsernamePasswordAuth.fromEncMap]).
class FestenaoUsernamePasswordAuth {
  /// The user name, never empty in a login read back from its map.
  final String username;

  /// The password of [username].
  final String password;

  /// The login [username] with its [password].
  const FestenaoUsernamePasswordAuth({
    required this.username,
    required this.password,
  });

  /// The login of its obfuscated map [encMap] ([toEncMap]).
  ///
  /// Throws a [FormatException] when [encMap] is not one
  /// ([festenaoUsernamePasswordAuthMapIsEnc]), does not decrypt (a wrong
  /// password, a damaged text), or holds no user name and password; the
  /// message never quotes a value.
  factory FestenaoUsernamePasswordAuth.fromEncMap(Map encMap) {
    if (!festenaoUsernamePasswordAuthMapIsEnc(encMap)) {
      throw const FormatException('Not an $_what');
    }
    var secret = encMapDecode(encMap, what: _what);
    var username = secret['username'];
    var password = secret['password'];
    if (username is! String ||
        username.isEmpty ||
        password is! String ||
        password.isEmpty) {
      throw const FormatException('The $_what has no username and password');
    }
    return FestenaoUsernamePasswordAuth(username: username, password: password);
  }

  /// The obfuscated map of this login: the user name and the password aes
  /// encrypted with [encPassword] (`enc`), that password next to it. Nothing
  /// is in clear, the user name neither.
  ///
  /// ```json
  /// {
  ///   "type": "username_password_auth_enc",
  ///   "password": "<16, 24 or 32 characters>",
  ///   "enc": "<aes, base 64>"
  /// }
  /// ```
  ///
  /// The `password` of the map is [encPassword], the key of `enc`, not the
  /// password of the login. It is in the map: this hides the login from a
  /// glance, a grep or a secret scanner, nothing more.
  ///
  /// [encPassword] is 16, 24 or 32 ascii characters, a random one by
  /// default. Throws an [ArgumentError] for another length, or when the user
  /// name or the password of this login is empty.
  Map<String, Object?> toEncMap({String? encPassword}) {
    if (username.isEmpty || password.isEmpty) {
      throw ArgumentError('The login has no username and password');
    }
    return encMapEncode(
      {'username': username, 'password': password},
      type: festenaoUsernamePasswordAuthEncType,
      password: encPassword,
    );
  }

  /// Its user name, never its password.
  @override
  String toString() => 'FestenaoUsernamePasswordAuth($username)';
}
