# Product requirements

LifeLine aims to help communities and telecom operators communicate during floods, storms, earthquakes and network outages using Android phones and Windows laptops.

## MVP acceptance goals for later phases

- Create an offline identity and retain message history across restarts.
- Exchange JSON messages between two devices on an isolated LAN. Show priority, enforce expiration and distinguish a send attempt from a recipient receipt.
- Send SOS requests and show them on an emergency operations dashboard. Never imply dispatch or rescue without evidence.
- Simulate nodes and events with visible simulation labels. Expose diagnostics by mode.
- Support manual location entry and offline maps. Share location only with consent.
- Localize the interface in English and Myanmar Unicode.
- Keep physical hardware unavailable until verified with real equipment.

Initialization covers only tooling, project scaffolding, smoke testing and documentation.

## Phase 1 scope

Seven navigable destinations, honest offline status and empty states, prominent SOS access with an unavailable notice, adaptive layouts, accessible text sizing, demonstration roles and saved local preferences. No message transport, offline tiles, simulated traffic or physical radio is included.

## Phase 2 scope

The app stores local records across restarts, prevents duplicate message IDs, distinguishes relay receipts from recipient confirmations and exposes mode-specific history and active incidents. A failed read must surface a recovery option without resetting the database. No real personal data or automatic fixture insertion is required.

## Phase 3 scope

Provide a mode-specific adapter lifecycle and persistent scheduling engine with bounded retries, fair priority selection, expiry, restart recovery, duplicate suppression and separate receipt events. Permit local test submissions. No device communication or simulated connectivity is claimed.

## Phase 4 scope

Offer Windows hosting, manual Android and Windows client connections, roster-based routing and genuine storage confirmation on an isolated private LAN. Preserve queued messages during outages. Keep simulation and hardware separate. See [manual acceptance tests](LAN_TESTING.md).

## Phase 5 scope

Demonstrate synthetic emergency forwarding and acknowledgements over a configurable three-node graph with repeatable delays, loss, duplicate suppression, battery and availability changes. Simulated messages and incidents remain separate from LAN activity. No performance or coverage prediction is provided.
