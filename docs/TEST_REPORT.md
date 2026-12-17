# Initialization verification — 2026-12-17

Windows 11 26H2 build 26300.10253 x64. Inspected with Get-Command, vswhere, git --version and flutter doctor -v. Git 2.51.1.windows.1. Verified the Flutter archive SHA-256 against the official stable manifest before extraction.

| Command | Observed outcome |
| --- | --- |
| git init -b main | Created a project repository separate from the home repository |
| flutter doctor -v | Flutter 3.50.3, Dart 3.14.3, Visual Studio Community 2022 17.14.17 and Windows SDK 10.0.26100.0. SDK bin absent from default PATH. Android SDK missing |
| flutter create --empty --platforms=android,windows --project-name disasterlink . | Generated both runners and resolved packages. Java compatibility warning documented in KNOWN_LIMITATIONS.md |
| dart format lib test | Formatted two files |
| flutter analyze --no-pub | No issues |
| flutter test --no-pub | One widget test passed, checking title and prototype warning |
| flutter build windows --debug --no-pub | Built build/windows/x64/runner/Debug/disasterlink.exe |

No Android build or device test due to missing SDK. No interactive Windows launch, release build, domain unit tests or end-to-end tests performed. No communication behavior exists to test yet.

## Phase 1 — 2026-12-17

- flutter doctor with the session PATH passed Windows checks. Android SDK missing, so no APK build or Android device run.
- flutter pub add flutter_riverpod shared_preferences resolved dependencies. dart format lib test completed. dart fix --apply lib removed an unused import and added braces.
- flutter analyze --no-pub reported no issues on the final pass.
- flutter test --no-pub -r expanded passed 5/5 after correcting obscured Material ink feedback, platform theme caching and test scroll timing.
- One unit test checks pending counts. Four widget tests cover Android-style navigation and simulation warnings, Windows sidebar and column order with reset confirmation, preference read recovery and compact hardware mode with larger text.
- flutter build windows --debug --no-pub succeeded, producing build/windows/x64/runner/Debug/disasterlink.exe.

Widget tests use an injected memory store. Native preference restoration, interactive Windows launch, physical Android usability and assistive technology remain unverified. The initial launch-only test was replaced by dashboard coverage retaining the prototype warning check.

## Phase 2 — 2026-12-17

- flutter pub add drift path_provider path uuid resolved Drift 2.36.0 and sqlite3 3.9.3. flutter doctor passed Windows checks and reported a missing Android SDK. No Android build was possible.
- dart fix --apply lib addressed analyzer brace lint findings. dart format lib test formatted the application and tests. flutter analyze --no-pub reported no issues.
- flutter test --no-pub -r expanded passed 15/15. Ten file-backed tests cover UUID deduplication, UTC precision, conversation history, priority and retries, expiry, receipt origin and monotonicity, dashboard updates, incident isolation, legacy settings import, schema upgrade, atomic rollback, supporting entity persistence, interrupted attempts and rejection of a newer schema without file changes.
- Five widget tests cover phone navigation and SOS restrictions, Windows role ordering and settings reset, preference load recovery, compact layouts and a live in-memory SQLite dashboard with message and incident updates.
- flutter build windows --debug --no-pub succeeded. The debug runner contains disasterlink.exe and sqlite3.dll. The Flutter native assets manifest references the Windows x64 SQLite library.

The migration uses a synthetic version 1 database. File reopen tests explicitly close and reopen connections. No forced process termination, native UI relaunch or physical device tests were performed.

## Phase 3 — 2026-12-17

