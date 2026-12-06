import 'dart:math';

const _respondentIdChars =
    'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';

/// The length of a respondent id ([formPlayerNewRespondentId]): about 119
/// random bits.
const formPlayerRespondentIdLength = 20;

/// A new respondent id: [formPlayerRespondentIdLength] random letters and
/// digits, drawn from [random] (a secure one by default). A device keeps it
/// (the local storage of a browser): its entries are its own, sending
/// again is idempotent, withdrawing an entry needs it.
String formPlayerNewRespondentId([Random? random]) {
  random ??= Random.secure();
  return String.fromCharCodes([
    for (var i = 0; i < formPlayerRespondentIdLength; i++)
      _respondentIdChars.codeUnitAt(random.nextInt(_respondentIdChars.length)),
  ]);
}

/// Whether [id] looks like a respondent id this page made: kept ids are
/// read back from the device, which anyone may edit.
bool formPlayerIsRespondentId(String? id) =>
    id != null &&
    id.length == formPlayerRespondentIdLength &&
    id.codeUnits.every((unit) => _respondentIdChars.codeUnits.contains(unit));
