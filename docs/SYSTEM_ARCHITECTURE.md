# System architecture

The Flutter entry point loads preferences and renders an adaptive Material 3 application. Both native runners share lib/. Tests live under test/.

## Planned design

Flutter views observe Riverpod state. Application services will manage offline identities, message priority, expiry, receipts and consent. Domain repository interfaces isolate Drift and SQLite. Use Flutter localization for English and Myanmar Unicode.

The CommunicationAdapter interface separates sending, inbound events and diagnostics from the UI and storage.

| Mode | Adapter | Evidence |
| --- | --- | --- |
| Local Network | Dart sockets and JSON on the same LAN | Acknowledgement from a peer |
| Simulation | In-process simulated LoRa nodes | Explicitly simulated events only |
| Hardware | External devices running Meshtastic firmware | Verified device and radio tests required |

Keep receipt data scoped to its mode. Local acceptance does not establish remote delivery. Core flows must work without internet, towers, cloud or external APIs. Local Network uses real private TCP connections. Simulation uses an isolated graph. Physical messaging remains disabled pending hardware validation.

## Application structure

- core/ defines the Material 3 theme and design tokens (navy, slate, neutral surfaces, red for emergency actions, 6 px corners, no elevation). localization/ holds the English-keyed Myanmar dictionary, the `.tr` and `.fill` lookups and enum labels.
- domain/ holds immutable preferences, activity and message types. communication/ reports adapter availability without probing hardware.
- data/ reads legacy SharedPreferencesAsync choices only on initial import. SQLite stores subsequent preferences. services/ exposes injectable Riverpod providers and serializes writes.
- features/ contains dashboard feeds and preferences. presentation/ supplies responsive navigation and common widgets. main.dart owns ProviderScope, theme and preference loading.
- Activity is scoped by selected mode and starts empty. No events are synthesized. The Riverpod activity stream reads the local repository. A failed preference read offers retry or session defaults. Failed saves leave session changes in place.

## Phase 2 data flow

Domain contracts in lib/domain/repositories.dart cover settings, messages, incidents and related records. One Riverpod-scoped LocalStore owns a Drift connection to a background native SQLite database. The application support path is resolved lazily. Initial settings import is transactional and retains the old preferences as a fallback for older installations.

Schema version 1 defines users, devices, conversations, messages, outbox, incidents and singleton settings. Version 2 adds receipts, nodes, events, locations and indexes. Version 3 appends chat JSON, direction and unread flags. Version 4 adds SOS metadata and a timestamped incident history keyed by ID, mode and stage. Version 5 adds operator entries and enforces one operator reply per SOS per mode. Version 6 adds a local redaction flag. New files install all six steps. Append migrations in lib/data/schema.dart and test old files before shipping. Foreign keys are enabled. Remote sender and destination IDs do not require local profiles. UUIDs are globally unique. Conversations and incidents are mode-scoped.

Times use UTC microseconds since the Unix epoch. Priority is encoded as 0 low, 1 normal, 2 high and 3 emergency. Preserve this ordering and stored enum names across migrations. History is chronological. The dashboard shows newest first and counts queued, attempted and transport-sent messages as pending. Repository changes refresh subscribers after commit. A timer schedules the next expiration while subscribed.

### Delivery lifecycle

1. Save locally or insert and enqueue atomically. Duplicate UUIDs return false without replacing content.
2. Dispatch order is descending priority, creation time and UUID. Mark an attempt before handing off. On mode activation, the engine recovers interrupted attempts within their remaining retry budget.
3. Mark sent to transport or failed. Failed records can be requeued. Relay receipts stay in the audit history. Only matching destination receipts can mark received or acknowledged. Authenticated provenance remains a future transport responsibility.
4. Expire undelivered messages at or after the deadline and remove queue entries atomically. History and confirmed recipient states remain intact.

## Phase 3 communication engine

The app watches engineReadyProvider so the selected mode activates on startup and settings changes. A single MessageOrchestrator serializes commands and inbound events. Each dispatch turn attempts at most one eligible message. A timer wakes for remaining jobs, backoff or expiration. The dashboard continues to read committed SQLite state.

