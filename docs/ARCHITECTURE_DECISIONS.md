# Architecture decisions

- Use one Flutter and Dart application for Android and Windows to share UI and domain logic. Use Material 3.
- Introduce Riverpod and Drift with SQLite when state and persistence are needed. Validate native dependencies on both targets first.
- Use Dart networking and JSON for initial LAN interoperability. Leave discovery and packet handling open until transport design.
- Keep simulation independent of physical transport. Start future radio integration with existing Meshtastic firmware. Proprietary firmware is outside the MVP.
- Use standard cryptographic libraries after threat modeling. Phase 11 supersedes earlier trust assumptions below.

## Phase 1

Riverpod manages navigation, settings and per-mode activity. Use shared_preferences for non-sensitive display choices only. Reserve Drift for durable records after compatibility checks. Demo roles reorder content without granting permissions. The mobile navigation limits direct actions to four plus More to keep touch targets large.

## Phase 2

Use [Drift NativeDatabase](https://drift.simonbinder.eu/platforms/vm/) with [sqlite3 native assets](https://pub.dev/packages/sqlite3) for Android and Windows. Both targets are documented. Windows validation includes file tests and native asset packaging. Android requires a local SDK for build verification.

Keep parameterized SQL and explicit versioned migrations inside the data layer. Drift manages transactions and background execution. Repository interfaces expose only domain values. SQLite becomes the settings source after a one-time import. Avoid automatic destructive recovery. Unknown versions fail closed.

## Phase 3

Retain schema version 2. The outbox already stores the attempt count and most recent queue timestamp needed for deterministic exponential backoff. Recovery reuses the same UUID. A crash can leave a handoff uncertain, so recipients must deduplicate. Retry only temporary failures before accepted handoff. Transport handoff, relay acknowledgement, recipient receipt and recipient acknowledgement remain distinct evidence.

Keep transport implementations unavailable until separately verified. No physical radio packet format has been chosen. Protocol details and default limits are in [PROTOCOL.md](PROTOCOL.md).

## Phase 4

Use dart:io TCP with bounded newline-delimited JSON frames. The optional Windows listener binds only a selected private or loopback address. Clients use numeric addresses without DNS. The host keeps transient routes only. Session-scoped queue eligibility prevents replay of Phase 3 local tests. The shared invite and participant ID checks are development controls only. No new dependencies or firewall changes were required.

## Phase 5

Keep graph scheduling independent of sockets and radio firmware. Use a seeded Dart random generator and deterministic queue traversal. Capture the current queue set at tick start so a packet advances at most one hop. A virtual deadline is independent of the longer UTC storage lifetime. Persist application-level outcomes and retain per-hop state only in the current process. No new database schema or dependency is necessary.

## Phase 11

Use dart:io TLS with a per-start trusted certificate and Ed25519 proof of possession. Verify exact host identity from an independently transferred invite. Keep human verification out of scope for synthetic sessions. Avoid silently replacing inaccessible device keys with ephemeral keys. Gate the Windows desk with a short-lived grant and an internal host credential. See [threat model](SECURITY_THREAT_MODEL.md) and [release blockers](RISK_REGISTER.md).
