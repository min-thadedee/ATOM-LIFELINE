# Phase 11 threat model and exercise policy

Scope includes Android and Windows UI, Drift storage, platform bridges, dependencies and LAN v2. Protect device seeds, session invitations, role grants, identities, messages, locations, operator records and queue availability. Assume a hostile LAN, dishonest invite holders, curious workstation users and device theft. Trust the installed binary, OS account, secure storage provider, private provisioning channel and selected host. A malicious host sees plaintext and controls delivery. Use dedicated profiles, fictional identities and synthetic records only. Never use for dispatch.

## Boundaries and controls

| Threat | Control | Residual risk |
|---|---|---|
| Unauthorized connection | Exact private or loopback bind, random 256-bit room secret inside TLS, short join deadline | Copied participant invite permits joins until host shutdown |
| Insecure connection or alteration | Per-start P-256 X.509 certificate trusted only from the invite, normal TLS name and chain checks plus exact DER match | Host substitution if invite channel compromised. No end-to-end encryption |
| Spoofing | Ed25519 proof over version, room, ID and new server challenge. First key holds name across disconnect. Sender checked against socket | First claim is unverified. Stable public key linkable by hosts |
| False emergency | Structured validation, synthetic notice, explicit confirmation, separate case review | No verification of facts or person. Independently check every report |
| Unauthorized operator | Provisioned local grant, repository mutation checks, separate host-local desk invite, desk-only SOS destination and reply source | Shared exercise code, compromised PC or modified software can bypass |
| Replay | Fresh challenge, TLS, room and sender checks, expiry, five-minute future skew, receipt bound to live route and socket | Clock manipulation, retry traffic and new UUID resubmissions |
| Duplicate messages | Durable unique IDs, matching duplicate receipt checks and one reply per request | No semantic duplicate detection |
| Malformed input | Numeric IP, bounded IDs, UTF-8 JSON shape and version, 12,288-byte frames and 8,192-byte envelopes, disconnect on invalid input | Further parser fuzzing and slow-peer tests pending |
| Disclosure | Directed routing, citizen and operations projections, health metadata only, bounded event types | Host, memory, clipboard, local database and OS diagnostics remain sensitive |
| Location access | Explicit acquisition, preview and consent, source labels and local deletion | Recipient copies, manual text and OS caches remain |
| Exhaustion | 32 sockets, 128 room identities, 64 frames per one-second window per socket, 512 pending routes, 4,096 incoming records per room per store. Outbox limit 512 with last 32 reserved for SOS | Handshake CPU, multiple rooms, historical storage and slow readers can still exhaust resources |
| Database corruption | Atomic changes, constraints and migrations, surface failures without automatic deletion | No authenticated storage or proven recovery. Stop writes, preserve damaged file securely for authorized diagnosis, restore only a verified separate copy |
| Device loss | OS secure storage for signing seed, Android backup opt-out, transient grants | SQLite remains readable to privileged users. Stop room, revoke device access externally and rotate verifier |

Use [OWASP authorization guidance](https://cheatsheetseries.owasp.org/cheatsheets/Authorization_Cheat_Sheet.html) and [logging guidance](https://cheatsheetseries.owasp.org/cheatsheets/Logging_Cheat_Sheet.html) for review. [Dart TLS](https://api.dart.dev/dart-io/SecureSocket/secure.html) uses the logical certificate name on the already connected numeric socket. No bad-certificate callback or public root fallback. TLS authenticates each hop. A stored receipt reports an application claim, never rescue or human review.

## Provision an isolated exercise

1. On a private administrator console without transcription, run tool/new_operator_code.ps1. Store the random private code in an approved vault. Keep it out of build options, screenshots, chat, source and logs. Do not use a password in its place.
2. Build the Windows desk with `flutter build windows --debug --dart-define=DISASTERLINK_OPERATOR_SHA256=<public-verifier>` substituting only the 64 lowercase hex digest. Default builds deny operator and hosting access. Issue the secret privately to the intended tester. Rotate by replacing the build and retiring old copies.
3. In Settings select Emergency operator and enter the code. A grant lasts 15 minutes. Switching to citizen or restarting locks access. Close all dialogs before handover. Unlock again and create a new room after expiry. Never leave a desk unattended.
4. Start the host and join locally using the auto-filled participant form. The application substitutes a separate desk credential internally. Reveal only the participant invite, transfer directly through an authenticated private channel, hide it and clear clipboard history. Verify the desk ID separately. Stop hosting on suspected leakage. Keep clocks synchronized and restart before certificate expiry (one day).
5. Clients require [secure storage](https://pub.dev/packages/flutter_secure_storage) for their Ed25519 seed. No plaintext fallback. A lost key needs a fresh room. Verify platform behavior before testing with devices.

## Privacy and disposal

Use only fictional names and minimal exercise details. Do not attach real coordinates. No continuous tracking. Operations views exclude private chat bodies by default. Repository access is internal to a trusted application process. Use separate OS accounts and data directories for separate people. Switching roles does not partition files.

The host keeps the latest 128 security outcomes in RAM with UTC times and fixed labels only. Roster and keys are transient. Invites can remain in UI memory. No remote analytics added. Never export raw test logs or database files without inspection.

Expiry stops forwarding but leaves history. Messages, incident history, notes and preferences persist until removed. At exercise end use Delete local location on each receiving and sending device, stop the host and close the app. Have the authorized device custodian clear the dedicated test profile including app data, SQLite sidecars, cached layers, secure storage and backups per organizational policy. Confirm a clean startup. No automatic purge, remote recall or forensic erase guarantee. See [release blockers](RISK_REGISTER.md).
