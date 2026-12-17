# Installation and running

LifeLine 0.1.0 is an experimental prototype. It is not an emergency service. Use synthetic data only.

## Release artifacts

`tool/package_release.ps1` writes everything to `release/`:

| File | Contents |
|---|---|
| `LifeLine-0.1.0-windows-x64-citizen.zip` | Complete Windows x64 application. Operator desk and hosting locked |
| `LifeLine-0.1.0-windows-x64-operator-desk.zip` | Same application built with a public operator verifier. Produced only when `-OperatorVerifier` is passed |
| `LifeLine-0.1.0-android-citizen.apk` | Android package for arm64, armv7 and x86_64. Built when the Android toolchain is present |
| `SHA256SUMS.txt` | SHA-256 of each archive and APK |
| `docs/` | Manuals, architecture, test report, licences and IP documents |

Compare each file against `SHA256SUMS.txt` before installing:

```powershell
Get-FileHash .\LifeLine-0.1.0-windows-x64-citizen.zip -Algorithm SHA256
```

## Windows 10 or 11 (x64)

1. Extract the zip to a folder you control, for example `C:\LifeLine`. Keep every file together: `disasterlink.exe` needs the DLLs and the `data` folder beside it.
2. Run `disasterlink.exe`. The build is unsigned, so SmartScreen may show "Windows protected your PC". Choose More info, check the file hash, then Run anyway.
3. If a host or client cannot connect, follow the firewall steps in [LAN testing](LAN_TESTING.md#platform-setup). The app never changes firewall rules itself.
4. Local data lives in `%APPDATA%\com.example\disasterlink\disasterlink.sqlite` (the exact folder follows the platform application support directory). Delete that folder to remove all local records.

No installer, auto-update or uninstaller is provided. Remove the folder to uninstall.

## Android 7.0 (API 24) or later

1. Copy the APK to the phone and open it. Allow installation from that source when Android asks.
2. Release APKs from this project are signed with the Flutter debug key unless a release keystore is configured in `android/app/build.gradle.kts`. Do not distribute debug-signed builds beyond the exercise team.
3. Location and Bluetooth permissions are requested only when you use those features.

### Building the APK

The 2026-12-17 APK was built with command-line tools 24.0, platform 36, build-tools 37.0.0, NDK 28.2.13676358 and Temurin JDK 21.0.13 installed under `$HOME\dl-sdk`. Java 26 is newer than Flutter's tested Gradle combinations, so point Flutter at a JDK 21. To set up another machine:

1. Install [Android Studio](https://developer.android.com/studio) and, in SDK Manager, the Android SDK platform, Build-Tools, Platform-Tools and Command-line Tools.
2. Point Flutter at the SDK and review the licences:

```powershell
flutter config --android-sdk "$env:LOCALAPPDATA\Android\Sdk"
```

```powershell
flutter doctor --android-licenses
```

3. From the repository root run the packaging script again. It builds the APK when `flutter doctor` reports a working Android toolchain.

## Building from source

Requirements: Flutter 3.50.3 stable with Dart 3.14.3, Visual Studio 2022 with Desktop development with C++, and (for Android) the Android SDK.

```powershell
$env:Path = "$HOME\dl-sdk\flutter\bin;$env:Path"
```

```powershell
flutter pub get
```

```powershell
flutter test
```

```powershell
flutter test integration_test -d windows
```

```powershell
.\tool\package_release.ps1
```

## Operator desk builds

Operator mode and Windows hosting are locked unless the build embeds a public SHA-256 verifier. To prepare a desk for an exercise:

1. On a private console run `tool\new_operator_code.ps1`. It prints a public verifier and a private code. Store the private code in an approved vault. Never paste it into chat, source, build logs or screenshots.
2. Build with only the public verifier:

```powershell
.\tool\package_release.ps1 -OperatorVerifier <64-hex-verifier>
```

3. Give the private code to the operator through a private channel. In Settings choose Emergency operator and enter it. Access lasts 15 minutes.

See [provisioning](SECURITY_THREAT_MODEL.md#provision-an-isolated-exercise) for rotation and handover rules.
