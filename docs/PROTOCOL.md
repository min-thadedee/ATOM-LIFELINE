# LifeLine application protocol v1–v4

This internal contract describes an application message. The LAN transport uses the framing below. No radio protocol is deployed. Adapters take a typed MessageEnvelope and return typed events. EnvelopeJson provides a reference JSON codec independently of the adapter.

## Reference representation

Use a UTF-8 JSON object of at most 8192 bytes, including JSON escaping. Emit one of each field below. Key order has no meaning. Unknown fields and unsupported versions are rejected. Never include local delivery state, retry counters or credentials.

| Key | Value |
| --- | --- |
| version | Integer 1 for legacy or 2 for chat or 3 for structured SOS or 4 for SOS with fix metadata |
| id | Lowercase hyphenated UUID. Generate v4 once and reuse it for retries |
| sender, destination, conversation | Each is 1–128 ASCII letters, digits, periods, underscores, colons or hyphens |
| type | text for conversation, alert for notices, sos for emergency requests, operatorAck for a deliberate operator reply |
| priority | low, normal, high or emergency |
| content | Nonblank Unicode string, at most 4096 UTF-8 bytes before escaping |
| created, expires | UTC strings in Dart toIso8601String format, ending in Z, with milliseconds and optional additional microseconds |
| mode | lan, simulation or hardware. Must match the incoming adapter |

Expiration must follow creation by at most seven days. Reject expired inbound messages. Application-level size checks also apply to typed messages. A smaller adapter content limit takes precedence. A future radio adapter must define its own compact framing, size accounting, fragmentation and reassembly policy. Do not transmit this JSON directly as a LoRa frame.

## Chat extension

Version 2 requires one additional field, `chat`. Upgrade all clients and the host together. Its exact keys are kind (direct, group or announcement), members (sorted list including sender and destination), title, thread and batch (UUIDs), lat and lon. Coordinates are both null or both decimal numbers within ±90 and ±180 respectively. Chat IDs use the LAN participant syntax. Allow 2–32 unique members, exactly two for direct and at least three for group. Direct titles are empty. Other titles require 1–64 UTF-16 code units excluding line breaks and vertical bars.

The conversation field remains the LAN room or synthetic scenario. Send one independently addressed text envelope per destination with a shared batch UUID. Use the same thread and roster for replies and a fresh batch per post. Only the author posts in an announcement thread. This is a client convention with no authenticated roles. Each copy gets independent delivery receipts. Read state and direction stay local.

## Structured SOS

Version 3 requires a single extra `sos` object instead of chat. Type must be sos and priority emergency. Use the existing envelope UUID as the incident ID. Sender, destination, creation time and description are envelope fields. Description is nonblank and limited to 400 UTF-16 code units. The six object fields are category (flood, earthquake, storm, medical, trapped, missing, evacuation, supplies, other), urgency (standard, urgent, critical), people (null or 1–999999), place (up to 180 UTF-16 code units), latitude and longitude (both null or a valid pair). Default lifetime is 24 hours. Written and numeric location require explicit sender consent. No operational decisions travel as receipts.

## Submission and dispatch

The local test form submits ordinary text with a 24-hour lifetime and conversation ID `prototype`. These IDs are unverified. These local entries are ineligible for LAN dispatch. Joined clients instead use their assigned LAN session.

The orchestrator validates input, generates the UUID, saves the conversation, message and outbox entry in one transaction and selects only the configured mode. Previously stored UUIDs cannot overwrite history. Matching duplicates can be acknowledged again without extra history records.

The scheduler prefers higher priority. Every fourth eligible dispatch in each active scheduler goes to the oldest waiting item. Ties use creation time and UUID. An unsupported adapter leaves the item queued without consuming an attempt. A supported transport has three attempts including the initial one. After temporary failures the next attempt is due two then four seconds after requeue. Permanent rejection or exhausted retries mark failure. Initialization, connection and send operations have individual ten-second timeouts.

The persistent attempt counter is incremented before handoff. On activation, interrupted attempts are requeued with their existing budget and a new backoff interval, or failed if exhausted. A timeout or crash may leave handoff uncertain. Reusing UUIDs supports duplicate suppression, without an exactly-once guarantee. A successful handoff ends retries. Missing confirmation alone does not cause resending.

## Receipt events

A receipt carries a message UUID, reporting node ID, kind and UTC event time. The adapter supplies mode context. The event must fall within the message lifetime and cannot be in the future. Only a matching destination ID can advance recipient state. LAN IDs bind to the first proven device key in the room. The trusted relay reports receipts. No human identity is verified.

