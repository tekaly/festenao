import 'dart:convert';

import 'package:tekartik_app_crypto/encrypt.dart';
import 'package:tekartik_app_crypto/password_generator.dart';
import 'package:tekartik_firebase_auth_rest/auth_rest.dart'
    show GoogleAuthOptions;

/// The `type` of the obfuscated json of a "Desktop app" OAuth client
/// ([FestenaoGoogleDesktopAuth.toEncMap]).
const festenaoGoogleDesktopAuthEncType = 'google_desktop_auth_enc';

/// The key lengths aes takes as a password, in bytes.
const _encPasswordLengths = [16, 24, 32];

/// True when [map] is the obfuscated json of a desktop OAuth client
/// ([FestenaoGoogleDesktopAuth.toEncMap]).
bool festenaoGoogleDesktopAuthMapIsEnc(Map? map) =>
    map != null &&
    map['type'] == festenaoGoogleDesktopAuthEncType &&
    map['enc'] is String &&
    map['password'] is String;

/// A "Desktop app" OAuth client of a firebase project: the Google sign in of
/// its users from a desktop ([toGoogleAuthOptions], given to
/// `festenaoInitFirebaseRestApp` as `googleUserAuthOptions`).
///
/// Committed in an app like a service account: obfuscated
/// ([toEncMap], read back by [FestenaoGoogleDesktopAuth.fromEncMap]), from
/// the json Google Cloud gives for the client
/// ([FestenaoGoogleDesktopAuth.fromClientJson]).
class FestenaoGoogleDesktopAuth {
  /// The client id (`123-abc.apps.googleusercontent.com`): not a secret.
  final String clientId;

  /// The client secret: that of a desktop client ships with the app.
  final String clientSecret;

  /// The Google Cloud project of the client, when known.
  final String? projectId;

  /// A desktop OAuth client.
  const FestenaoGoogleDesktopAuth({
    required this.clientId,
    required this.clientSecret,
    this.projectId,
  });

  /// The client of [json]: the json Google Cloud gives for an OAuth client
  /// of the "Desktop app" type (`{"installed": {...}}`, its download), or
  /// its inner map (`client_id`, `client_secret`, `project_id`).
  ///
  /// Throws an [ArgumentError] when [json] has no client id and secret; the
  /// message never quotes a value.
  factory FestenaoGoogleDesktopAuth.fromClientJson(Map json) {
    var client = _clientOf(json);
    if (client == null) {
      throw ArgumentError(
        'The desktop OAuth client has no client_id and client_secret',
      );
    }
    return client;
  }

  /// The client of its obfuscated json [encMap] ([toEncMap]).
  ///
  /// Throws a [StateError] when [encMap] is not one, does not decrypt (a
  /// wrong password, a damaged text), or is not the client it says in clear;
  /// the message never quotes a value.
  factory FestenaoGoogleDesktopAuth.fromEncMap(Map encMap) {
    if (!festenaoGoogleDesktopAuthMapIsEnc(encMap)) {
      throw StateError('Not an obfuscated desktop OAuth client');
    }
    FestenaoGoogleDesktopAuth? client;
    try {
      var decoded = jsonDecode(
        aesDecrypt(encMap['enc'] as String, encMap['password'] as String),
      );
      if (decoded is Map) {
        client = _clientOf(decoded);
      }
    } catch (_) {
      // Not decrypted: said below.
    }
    if (client == null) {
      throw StateError(
        'The obfuscated desktop OAuth client does not decrypt (enc or '
        'password)',
      );
    }
    if (encMap['client_id'] != client.clientId) {
      throw StateError(
        'The obfuscated desktop OAuth client is not the one it says in clear',
      );
    }
    return client;
  }

  /// The client of [json] ([FestenaoGoogleDesktopAuth.fromClientJson]), null
  /// when it has no client id and secret.
  static FestenaoGoogleDesktopAuth? _clientOf(Map json) {
    var client = json['installed'] is Map ? json['installed'] as Map : json;
    var clientId = client['client_id'];
    var clientSecret = client['client_secret'];
    if (clientId is! String ||
        clientId.isEmpty ||
        clientSecret is! String ||
        clientSecret.isEmpty) {
      return null;
    }
    var projectId = client['project_id'];
    return FestenaoGoogleDesktopAuth(
      clientId: clientId,
      clientSecret: clientSecret,
      projectId: projectId is String ? projectId : null,
    );
  }

  /// The obfuscated json of this client, as a map: the client id and the
  /// project id in clear, the client aes encrypted with [password] (`enc`),
  /// the password next to it.
  ///
  /// ```json
  /// {
  ///   "type": "google_desktop_auth_enc",
  ///   "client_id": "123-abc.apps.googleusercontent.com",
  ///   "project_id": "my-project",
  ///   "password": "<16, 24 or 32 characters>",
  ///   "enc": "<aes, base 64>"
  /// }
  /// ```
  ///
  /// The password is in the map: this hides the secret from a glance, a
  /// grep or a secret scanner, nothing more. [password] is 16, 24 or 32
  /// ascii characters, a random one by default. Throws an [ArgumentError]
  /// for another length.
  Map<String, Object?> toEncMap({String? password}) {
    password ??= generatePassword();
    if (!_encPasswordLengths.contains(utf8.encode(password).length)) {
      throw ArgumentError('The password must be 16, 24 or 32 ascii characters');
    }
    var client = {
      'client_id': clientId,
      'client_secret': clientSecret,
      'project_id': ?projectId,
    };
    return {
      'type': festenaoGoogleDesktopAuthEncType,
      'client_id': clientId,
      'project_id': ?projectId,
      'password': password,
      'enc': aesEncrypt(jsonEncode(client), password),
    };
  }

  /// The options of a Google sign in from a desktop with this client.
  GoogleAuthOptions toGoogleAuthOptions() => GoogleAuthOptions(
    clientId: clientId,
    clientSecret: clientSecret,
    projectId: projectId,
  );

  /// Its client id and project, never its secret.
  @override
  String toString() =>
      'FestenaoGoogleDesktopAuth($clientId${projectId == null ? '' : ', $projectId'})';
}
