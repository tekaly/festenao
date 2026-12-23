import 'import.dart';
import 'model/quizz_fs_models.dart';

/// Formats a time as `hh:mm:ss`.
String quizzFormatTime(DateTime dateTime) =>
    '${dateTime.hour.toString().padLeft(2, '0')}:${dateTime.minute.toString().padLeft(2, '0')}:${dateTime.second.toString().padLeft(2, '0')}';

/// Formats a duration as `hh:mm:ss.mmm` (or the default `toString` above a
/// day).
String quizzFormatDuration(Duration duration) {
  if (duration < const Duration(days: 1)) {
    return '${duration.inHours.toString().padLeft(2, '0')}:${duration.inMinutes.remainder(60).toString().padLeft(2, '0')}:${duration.inSeconds.remainder(60).toString().padLeft(2, '0')}.${duration.inMilliseconds.remainder(1000).toString().padLeft(3, '0')}';
  }
  return duration.toString();
}

/// Formats a duration in milliseconds, see [quizzFormatDuration].
String quizzFormatMs(int ms) => quizzFormatDuration(Duration(milliseconds: ms));

/// Formats a date time as `yyyy-mm-dd hh:mm:ss` (local time).
String quizzFormatDateTime(DateTime dateTime) {
  var local = dateTime.toLocal();
  return '${local.year.toString().padLeft(4, '0')}-${local.month.toString().padLeft(2, '0')}-${local.day.toString().padLeft(2, '0')} ${quizzFormatTime(local)}';
}

/// Formats a remaining time as `mm:ss`, rounded up to the next second.
///
/// 59500 ms is `01:00`, at most `99:59`.
String quizzFormatRemainingMsTime(int ms) {
  ms = ms.boundedMin(0);
  // Rounded up as a whole, then split (59.5s is a minute).
  var totalSeconds = (ms + 999) ~/ 1000;
  var mn = totalSeconds ~/ 60;
  var seconds = totalSeconds % 60;
  if (mn > 99) {
    mn = 99;
    seconds = 59;
  }
  return '${mn.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
}

/// The trimmed value, null if empty.
String? quizzNonEmptyTrimmed(String? value) {
  return stringNonEmpty(value?.trim());
}

/// The languages of a [CvLocalizedText], in the order a missing one falls
/// back to.
const quizzLanguageCodes = ['en', 'fr', 'es', 'de'];

/// Localized text helpers.
extension CvLocalizedTextExt on CvLocalizedText {
  /// The field of a language ([quizzLanguageCodes]), null for another one.
  CvField<String>? fieldForLanguageCode(String? languageCode) =>
      switch (languageCode) {
        'en' => en,
        'fr' => fr,
        'es' => es,
        'de' => de,
        _ => null,
      };

  /// The languages it has a text in, in the order of [quizzLanguageCodes].
  List<String> get languageCodes => [
    for (var languageCode in quizzLanguageCodes)
      if (quizzNonEmptyTrimmed(fieldForLanguageCode(languageCode)?.v) != null)
        languageCode,
  ];

  /// The french text, null if empty.
  String? get frText => quizzNonEmptyTrimmed(fr.v);

  /// The english text, null if empty.
  String? get enText => quizzNonEmptyTrimmed(en.v);

  /// The text of the first language it has: the english one, or the french
  /// one...
  String? get defaultText {
    for (var languageCode in quizzLanguageCodes) {
      var text = quizzNonEmptyTrimmed(fieldForLanguageCode(languageCode)?.v);
      if (text != null) {
        return text;
      }
    }
    return null;
  }

  /// The text for a language code ([quizzLanguageCodes]), falling back to
  /// [defaultText].
  String? textForLanguageCode(String? languageCode) =>
      quizzNonEmptyTrimmed(fieldForLanguageCode(languageCode)?.v) ??
      defaultText;

  /// True if at least one language is set.
  bool isValid() => defaultText != null;
}
