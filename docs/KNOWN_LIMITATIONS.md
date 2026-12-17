# Known limitations

- [Phase 11 risk register](RISK_REGISTER.md) tracks unresolved security, privacy and ownership issues. No verified human identity, production authorization or end-to-end delivery proof.
- Storage is unencrypted. Use synthetic data only. No location is collected automatically. There is no backup, synchronization or automatic repair service.
- Dashboard queries load the selected mode history into memory. Paginate before large deployments. Refresh notifications assume one application repository instance. Expiration relies on the device clock.
- Reopening a file is covered on Windows. Forced termination, power loss, native app relaunch, Android device storage and actual upgrade from a deployed package remain unverified.
- Android SDK and adb were unavailable. Flutter flagged Java 26.0.1 as newer than its known valid combinations with Gradle 9.5.0. Standalone Java probes hung. Follow [Android setup](../README.md#android-setup) before Android verification.
- Flutter and Dart are available via the session PATH command in README.md. The permanent PATH was left unchanged.
- Generated example identifiers and debug signing are for local development. Choose authorized identifiers and signing arrangements before distribution.
- No physical LoRa equipment is available. No field or independent penetration testing has occurred.
- Simulation is a synthetic graph only. The external device interface is unverified. The in-memory adapter is test-only. No background service runs after app exit. Recovery runs when the mode is activated. Retry and fairness decisions assume one active engine per database.
- Test IDs are unverified and receipts rely on the host and receiving application. Prototype queue entries are isolated from LAN traffic. Timeouts cannot prove a remote handoff did not occur.
- TLS depends on private exchange of the host certificate and bearer invite. Use fictional data on isolated networks. No public or wildcard binding, DNS names, IPv6 or QR pairing are supported.
- Windows localhost tests use independent sockets within one process. Android, physical network loss, internet-disabled devices and private firewall behavior have not been verified. Clients must rejoin the same live session after restart. A new host session cannot send old queued records.
- The simulator does not predict radio performance. SQLite retains mode-specific records, while virtual hop position, configuration and event log are session-only. See [simulation limits](SIMULATION.md).

- Phase 6 rosters are fixed, visible to every recipient and limited to 32 including the sender. Announcements target selected IDs only. The simulator models virtual receipt and ACK without a human reply. The composer size selection resets per message.
- Rejoin the same running LAN room and identity after restarting. Old host sessions cannot resume on a new host. Before joining, the local exercise queue never transmits. Pre-v3 records lack direction and unread metadata and default to outgoing and read.
- All participants need the v2 chat codec. Local session histories are visible on a shared device. No private account separation, end-to-end encryption, automatic GPS, media, human read receipts or production authorization is provided.

- SOS is a synthetic exercise. No emergency endpoint, guaranteed satellite fix, live agency, production operator authentication or remote coordination synchronization exists. The host sees messages and storage is unencrypted. Never enter personal, medical or real location data. Each request targets the local desk or the virtual operations center.
- An unjoined LAN exercise cannot later be transmitted. Joined messages require the original room and ID. Delivery expiry or failure leaves the incident record intact. Only received exercises can enter operator review. Simulation reset archives structured simulation incidents without implying resolution. Legacy virtual dashboard drills retain their original summary cards.
- All LAN peers and the host must support protocol v3 for structured SOS. UUID replay is suppressed. Two separately confirmed submissions have distinct IDs.

- Local operator access expires after 15 minutes. A shared code does not establish a named operator. Dedicated profiles are required. An unlocked desk sees earlier received incidents on its workstation.
- Coordinates are plotted on a grid without street data, routing, terrain or dateline correction. Marker overlap is possible. Synthetic community selection is local. Operator notes and audit events persist without an automatic retention policy or tamper protection. Enter only non-personal exercise details.
- Counts cover this local store and current mode. Communication lists the latest 100 metadata rows. A host must join as a participant to receive addressed incidents. Region-wide aggregation and physical Windows–Android acceptance remain unverified.

- Location services depend on OS permissions, provider availability, hardware and cache freshness. Windows desktop support and Android permission prompts need physical verification. GPS as a source cannot be established from Geolocator's generic position. A system reading may be approximate. Only use synthetic inputs in exchanges.
- Optional local GeoJSON is provisioned in the application support directory. No street data, public tiles or third-party offline packages ship in this build. See [format and usage limits](OFFLINE_MAPS.md).
- Removal is logical local deletion of structured attachments. No secure disk erasure, remote recall, removal of free text or clearing OS cache is provided. A pending local message with its coordinates removed cannot be resent. The demo roles are not a security boundary.

- Phase 10 is a connection boundary. Android Kotlin compilation, BLE permission prompts, pairing and MTU support remain unverified. Windows native COM code compiled but no port or radio was opened during automated checks. Some boards require different drivers, startup timing or pairing. A port name is not proof of device identity.
- A successful API handshake does not authenticate hardware or validate RF delivery. Probing can drain queued node messages. The shipped app keeps text transmission and import disabled. No SOS, coordinates, group traffic, firmware updates, raw configuration persistence or final recipient receipts are supported on this transport. See [validation checklist](MESHTASTIC.md#physical-validation-checklist).

- Phase 12 Myanmar strings were drafted without native-speaker or emergency-terminology review. Review [myanmar.dart](../lib/localization/myanmar.dart) before any field exercise. Stored records, IDs, protocol values and messages typed by users are not translated. Strings absent from the dictionary fall back to English. The English legal text prevails.
- The in-app Terms of use and Privacy notice are prototype notices, not counsel-approved documents.
- Screen-reader output, Android rendering and Myanmar keyboard input are unverified. The bottom navigation captions do not scale with the text-size setting to keep them on one line.

- Phase 14 Windows artifacts are unsigned and have no installer or auto-update. SmartScreen may warn. The APK is signed with the Flutter debug key and has never been installed or run on an Android device or emulator. Configure a release keystore before any wider distribution.
- The default package is a citizen build with operator desk and hosting locked. An operator desk build needs a privately generated verifier, so a two-device demo requires that preparation step.
- The Windows CompanyName remains the template value `com.example` because it determines the local data folder. Changing it needs a data migration.