- CommunicationService owns the selected adapter, mode-specific subscriptions, bounded connection and handoff waits, error stream and cleanup. No automatic fallback to another mode occurs.
- MessageValidationService enforces the [version 1 protocol](PROTOCOL.md). Adapters consume typed envelopes. The reference JSON codec is separate from transport framing.
- MessageQueueService derives retry deadlines from durable queue timestamps and attempt counts. PriorityService reserves every fourth choice for the oldest eligible record per mode.
- DeliveryReceiptService checks source mode and time before repository validation. Relay events never advance delivery. A delayed recipient receipt during backoff can cancel a retry.
- MeshtasticAdapter has a manual probe boundary. The deterministic MemoryAdapter lives only in test/communication_test.dart.

## Phase 4 private LAN

Phase 11 introduces [session trust and key storage](SECURITY_THREAT_MODEL.md). Riverpod injects platform-backed device signing keys and a short-lived operator grant. A stored preference cannot grant access. The app rebuilds navigation on role changes. LAN v2 requires TLS and a fresh challenge. The local desk joins through an internal credential.

LanHost manages the Windows listener, session invite, socket roster and pending message routes. LocalNetworkAdapter runs on both client targets. Riverpod preserves the host and client across page changes. Leaving LAN mode stops the host and disconnects the client.

RoutedAdapter filters the durable outbox by participant and session. Status and roster events wake dispatch. Inbound storage can progress while an outbound attempt waits for confirmation, avoiding a deadlock during simultaneous exchanges. See [wire protocol](PROTOCOL.md) and [manual LAN verification](LAN_TESTING.md).

## Phase 5 simulation

SimulationGraph is a discrete-time graph of virtual queues, nodes and undirected links. SimulationAdapter is the only bridge between that graph and the mode-scoped message orchestrator. Dashboard submissions use fixed synthetic endpoints. Adapter acceptance transfers the message to a virtual queue. Forwarding, reception and the reverse acknowledgement produce distinct events. The receipt service validates the mode and destination as it does for the other adapters. A simulated emergency creates a mode-scoped incident upon virtual reception.

The simulation provider coordinates playback, configuration and the graph lifetime. A direct repository query restores pending simulation messages. Run reset is a transaction scoped to simulation conversations and incidents with the sim5 prefix. The run log stays in memory. See [simulator assumptions](SIMULATION.md).

## Messaging

Messaging observes mode-scoped SQLite activity and the active roster. Direct histories group by session, local identity and sorted pair. Named groups also use the thread UUID and title. Announcement keys include the author. The orchestrator validates every copy before one transactional enqueue. Delivery proceeds independently through the existing priority queue. Inbound insertion sets unread once. Opening a thread clears only its displayed history IDs. A storage ACK does not mark anything read.

ChatComposer checks the selected session before submission. Only matching LAN sessions or virtual scenarios can drain a queue. Changing modes discards the view selection. Attachments are optional manual coordinate pairs and never read device sensors. See [wire format](PROTOCOL.md).

## Phase 7 incident lifecycle

The SOS form collects synthetic details and confirms the target before submission. MessageOrchestrator validates v3 and awaits a single SQLite transaction containing the message, incident, Submitted entry and eligible outbox item. Transport work starts after commit. The reserved exercise.local room only saves locally. Replays with the same UUID cannot create a second incident. Simulation uses the same incident through receipt, avoiding the legacy dashboard drill insertion.

A receiving store adds Received before sending its application ACK. On the sender a valid destination receipt records Received once. A relay event has no effect on the incident. After receipt the demo operator can record Under review, Accepted for coordination, Assistance planned, Resolved and Closed in order. SQLite checks the prior stage within the write transaction. Resolution removes an item from active counts. Changes are local UTC events displayed in device time. Simulation reset records closure for outstanding exercises.

## Operations center

