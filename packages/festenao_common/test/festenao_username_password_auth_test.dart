import 'package:festenao_common/auth/festenao_username_password_auth.dart';
import 'package:test/test.dart';

// Fake values.
const _username = 'fake-user';
const _password = r'fake p@ss "w$rd" é';
const _encPassword = '0123456789abcdef';

void main() {
  const auth = FestenaoUsernamePasswordAuth(
    username: _username,
    password: _password,
  );

  test('obfuscated then read back', () {
    var encMap = auth.toEncMap(encPassword: _encPassword);
    expect(encMap.keys, ['type', 'password', 'enc']);
    expect(encMap['type'], festenaoUsernamePasswordAuthEncType);
    expect(encMap['password'], _encPassword);
    // Nothing in clear, the user name neither.
    expect(encMap.toString(), isNot(contains(_username)));
    expect(encMap.toString(), isNot(contains(_password)));
    expect(festenaoUsernamePasswordAuthMapIsEnc(encMap), isTrue);

    var read = FestenaoUsernamePasswordAuth.fromEncMap(encMap);
    expect(read.username, _username);
    expect(read.password, _password);
    expect(read.toString(), contains(_username));
    expect(read.toString(), isNot(contains(_password)));
  });

  test('a random password by default', () {
    var encMap = auth.toEncMap();
    var other = auth.toEncMap();
    expect((encMap['password'] as String).length, anyOf(16, 24, 32));
    expect(other['password'], isNot(encMap['password']));
    expect(other['enc'], isNot(encMap['enc']));
    expect(FestenaoUsernamePasswordAuth.fromEncMap(other).password, _password);
  });

  test('refused, never quoting a value', () {
    expect(() => auth.toEncMap(encPassword: 'short'), throwsArgumentError);
    expect(
      () => const FestenaoUsernamePasswordAuth(
        username: '',
        password: _password,
      ).toEncMap(),
      throwsArgumentError,
    );
    expect(
      () => const FestenaoUsernamePasswordAuth(
        username: _username,
        password: '',
      ).toEncMap(),
      throwsArgumentError,
    );

    var encMap = auth.toEncMap(encPassword: _encPassword);
    void expectRefused(Map map) {
      try {
        FestenaoUsernamePasswordAuth.fromEncMap(map);
        fail('read');
      } on FormatException catch (e) {
        expect(e.message, isNot(contains(_username)));
        expect(e.message, isNot(contains(_password)));
        expect(e.message, isNot(contains(_encPassword)));
      }
    }

    // Another kind of map, a wrong password, a damaged text, no text.
    expectRefused({...encMap, 'type': 'service_account_enc'});
    expectRefused({...encMap, 'password': 'fedcba9876543210'});
    var enc = encMap['enc'] as String;
    expectRefused({
      ...encMap,
      'enc': '${enc.substring(0, enc.length - 6)}AAAA==',
    });
    expectRefused({...encMap}..remove('enc'));
    expect(festenaoUsernamePasswordAuthMapIsEnc(null), isFalse);
    expect(festenaoUsernamePasswordAuthMapIsEnc({}), isFalse);
  });
}
