# Third-party license register

Initial direct dependencies are from Flutter's empty application template. See pubspec.lock for exact resolved versions and transitive dependencies.

| Component | Use | License reference |
| --- | --- | --- |
| Flutter SDK and flutter_test | Application framework and widget testing | [Flutter BSD license](https://github.com/flutter/flutter/blob/493b58a7f990b9f69491a0116208c713946ece77/LICENSE) |
| material_ui 1.14.0 | Material 3 widgets | [Package license](https://pub.dev/packages/material_ui/versions/1.14.0/license) |
| flutter_lints 6.0.0 | Static analysis | [Package license](https://pub.dev/packages/flutter_lints/versions/6.0.0/license) |

Before redistribution, review bundled engine, fonts, native runtime, tooling and transitive notices and retain required attribution. No Meshtastic code is bundled. This is an initial inventory only.

## Phase 1 dependencies

- [flutter_riverpod 3.5.0](https://pub.dev/packages/flutter_riverpod/versions/3.5.0/license) for dependency injection and state.
- [shared_preferences 2.5.6](https://pub.dev/packages/shared_preferences/versions/2.5.6/license) for device preferences, including platform implementations in pubspec.lock.
- Flutter localization libraries follow the Flutter SDK license.

## Phase 2 dependencies

- [drift 2.36.0](https://pub.dev/packages/drift/versions/2.36.0/license) and transitive [sqlite3 3.9.3](https://pub.dev/packages/sqlite3/versions/3.9.3/license) for native storage.
- [path_provider 2.1.7](https://pub.dev/packages/path_provider/versions/2.1.7/license) and [path 1.9.1](https://pub.dev/packages/path/versions/1.9.1/license) for file locations.
- [uuid 4.7.0](https://pub.dev/packages/uuid/versions/4.7.0/license) for UUID generation and validation.

Review the packaged native SQLite library and platform dependencies before distribution.

## Phase 9 dependencies

- [Geolocator 14.2.0](https://pub.dev/packages/geolocator/versions/14.2.0) for one-time positions and permissions under the [MIT license](https://pub.dev/packages/geolocator/license). The lockfile resolves geolocator_android 5.3.1 and geolocator_windows 0.3.1. See [Android location permission guidance](https://developer.android.com/develop/sensors-and-location/location/permissions). Flutter's configured compile SDK is 36. The Windows native build uses NuGet and C++/WinRT.
- No third-party map data or public tile downloads. [Local layer licensing](OFFLINE_MAPS.md#licensing) covers attribution and offline provider restrictions.

## Phase 10 Meshtastic interoperability

The [firmware repository](https://github.com/meshtastic/firmware), [protobuf definitions](https://github.com/meshtastic/protobufs), [Python client](https://github.com/meshtastic/python) and [Android client](https://github.com/meshtastic/Meshtastic-Android) identify GPL-3.0 licensing. Record the exact upstream file and release terms again before distribution. See the [reviewed firmware license text](https://github.com/meshtastic/firmware/blob/v2.7.26.54e0d8d/LICENSE), particularly sections 0–2 and 4–6.

The present integration communicates with separately installed external firmware over its documented interface. No Meshtastic source, generated protobuf files, libraries, firmware images or binaries are included. Original Dart, Kotlin and C++ implementations and synthetic test vectors are kept in the application and tests. The release plan assumes independent interoperability with an external device. This is not a determination that any future combined distribution is exempt from copyleft.

If distributing covered source or binaries, preserve applicable copyright and license notices, include the license, mark modifications and satisfy the applicable GPL corresponding-source obligations. Review installation information requirements for user products. If a combined work falls under the GPL, compatible licensing of the covered whole may be required. Review generated code, linked libraries, copied definitions, bundled firmware, preloaded devices and accompanying materials separately before adopting or distributing them. Obtain an appropriate alternative license or change the design if proprietary terms conflict. Do not imply upstream endorsement. Seek qualified licensing review before release.

## Phase 11 resolved inventory

[Reproducible package inventory](SOFTWARE_BILL_OF_MATERIALS.md) covers all 107 lock entries including five SDK entries. Initial local text matches for hosted archives give 75 BSD three-clause, 20 MIT, four Apache 2.0 and three MPL 2.0. This is a source inventory. Verify the shipped subset and any embedded licenses independently.

- basic_utils 5.8.2 and Pointy Castle 4.0.0 supply certificate tooling. cryptography 2.9.0 supplies Ed25519 and SHA-256. flutter_secure_storage 11.2.0 supplies OS storage integration. Follow exact version license links in the table.
- Preserve applicable copyright, license, disclaimer and non-endorsement terms for MIT and BSD files. For [Apache 2.0](https://www.apache.org/licenses/LICENSE-2.0) retain applicable notices, mark modifications and review NOTICE and patent provisions.
- dbus, geoclue and gsettings carry [MPL 2.0](https://www.mozilla.org/en-US/MPL/2.0/). Check whether any covered files enter a release. If distributed, review file-level source availability and notification duties. Resolution alone does not establish shipment.
- SDK and build scope includes Flutter 3.50.3, Dart 3.14.3, Gradle 9.5.0, Android Gradle plugin 9.3.1, Kotlin plugin 2.4.20, Flutter plugin loader 1.0.0, Windows CMake, MSVC and NuGet. Confirm Android Maven and native dependency graphs when SDK access is available.
- Observed Windows debug output includes flutter_windows.dll, dartjni.dll, sqlite3.dll, geolocator_windows_plugin.dll, flutter_secure_storage_windows_plugin.dll and Flutter assets. Review engine and Dart notices, SQLite build provenance, font licenses, generated icons, Microsoft runtime redistribution and native package hashes against final artifacts. Archive full license texts and notices with the release. No release clearance is implied.

## Phase 12 to 14 additions

| Component | Version | Licence | Use |
|---|---|---|---|
| Noto Sans Myanmar (`assets/fonts/NotoSansMyanmar.ttf`) | Noto Project, 2022 release | SIL Open Font License 1.1 (`assets/fonts/OFL.txt`) | Bundled Myanmar Unicode glyphs. The OFL text ships inside each Windows zip as `NotoSansMyanmar-OFL.txt` |
| integration_test | Flutter SDK 3.50.3 | BSD-3-Clause (Flutter SDK) | Test-only, not bundled in release builds |

Flutter writes engine and package notices into `data/flutter_assets/NOTICES.Z` in each Windows build and into the APK assets. Keep those files with any redistributed build. [Software bill of materials](SOFTWARE_BILL_OF_MATERIALS.md) was regenerated with `tool/inventory.ps1` after these additions (112 entries).

Ownership boundaries are unchanged: original LifeLine code is a candidate for commissioned telecom ownership under [the ownership proposal](IP_OWNERSHIP.md). Flutter, Dart, pub packages, Noto fonts, SQLite, LoRa and Meshtastic remain with their owners under their own terms. Future proprietary radio firmware is a separate deliverable outside this repository.

