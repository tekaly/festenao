import 'package:tekartik_app_text/diacritic.dart';

/// The leading articles left out of a typed answer, in the languages of a
/// quiz (`l` is what is left of `l'`).
const _articles = {
  ...{'the', 'a', 'an'},
  ...{'le', 'la', 'les', 'l', 'un', 'une', 'des'},
  ...{'el', 'los', 'las', 'una', 'unos', 'unas'},
  ...{'der', 'die', 'das', 'ein', 'eine'},
};

final _notWord = RegExp(r'[^\p{L}\p{N}]+', unicode: true);

/// The separator of the thousands of a number: `1 969`, once the punctuation
/// is a space.
final _thousands = RegExp(r'(?<=\d) (?=\d{3}(?!\d))');

/// The spaces that are not between two numbers.
final _spaces = RegExp(r'(?<!\d) | (?!\d)');

final _digit = RegExp(r'\d');

/// The sign of a negative number, a hyphen or the minus sign.
final _minus = RegExp(r'^\s*[-\u2212]\s*(?=\d)');

/// The fewest letters of an answer that can be typed with a mistake.
const _typoMinLength = 5;

/// The form two typed answers are compared in: lower case, without accents,
/// punctuation (but the sign of a number), spaces (but between two numbers),
/// nor a leading article. Empty for a text without a letter or a digit.
String quizzNormalizeTypedAnswer(String text) {
  var words = text
      .toLowerCase()
      .replaceAll('ß', 'ss')
      .removeDiacritics()
      .replaceAll(_notWord, ' ')
      .trim()
      .replaceAll(_thousands, '')
      .split(' ');
  if (words.length > 1 &&
      _articles.contains(words.first) &&
      // `A 6` is not `6`.
      !(words.first == 'a' && words[1].startsWith(_digit))) {
    words.removeAt(0);
  }
  var sign = text.startsWith(_minus) ? '-' : '';
  return '$sign${words.join(' ').replaceAll(_spaces, '')}';
}

/// Whether [given] is the answer [accepted], once both are normalized
/// ([quizzNormalizeTypedAnswer]): the same, or one letter missing, added or
/// changed in a word long enough (never in a number).
bool quizzIsTypedAnswer(String given, String accepted) {
  var a = quizzNormalizeTypedAnswer(given);
  var b = quizzNormalizeTypedAnswer(accepted);
  if (a.isEmpty || b.isEmpty) {
    return false;
  }
  return a == b ||
      (b.length >= _typoMinLength && !b.contains(_digit) && _isOneEdit(a, b));
}

/// Whether one letter missing, added or changed makes [b] from [a], which are
/// different.
bool _isOneEdit(String a, String b) {
  var (short, long) = a.length <= b.length ? (a, b) : (b, a);
  if (long.length - short.length > 1) {
    return false;
  }
  var start = 0;
  while (start < short.length && short[start] == long[start]) {
    start++;
  }
  return short.substring(
        short.length == long.length && start < short.length ? start + 1 : start,
      ) ==
      long.substring(start + 1);
}
