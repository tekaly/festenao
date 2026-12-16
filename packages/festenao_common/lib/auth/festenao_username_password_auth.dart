/// A login (a user name and its password: an sftp or ftp account, a basic
/// auth), obfuscated to be committed in an app like a service account
/// (`festenaoServiceAccountEncMap`).
library;

export '../src/auth/festenao_username_password_auth.dart'
    show
        FestenaoUsernamePasswordAuth,
        festenaoUsernamePasswordAuthEncType,
        festenaoUsernamePasswordAuthMapIsEnc;