- relay records an intermediate acknowledgement only.
- received records receipt at the destination.
- acknowledged records a distinct destination acknowledgement. It can arrive before received and is never downgraded by a later received event.

A receipt during retry backoff is accepted only after at least one attempt. Unattempted, failed and expired messages cannot be confirmed. Duplicate receipts are idempotent by message, node and kind. No adapter fabricates a receipt in response to local persistence or transport acceptance. No SOS response, dispatch or rescue can be inferred.

## Phase 4 private TCP framing

The Windows host binds one selected private or loopback IPv4 address. Each TCP frame is UTF-8 JSON terminated by LF, capped at 12,288 bytes before LF. Invalid frames end the connection. Base64 is a framing convenience only. Use TLS and the exact invited certificate. Plain TCP peers are incompatible.

1. The participant invite is a 12-hex room label, 32 random bytes and the certificate DER, separated by periods. The last two fields use padded base64url. Trust only this certificate for disasterlink.invalid on the connected private socket. The server sends challenge with a fresh base64url nonce. Within six seconds join with v=2, invite, id, key and signature. Sign compact UTF-8 JSON [2,room,id,nonce] with Ed25519. Encode public key and signature in standard base64. Room is lan4: plus the label. IDs use 1–32 ASCII letters, digits, underscores or hyphens. The first key holds the ID until shutdown. A separate secret enables the local desk socket, required for receiving SOS and sending operatorAck.
2. The host replies joined with room and broadcasts peers with ids. Ping and pong check liveness every five seconds. Client and host read timeouts are 16 and 20 seconds. Unexpected disconnect schedules up to five reconnect attempts after 1, 2, 4, 8 and 16 seconds. Manual disconnect cancels retries.
3. A message frame carries the base64 reference envelope in body. The host validates mode, session, expiry, sender socket, destination, schema and size. It routes to the named connected client only. Limits are 32 sockets and 512 pending routes. Sender SQLite is the queue.
4. A recipient sends stored with the message ID after its database transaction completes or after checking an identical unexpired duplicate. The host accepts it only from the socket associated with that route and supplies the reporting ID. The sender waits up to seven seconds. A stored event establishes both receipt and automatic application acknowledgement. These entries share one source event and sender-observed timestamp. Neither implies human review. Missing storage confirmation triggers the retry policy.
5. Eligibility requires matching mode, session and sender identity plus an online recipient. Reconnect with the same ID and invite to resume. Starting a new host rotates the session. Older session records remain isolated.

## Simulation exercise

Simulation uses typed envelopes in memory with mode simulation, conversation sim5 followed by a period and scenario name, sender citizen and destination eoc. The simulated reverse path carries the recipient acknowledgement. It does not use LAN framing or physical radio packets. Timing and reset rules are described in [SIMULATION.md](SIMULATION.md).

## Operator acknowledgement

The operator action creates a high-priority version 1 message of type operatorAck with a fresh UUID and a 24-hour lifetime. Its content is exactly the original canonical SOS UUID. The message uses the same mode and room, with reversed endpoints. Storage checks these fields against the local structured SOS, checks LAN direction and enforces one return per incident. Transport retries reuse the return UUID. Upgrade the host and both participants together.

The original recipient app receipt confirms storage. The separate operator reply records an explicit demo action. Its own delivery is tracked by normal receipts. No reply carries a note, coordination decision, location, assignment or confirmation of dispatch. IDs in this prototype are unauthenticated.

## SOS coordinate provenance

Version 4 extends the six v3 SOS fields with a required fix object. It requires a coordinate pair. The three keys are source (device, lastKnown, manual or synthetic), measured (UTC ISO 8601) and accuracy (positive horizontal metres or null). Manual and synthetic sources have null time and accuracy. The sender labels system-reported mock readings synthetic. Device source describes the reading at capture. Receivers evaluate age independently. Origin claims are not authenticated. Older v3 coordinates are displayed as manually entered. All peers require LAN handshake v2 even when sending an older envelope. The local redaction flag is never serialized.

## Meshtastic boundary

The reference JSON envelopes do not cross this radio interface. See [Meshtastic wire subset and application profile](MESHTASTIC.md#wire-subset-and-application-profile) for the strict text mapping, configuration negotiation, size limits, unverified radio acknowledgements and intentionally unsupported message classes.