The shell dispatches operator pages to OperationsCenter. Operations builds a mode-scoped view from SQLite Activity. It exposes received LAN SOS records, simulated incidents, selected-audience bulletins and reply states. Its health rows carry only timestamp, direction, type and delivery state. Citizen pages omit incoming operator cases, operator notes and outgoing LAN desk replies. A transient operator grant gates role selection and desk mutations. No production identity boundary is implied.

Total counts include archived cases in scope. Active uses the incident flag. Unreviewed means active with no review stage reached. Resolved includes subsequently closed cases that reached resolution. Pending and failed count individual transport copies in this device's mode. Connected clients use the live local host roster when hosting or the joined client roster otherwise. Simulation nodes never contribute to this count.

Incident history, the creation of each return message and timestamped desk entries supply the audit list. Only the detail panel shows note bodies. The map uses a local equal-angle grid scaled to shared coordinates. No external geocoder or tile request is made. The host routes to the named participant without copying arbitrary room traffic into the operator database.

## Phase 9 location

The SOS form explicitly invokes LocationService through Riverpod. PlatformLocation wraps Geolocator permissions and single fixes. Simulation never requests device readings. No stream, startup permission check or separate position history is created. The Windows 0.3.1 plugin sends Unix seconds through a millisecond codec. LocationService normalizes the resulting 1970 timestamp on Windows and tests both unit conventions.

After confirmation the SOS envelope carries only the chosen point, directions and optional provenance. The orchestrator serializes removal against outgoing sends. A transaction clears structured fields and removes pending copies from the queue. The redaction flag prevents retry and the original UUID prevents replay from restoring coordinates. The simulation graph discards matching queued packets and event payloads.

CitizenMap and the operator workspace pass scoped records into IncidentMap. OfflineLayer reads the local reference file under size, geometry and attribution limits. See [location behavior](OFFLINE_MAPS.md).

## Phase 10 device interface

The engine subscribes to adapters with manualConnection without initiating discovery or attempting a connection. Network controls explicitly invoke discovery and attachment. MeshtasticAdapter owns the handshake, connection epoch, stream lifetime and pending packet correlations independently of storage and widgets. The app provider leaves allowText disabled.

Under lib/communication/mesh, link.dart defines discovery and byte I/O, platform_link.dart invokes the native API, wire.dart handles the protobuf subset and serial framing, mapping.dart enforces the application profile and meshtastic_adapter.dart handles events. MeshBle.kt and mesh_serial.cpp own their native resources. Mock links are confined to tests. See [device contract](MESHTASTIC.md).

## Phase 12 localization and presentation

- `Language` (en, my) is part of `ApplicationSettings` and persists in the `settings.language` column added by schema 7. Reset preferences keeps the language.
- `Strings.language` is set from settings when `MaterialApp` builds. The app is keyed by role and language, so a change rebuilds every screen. `MaterialApp.locale` and `GlobalMaterialLocalizations.delegates` localize built-in Material widgets.
- English source text is the lookup key in `lib/localization/myanmar.dart`. Missing entries fall back to English. Templates such as `{n} pending messages` use `.fill`. Stored records, user text, IDs and protocol values are never translated. `test/localization_test.dart` fails if any `.tr` string or enum label lacks a Myanmar entry.
- Noto Sans Myanmar is bundled and set as the theme-wide font fallback so Myanmar renders on Windows and Android without relying on system fonts.
- `LoadingState` is a skeleton placeholder that stops pulsing when the platform requests reduced motion. Terms of use and Privacy notice live in `lib/features/legal.dart`.

## Phase 13 and 14 verification and packaging

- `integration_test/app_test.dart` drives the real Windows embedding with a temporary SQLite file and a synthetic operator grant.
- `tool/package_release.ps1` builds the Windows release (and the APK when an Android toolchain exists), zips the runner, copies documentation and writes SHA-256 checksums into `release/`. An optional public operator verifier produces an operator desk build. Artifacts are excluded from Git.
- On Windows the data folder is derived from `CompanyName` and `ProductName` in `windows/runner/Runner.rc`. These stay `com.example` and `disasterlink` so existing local databases remain readable.

