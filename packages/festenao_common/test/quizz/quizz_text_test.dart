import 'package:festenao_common/festenao_quizz.dart';
import 'package:test/test.dart';

void main() {
  test('quizzFormatRemainingMsTime', () {
    var values = {
      for (var ms in [-5, 0, 1, 999, 1000, 1001, 59000, 59500, 60000, 61000])
        ms: quizzFormatRemainingMsTime(ms),
    };
    expect(values, {
      -5: '00:00',
      0: '00:00',
      1: '00:01',
      999: '00:01',
      1000: '00:01',
      1001: '00:02',
      59000: '00:59',
      59500: '01:00',
      60000: '01:00',
      61000: '01:01',
    });
    // Bounded to 99 minutes.
    expect(quizzFormatRemainingMsTime(200 * 60000), '99:59');
  }, timeout: const Timeout(Duration(seconds: 10)));

  test('quizzNormalizeTypedAnswer', () {
    for (var (text, normalized) in [
      ('Paris', 'paris'),
      ('  The  Beatles! ', 'beatles'),
      ("L'État", 'etat'),
      ('La Rochelle', 'rochelle'),
      ('Die Zauberflöte', 'zauberflote'),
      ('Œuvre', 'oeuvre'),
      ('Straße', 'strasse'),
      ('El Niño', 'nino'),
      ('AC/DC', 'acdc'),
      ('1,969', '1969'),
      ('10 000 000', '10000000'),
      ('3,14', '3 14'),
      ('3.14', '3 14'),
      ('-5', '-5'),
      (' \u2212 40 °C', '-40c'),
      ('A-5', 'a5'),
      ('Москва', 'москва'),
      ('A', 'a'),
      ('?!', ''),
    ]) {
      expect(quizzNormalizeTypedAnswer(text), normalized, reason: text);
    }
  });

  test('quizzIsTypedAnswer', () {
    for (var (given, accepted) in [
      ('beatles', 'The Beatles'),
      // One letter changed, missing, added, at both ends too.
      ('Beetles', 'Beatles'),
      ('Beatle', 'Beatles'),
      ('eatles', 'Beatles'),
      ('Beattles', 'Beatles'),
      ('beatlesx', 'Beatles'),
      ('beatlex', 'Beatles'),
      ('Muenchen', 'München'),
      ('1 969', '1969'),
      ('rome', 'Rome'),
      ('ACDC', 'AC/DC'),
      ('take onme', 'Take On Me'),
      ('4 saisons', 'Les 4 Saisons'),
      ('A 6', 'A6'),
    ]) {
      expect(quizzIsTypedAnswer(given, accepted), isTrue, reason: given);
    }
    for (var (given, accepted) in [
      ('Betle', 'Beatles'),
      ('Baetles', 'Beatles'),
      // Too short for a mistake.
      ('Roma', 'Rome'),
      // Never in a number.
      ('19690', '19691'),
      ('314', '3,14'),
      ('6', 'A6'),
      ('', 'Rome'),
      ('...', '!!!!!'),
    ]) {
      expect(quizzIsTypedAnswer(given, accepted), isFalse, reason: given);
    }
  });
}