- flutter doctor passed Windows checks and confirmed the Android SDK is missing. No APK or Android device test was possible. flutter pub get --offline succeeded with existing dependencies.
- dart format lib test completed. flutter analyze --no-pub found no issues.
- flutter test --no-pub -r expanded passed 26/26 on the final run. Ten engine tests, ten database tests and six widget tests passed. The initial automatic retry test stalled under Flutter widget fake time. The revised test advances only the retry delay and leaves database work asynchronous.
- Deterministic test adapters verified handoff, duplicate suppression, expiry, transient and permanent failure, bounded backoff, timer-driven reconnection, interrupted restart, fair scheduling, mode isolation, unsupported transports, envelope limits, relay semantics and delayed acknowledgements. The composer widget test verified queued storage with zero attempts.
- flutter build windows --debug --no-pub succeeded and produced build/windows/x64/runner/Debug/disasterlink.exe. No interactive app launch, live networking, real radio or real responder verification was performed.

## Phase 4 — 2026-12-17

- flutter doctor confirmed Windows build tools and a missing Android SDK. The installed Flutter target is API 36. INTERNET is declared in the main Android manifest. Android compilation and physical devices remain unverified.
- dart format lib test formatted 29 files. flutter analyze --no-pub found no issues. flutter build windows --debug --no-pub built build/windows/x64/runner/Debug/disasterlink.exe.
- flutter test --no-pub -r expanded passed 31/31 on the final run. This includes 10 engine tests, 10 database tests, 7 widget tests and 4 LAN tests. Three earlier widget failures were fixed by delaying legacy preferences initialization until first read.
- test/lan_test.dart uses a real TCP listener on Windows loopback, three independent clients with separate SQLite stores, simultaneous two-way messages, genuine storage receipts, observer isolation, manual disconnect, offline queueing on both sides, reconnect and forced socket loss. It also checks invalid addresses, wrong invite, duplicate IDs, malformed traffic, isolated prototype messages and no acknowledgement after a forced SQLite failure.
- The host and clients share a test process. No interactive Windows launch, physical Android test, Wi-Fi outage, firewall change or internet-disabled repeat was performed. The [manual checklist](LAN_TESTING.md) tracks those gaps.

## Phase 5 — 2026-12-17

- flutter doctor passed Windows checks. The Android SDK is still unavailable, so no Android build or device test was possible.
- dart format lib test processed 33 files. flutter analyze --no-pub reported no issues. flutter test --no-pub -r expanded passed 42/42 on the final run. flutter build windows --debug --no-pub produced build/windows/x64/runner/Debug/disasterlink.exe.
- Ten simulation tests cover outbound and return hops, partition recovery, disabled links and endpoints, duplicate packets, packet loss, virtual expiration, seeded repeatability, restart and reset isolation, battery depletion, delay and acknowledgement loss. The restart test rebuilds the adapter and engine over the same SQLite repository. File reopening is tested separately in the database suite.
- Eight widget tests include a complete paused simulator drill with relay restoration and reset. The first drill exposed delayed startup and a shutdown timer. A direct pending-record query, activation loading state and serialized cleanup corrected these issues. The other 24 tests cover engine behavior, database durability and real LAN loopback.
- No interactive Windows launch, Android device verification, physical radio testing or RF measurements were performed.

## Phase 6 messaging — 2026-12-17

- Flutter 3.50.3 and Dart 3.14.3 on Windows. Ran `flutter doctor`, `dart format lib test` and `dart format --output=none --set-exit-if-changed lib test`. The final format check reported 36 files and zero changes. `flutter analyze --no-pub` found no issues.
- `flutter test --no-pub -r expanded` passed all 47 tests. A legacy composer test initially entered text in the new search field. Scoping it to the dialog fixed the test while retaining its queue assertions.
- Three localhost TCP participants with separate SQLite stores verified per-recipient group delivery, one offline queue, subsequent ACK after rejoin, coordinate metadata, reply grouping and omission of coordinates on reply. File-backed tests checked announcement metadata, read state after reopening, duplicate prevention and batch rollback. Simulation checked UTF-8 byte limits, packet loss, manual retry through ACK and refusal of submissions in a stale mode.
- Android 360×760 and Windows 1350×900 widget layouts exercised direct chat creation, disabling Send without attachment consent and searching history. No physical Android or cross-device LAN tests ran. Flutter Doctor found no Android SDK. See [manual checks](LAN_TESTING.md).
- `flutter build windows --debug --no-pub` succeeded and produced `build/windows/x64/runner/Debug/disasterlink.exe`.

