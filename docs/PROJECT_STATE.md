# Project state — Phase 14, 2026-12-17

LifeLine 0.1.0 is a hackathon MVP of an experimental offline-first communication prototype for Android and Windows. It is not a certified emergency service and must only be used with synthetic data.

## Status by phase

| Phase | Status |
|---|---|
| 0 to 11 | Implemented by Codex and committed. Verified on Windows by automated tests. Android never built |
| 12 UI/UX and localization | Completed after Codex stopped (only the Myanmar font had been added). English and Myanmar Unicode, refined theme, captioned phone navigation, skeleton loaders, Terms of use and Privacy notice |
| 13 Integration | Windows integration tests on the real embedding, requirement verification matrix. No critical defects reproduced |
| 14 Packaging | `tool/package_release.ps1`, Windows x64 release zip and debug-signed Android APK with checksums, installation guide, user and operator manuals, demo script, updated licence register and SBOM |

## Implemented, simulated and unverified

| Area | Implemented and verified on Windows | Simulated | Unverified |
|---|---|---|---|
| Local Network | TLS TCP host and clients, chat, groups, SOS, receipts, operator reply, offline queues, reconnect (loopback tests) | | Android, two physical devices, internet-disabled network, firewall behaviour |
| LoRa | | Seeded three-node virtual graph with partition, loss, duplicates, delay, battery | Any radio performance |
| Meshtastic | Protocol framing and mock BLE and serial handshakes | | Physical radio, BLE on Android, COM ports, RF delivery |
| Storage | SQLite schema 7, migrations, reopen, rollback | | Forced termination, Android storage |
| Location and maps | Consent, synthetic points, GeoJSON layers, deletion | | Native GPS readings |
| Security | Operator verifier, throttling, TLS pinning checks, role filtering | | External review, secure storage lifecycle on devices |
| Localization | Full dictionary coverage test, Windows rendering checked | | Native-speaker review, Android rendering, screen readers |

## Latest verification

`flutter analyze` no issues; `flutter test` 83 passed; `flutter test integration_test -d windows` 2 passed; `tool/package_release.ps1` packaged `release/LifeLine-0.1.0-windows-x64-citizen.zip` (extracted and launched) and `release/LifeLine-0.1.0-android-citizen.apk` (built and inspected, not yet run on a device). See the [test report](TEST_REPORT.md).

## Blockers and next steps

1. Install the APK on a phone and run the user flows; nothing has run on Android yet.
2. Run the two-device [LAN acceptance](LAN_TESTING.md#manual-acceptance-checklist--pending-physical-verification) with internet disconnected.
3. Operator and hosting features need a provisioned build (`-OperatorVerifier`). Default builds lock them by design.
4. Native-speaker review of Myanmar text; physical Meshtastic testing; security and legal gates in the [risk register](RISK_REGISTER.md).

## Phase history

Phase 13 adds `integration_test/app_test.dart`, which drives the real Windows build through a simulated SOS, a virtual chat, a database reopen and a Myanmar relaunch. Unit, widget and integration results are mapped to each requirement in the [test report](TEST_REPORT.md#phase-13-integration--2026-12-17). Android and two-device acceptance remain blocked by the missing Android SDK.

Phase 12 adds a persisted English or Myanmar Unicode interface (settings schema 7), a bundled Noto Sans Myanmar font, a navy, slate and neutral theme with red reserved for emergency actions, flat surfaces without shadows, captioned phone navigation, skeleton loading states and in-app Terms of use and Privacy notice pages. Operational counts remain derived from local records. Myanmar strings need native-speaker review.


LAN v2 requires TLS, device proof and a new invitation. The local desk requires [operator provisioning](SECURITY_THREAT_MODEL.md). Only synthetic exercises are in scope. Review [security and legal gates](RISK_REGISTER.md), [ownership proposal](IP_OWNERSHIP.md), [invention intake](INVENTION_DISCLOSURE.md) and [dependency inventory](SOFTWARE_BILL_OF_MATERIALS.md).

[Meshtastic integration](MESHTASTIC.md) now exposes explicit Android BLE and Windows USB serial discovery and device configuration checks. The text-only profile is disabled by default. Routing reports never generate application delivery receipts. No hardware or RF verification has occurred. See [third-party licensing](THIRD_PARTY_LICENSES.md#phase-10-meshtastic-interoperability).

[Location and offline layers](OFFLINE_MAPS.md) covers on-demand device and cached readings, manual entry, synthetic previews, consent, local deletion and role-filtered incident maps. The receiver can use local GeoJSON or the built-in coordinate fallback. No online map requests are made.

The Windows-focused operations center includes incident search and filtering, overview counts, live connectivity, local notes, regional exercise groupings, an offline coordinate map, audit events and community announcements. Incoming SOS and deliberate operator replies persist independently. The citizen view distinguishes a returned acknowledgement from an automatic storage receipt. See [device acceptance](LAN_TESTING.md#operations-center-acceptance).

Emergency SOS supports nine categories, urgency, optional headcount and consent-based manual location. Test requests use Simulation or a joined LAN room. Unjoined LAN exercises remain local. Incident history and delivery are tracked separately. Demo operators can advance received incidents through closure on their own device.

The Messages screen includes persistent direct and group conversations, selected-audience announcements, search, unread badges, delivery history, outbox retries and optional consent-based test coordinates. SQLite schema 6 and envelopes v1–v4 preserve legacy records. LAN groups use independently acknowledged recipient copies. See [protocol](PROTOCOL.md).

Simulation Mode runs a seeded, configurable virtual graph through SimulationAdapter. The dashboard offers four synthetic scenarios, node and link controls, automatic playback, single stepping, an event log, outcomes and reset. Virtual emergencies use mode-specific messages, incidents and receipts. The Windows private TCP host and clients remain separate. Hardware integration remains unverified.

All 78 tests passed and the Windows debug executable built. Native positioning remains unverified. Android remains blocked by the missing SDK. See [simulation guide](SIMULATION.md), [test report](TEST_REPORT.md) and [limitations](KNOWN_LIMITATIONS.md).

Next work includes Android and physical LAN acceptance, native credential lifecycle validation and independent identity enrollment. Actual radio measurements require future hardware testing. No real SOS service or dispatch is available.
