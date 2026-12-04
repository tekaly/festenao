import 'package:festenao_common/firebase/firebase_google_desktop_auth.dart';
import 'package:test/test.dart';

// Fake values, the shape of the json Google Cloud gives for a desktop client.
const _clientId = '123-fake.apps.googleusercontent.com';
const _clientSecret = 'fake-desktop-secret';
const _password = '0123456789abcdef';

const _downloaded = {
  'installed': {
    'client_id': _clientId,
    'project_id': 'fake-project',
    'auth_uri': 'https://accounts.google.com/o/oauth2/auth',
    'token_uri': 'https://oauth2.googleapis.com/token',
    'client_secret': _clientSecret,
    'redirect_uris': ['http://localhost'],
  },
};

void main() {
  test('the downloaded json, obfuscated then read back', () {
    var auth = FestenaoGoogleDesktopAuth.fromClientJson(_downloaded);
    var encMap = auth.toEncMap(password: _password);
    expect(encMap['type'], festenaoGoogleDesktopAuthEncType);
    expect(encMap['client_id'], _clientId);
    expect(encMap['project_id'], 'fake-project');
    expect(encMap.toString(), isNot(contains(_clientSecret)));
    expect(festenaoGoogleDesktopAuthMapIsEnc(encMap), isTrue);

    var read = FestenaoGoogleDesktopAuth.fromEncMap(encMap);
    expect(read.clientId, _clientId);
    expect(read.clientSecret, _clientSecret);
    expect(read.projectId, 'fake-project');
    expect(read.toString(), isNot(contains(_clientSecret)));
    var options = read.toGoogleAuthOptions();
    expect(options.clientId, _clientId);
    expect(options.clientSecret, _clientSecret);
    expect(options.projectId, 'fake-project');
  });

  test('a map of the client id and secret, a random password', () {
    var encMap = FestenaoGoogleDesktopAuth.fromClientJson({
      'client_id': _clientId,
      'client_secret': _clientSecret,
    }).toEncMap();
    expect(encMap.containsKey('project_id'), isFalse);
    expect((encMap['password'] as String).length, anyOf(16, 24, 32));
    var read = FestenaoGoogleDesktopAuth.fromEncMap(encMap);
    expect(read.clientId, _clientId);
    expect(read.clientSecret, _clientSecret);
    expect(read.projectId, isNull);
  });

  test('refused, never quoting a value', () {
    expect(
      () => FestenaoGoogleDesktopAuth.fromClientJson({'client_id': _clientId}),
      throwsArgumentError,
    );
    var auth = FestenaoGoogleDesktopAuth.fromClientJson(_downloaded);
    expect(() => auth.toEncMap(password: 'short'), throwsArgumentError);
    var encMap = auth.toEncMap(password: _password);
    void expectStateError(Map map) {
      try {
        FestenaoGoogleDesktopAuth.fromEncMap(map);
        fail('read');
      } on StateError catch (e) {
        expect(e.message, isNot(contains(_clientSecret)));
        expect(e.message, isNot(contains(_password)));
      }
    }

    // A service account, a wrong password, another client id in clear.
    expectStateError({...encMap, 'type': 'service_account_enc'});
    expectStateError({...encMap, 'password': 'fedcba9876543210'});
    expectStateError({...encMap, 'client_id': 'other'});
    expect(festenaoGoogleDesktopAuthMapIsEnc(null), isFalse);
  });
}
