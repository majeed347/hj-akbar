# HAJI ALI AKBAR Ledger

## Run on Android

Install Flutter and the Android SDK, then from this directory run:

```sh
flutter pub get
flutter run
```

The app uses the live HTTPS API at `https://majeed.pythonanywhere.com/api` by
default. To build a debug APK for testing:

```sh
flutter build apk --debug
```

The APK is written to `build/app/outputs/flutter-apk/app-debug.apk`; copy any
APK you need to keep before rebuilding because this command replaces that file.

Override the API URL for any run or build with
`--dart-define=API_BASE_URL=https://your-api.example/api`.

Notifications are stored in the encrypted local database and are generated
when sync detects changes from the server snapshot. Opening a notification
navigates to its tab and marks it as read. These are sync-based, not real-time
push notifications. Google Drive backup is not active until Android and iOS
OAuth client IDs are configured.

## Run on iOS

The iOS Xcode project is scaffolded, but building and signing it requires
macOS with Xcode. Before App Store distribution, replace the example bundle ID
`com.example.hajiAliAkbarLedger` with an identifier registered to your Apple
Developer account.
