/// The "Desktop app" OAuth client of a firebase project (the Google sign in
/// of its users from a desktop, `festenaoInitFirebaseRestApp`
/// `googleUserAuthOptions`), obfuscated to be committed in an app like a
/// service account (`festenaoServiceAccountEncMap`).
library;

export '../src/firebase/festenao_google_desktop_auth.dart'
    show
        FestenaoGoogleDesktopAuth,
        festenaoGoogleDesktopAuthEncType,
        festenaoGoogleDesktopAuthMapIsEnc;
