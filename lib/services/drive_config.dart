/// Konfigurasi login Google untuk backup Google Drive.
///
/// Isi dengan **Web client ID** dari Google Cloud Console
/// (APIs & Services → Credentials), bentuknya:
///   1234567890-abcdefg.apps.googleusercontent.com
///
/// Selain itu, di project yang sama harus ada **Android client ID** dengan
/// package `com.haitatsunavi.app` + SHA-1 kunci penandatangan APK, dan
/// **Google Drive API** harus diaktifkan. Langkah lengkap: README → Backup
/// Google Drive.
///
/// Bisa juga diisi saat build tanpa mengubah file ini:
///   flutter build apk --dart-define=GOOGLE_WEB_CLIENT_ID=xxxx.apps.googleusercontent.com
const String googleWebClientId = String.fromEnvironment(
  'GOOGLE_WEB_CLIENT_ID',
  defaultValue:
      '794845801281-sfessb12e3hppc3apup090rg987hln2m.apps.googleusercontent.com',
);