## Phase 7 emergency exercises — 2026-12-17

- `dart format lib test` and `dart format --output=none --set-exit-if-changed lib test` completed with 39 files and no pending format changes. Fixed three brace diagnostics and reran `flutter analyze --no-pub` successfully.
- `flutter test --no-pub -r expanded` passed 52/52. The phone widget test canceled a reviewed exercise, verified empty storage, then submitted without GPS and inspected Incidents. Domain tests required explicit consent for either directions or coordinates.
- Independent localhost TCP clients verified a disconnected sender, emergency-priority queue, reconnection to the same room, one inbound SOS and recipient acknowledgement. A simulated partition preserved Submitted until the virtual route recovered. No external service was involved.
- A file-backed database test reopened the queued SOS, rejected duplicate insertion, verified a relay could not advance coordination, rejected invalid transitions and reopened the complete seven-stage history. This covers persistence across storage restart. Forced termination and full native relaunch remain unverified.
- Android SDK unavailable on this workstation. Android widget coverage does not verify native Android networking or a physical cross-platform exchange. See [manual procedure](LAN_TESTING.md).
- `flutter build windows --debug --no-pub` succeeded and produced `build/windows/x64/runner/Debug/disasterlink.exe`.

## Phase 8 operations center — 2026-12-17

- Ran `dart format lib test` and `dart format --output=none --set-exit-if-changed lib test`. Final check reported 42 files with zero changes. After correcting an envelope syntax error and a map lint, `flutter analyze --no-pub` reported no issues.
- `flutter test --no-pub -r expanded` passed 56/56. Independent localhost TCP clients exercised incoming SOS projection, automatic receipt, refusal of a citizen-role operator action, offline operator reply, reconnection, storage on the original client, return receipt and duplicate prevention.
- File-backed reopening verified audit, note, district and acknowledgement persistence. Tests checked metrics, combined filters, citizen exclusions and role checks. A Windows widget test selected a row, added a note, advanced status, opened the offline plot and inspected audit and communication views without exposing a private chat fixture. A deterministic simulator test verified the return route and blocked premature acknowledgement.
- `flutter build windows --debug --no-pub` produced `build/windows/x64/runner/Debug/disasterlink.exe`. `flutter doctor` reported Windows tooling available and no Android SDK. Physical Android to Windows acceptance remains unverified. Follow the [manual exercise](LAN_TESTING.md#operations-center-acceptance).

## Phase 9 location and offline maps — 2026-12-17

- `flutter pub add geolocator` resolved 14.2.0. `dart format lib test` and `dart format --output=none --set-exit-if-changed lib test` completed with 48 files and no outstanding formatting changes. `flutter analyze --no-pub` reported no issues.
- `flutter test --no-pub -r expanded` passed all 62 tests. Test setup now provides an explicit missing layer on phones, a synthetic vector layer on Windows and waits for phone text-entry scrolling before tapping Review. No real location was requested.
- Synthetic checks covered denied and blocked permission, disabled services, no cache, stale and mock labels, accuracy, timestamp normalization, GeoJSON validation, location consent and preview, citizen map selection, operator map rendering, TCP return-path exercise with structured synthetic coordinates, restricted deletion, file reopening and suppression of pending simulator packets.
- `flutter build windows --debug --no-pub` produced `build/windows/x64/runner/Debug/disasterlink.exe`. `flutter doctor` confirmed the missing Android SDK. Native location service behavior, physical Android permissions, physical device exchange and platform-specific layer provisioning still need [manual checks](OFFLINE_MAPS.md#remaining-device-checks).

## Phase 10 Meshtastic boundary — 2026-12-17

- `dart format lib test` and `dart format --output=none --set-exit-if-changed lib test` finished with 55 files and no outstanding changes. `flutter analyze --no-pub` reported no issues after fixing constructor syntax and lint findings.
- `flutter test --no-pub -r expanded` passed 73/73. New coverage includes hand-constructed ToRadio and FromRadio bytes, framing and split reads, invalid input, UTF-8 and payload budgets, unsupported content and modes, manual activation, mock BLE and serial handshakes, stale configuration IDs, denial, disconnect, timeout and routing ACK/NAK interpretation. A Windows widget case verifies that the unconnected and unverified labels appear before discovery.
- `flutter build windows --debug --no-pub` produced `build/windows/x64/runner/Debug/disasterlink.exe` including the native serial bridge. `flutter doctor` still reports a missing Android SDK. No Android build or physical port, BLE, RF or interoperability test was possible. Mock results apply only to the software boundary. See [remaining physical checks](MESHTASTIC.md#physical-validation-checklist).

## Phase 11 — 2026-12-17

Windows x64, Flutter 3.50.3. After correcting compile and lint issues, the final run completed as follows.

| Command | Result |
|---|---|
| dart format lib test | Completed |
| dart format --output=none --set-exit-if-changed lib test | 58 files, zero changes |
| flutter analyze --no-pub | No issues |
| flutter test --no-pub -r expanded | 78 passed |
| flutter build windows --debug --no-pub | Built build/windows/x64/runner/Debug/disasterlink.exe. NuGet fallback message during build |
| flutter doctor | Windows available, Android SDK missing |
| tool/inventory.ps1 | 107 resolved package entries |

Security exercises cover altered challenge, room and identity, malformed invite length, absent and incorrect operator verifier, throttling, revocation, restored role denial, queue overflow rollback, TLS certificate mismatch, plaintext rejection, incorrect secret, device rebind denial, unauthorized SOS destination and operator reply, real loopback acknowledgements and reconnect. Happy-path application tests inject synthetic grants. Socket clients use memory keys. No live credentials or physical radio.

Pending tests include Android builds, independent devices without WAN, real secure storage across relaunch and loss, timed lock under suspend, native key failures, resource saturation, database recovery, signed artifacts and external security review. Follow [provisioning](SECURITY_THREAT_MODEL.md) and [device checklist](LAN_TESTING.md).

## Phase 12 UI/UX and localization — 2026-12-17

Windows x64, Flutter 3.50.3, Dart 3.14.3. Codex stopped after adding `assets/fonts/NotoSansMyanmar.ttf` and its OFL licence. No Phase 12 code had been written.

| Command | Result |
|---|---|
| dart format lib test | 62 files, no outstanding changes |
| flutter analyze --no-pub | No issues |
| flutter test --no-pub | 83 passed (78 existing, 5 new) |
| flutter build windows --release --no-pub | Built build/windows/x64/runner/Release/disasterlink.exe. NuGet fallback message during build |

- New tests: every English string passed to `.tr` or `.fill`, plus SOS categories, urgency, stages, districts and legal sections, has a Myanmar entry; placeholders are preserved; lookup falls back to English; schema 6 settings upgrade to schema 7 and the language survives reopening; a phone widget test switches to Myanmar, opens the privacy notice, resets preferences without losing the language and returns to English.
- Manual check on the Windows release build: English home, Settings, Myanmar home, Myanmar SOS form and Myanmar settings rendered with Myanmar glyphs. The English-mode language selector initially showed missing-glyph boxes for "မြန်မာ"; fixed with a theme-wide font fallback and an explicit font on that label, then rebuilt.
- Not verified: Android rendering, TalkBack and Narrator output, Myanmar keyboard entry, and translation accuracy by a native speaker.

## Phase 13 integration — 2026-12-17

Windows x64, Flutter 3.50.3. Android SDK still absent, so every Android item below is unverified.

| Command | Result |
|---|---|
| flutter analyze --no-pub | No issues |
| flutter test --no-pub | 83 passed |
| flutter test integration_test -d windows --no-pub | 2 passed on the real Windows embedding (debug build) |

Integration coverage by requirement:

| Requirement | Evidence | Status |
|---|---|---|
| Android-to-Windows offline exchange | Real TCP/TLS loopback with independent SQLite stores (`test/lan_test.dart`) | Windows loopback verified. Android and two physical devices unverified |
| Text messaging and recipient acknowledgements | LAN, simulation and engine tests; e2e virtual chat persisted | Verified in software |
| SOS submission and operator acknowledgement | LAN reply after reconnect; e2e simulated SOS stepped to virtual acknowledgement | Verified in software. No dispatch exists |
| Persistent SQLite storage | File reopen, migrations 1 and 6 to 7, rollback tests; e2e reopen of a real file | Verified on Windows |
| Offline queues and reconnection | LAN outage, forced socket loss, backoff and restart recovery tests | Verified on Windows loopback |
| Three-node LoRa simulation | citizen, relay and eoc virtual graph tests and e2e drill | Simulation only. No radio |
| GPS and offline maps | Synthetic permission, provenance and GeoJSON tests | Native location unverified |
| Authentication and privacy | Operator verifier, throttling, TLS mismatch, role filtering tests | Software checks only. No external review |
| Meshtastic boundary | Mock BLE and serial handshakes, protocol fixtures | No hardware available |
| Error handling and recovery | Preference load failure, storage failure, newer schema refusal, engine recovery notice | Verified in tests |

No reproducible critical defects were found in this phase. Not performed: a two-process or two-machine LAN session, Android build or device run, forced process termination during a write, and screen-reader passes. Follow [LAN acceptance](LAN_TESTING.md#manual-acceptance-checklist--pending-physical-verification) for the physical Android and Windows exchange.

## Phase 14 packaging — 2026-12-17

| Command | Result |
|---|---|
| tool/inventory.ps1 | 112 resolved package entries written to SOFTWARE_BILL_OF_MATERIALS.md |
| tool/package_release.ps1 | Built the Windows release and wrote `release/LifeLine-0.1.0-windows-x64-citizen.zip` (14.7 MB), `SHA256SUMS.txt`, `ANDROID-APK-NOT-BUILT.txt` and `docs/` |
| Extract zip and launch disasterlink.exe | Window titled "LifeLine (experimental prototype)" opened, read the existing local database and rendered the home dashboard |
| flutter build apk | Not run: flutter doctor reports "Unable to locate Android SDK" |

The first packaging run failed because Windows PowerShell 5.1 treated Flutter's NuGet stderr note as a terminating error. The script now fails only on nonzero exit codes. A change of the Windows `ProductName` would have moved the app-data folder and hidden existing local databases; it was reverted before packaging and documented in Runner.rc.

No operator desk zip was produced, because that requires a privately generated verifier. The release build is unsigned.

## Android build — 2026-12-17

Installed under `C:\Users\NyiSH\dl-sdk` after the user approved it: Android command-line tools 24.0 (SHA-1 matched Google's repository manifest), Temurin JDK 21.0.13.1+2 (SHA-256 matched Adoptium), platform-tools, platform 36, build-tools 37.0.0 and NDK 28.2.13676358. Android SDK licence terms were accepted. Gradle additionally installed build-tools 36.0.0, platform 35 and CMake 3.22.1. `flutter doctor` now reports the Android toolchain as working.

| Command | Result |
|---|---|
| flutter build apk --release --no-pub | Failed: the stale GeneratedPluginRegistrant referenced the dev-only integration_test plugin |
| flutter build apk --release | Built `app-release.apk` (63.5 MB) in 272 s |
| aapt2 dump badging | com.example.disasterlink 0.1.0, minSdk 24, targetSdk 36, label LifeLine, ABIs arm64-v8a, armeabi-v7a and x86_64, expected INTERNET, location and Bluetooth permissions |
| apksigner verify --print-certs | Valid v2 signature, Android Debug certificate |
| tool/package_release.ps1 -SkipBuild | Added `LifeLine-0.1.0-android-citizen.apk` to `release/` with its SHA-256 |

The packaging script no longer passes `--no-pub` to builds. The APK has not been installed on an emulator or device, so Android runtime behaviour, permissions prompts, rendering and LAN exchange with Windows remain unverified.
