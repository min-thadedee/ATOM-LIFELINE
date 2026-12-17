# Meshtastic hardware boundary

Phase 10 • 2026-12-17 • Hardware Integration Unverified

No physical device, radio link, geographic coverage or delivery has been validated. No firmware, SDK, generated Meshtastic binding or radio binary is included. The production-facing UI allows discovery and a device API handshake only. The text path is exercised through injected synthetic links. A physical node may independently generate background traffic.

## Connection

Choose Network → Hardware. Selection alone does not open a device. Use a dedicated test node with fictional configuration and no sensitive traffic. Close other client applications first. A configuration request can read device settings and drain queued client messages. The probe discards these records without logging or persisting them. Never attach to an unknown serial interface.

- Windows. Use a data-capable USB cable and the [official board-specific driver guidance](https://meshtastic.org/docs/getting-started/serial-drivers/). Verify the COM port in Device Manager. List serial ports, select the verified port and confirm Check device. The list includes non-Meshtastic ports. An exclusive open can fail if another client owns the port. Unplugging or a failed read/write releases the handle when the driver reports an error. A silent hung driver is not a positive link test.
- Android. Enable Bluetooth, then Scan for Meshtastic devices. On API 31+ allow Nearby devices scan and connect. Earlier supported releases require legacy Bluetooth and foreground location permissions for discovery and may require location services enabled. The scan uses a service filter for six seconds and does not request a geographical fix. Select the matching BLE address suffix and respond to OS pairing prompts. Resolve a denial in Settings or keep using LAN or Simulation. The scan flag neverForLocation may filter some advertisements.
- Confirm that a valid handshake still shows Hardware Integration Unverified. Disconnect explicitly or switch modes to close the platform connection. A timeout, missing characteristics, rejected pairing, unavailable adapter or failed configuration exchange must not display success. There is no automatic reconnect or background scan.

## Reference baseline

The official [Client API, documentation version 2.8](https://meshtastic.org/docs/development/device/client-api/) identifies BLE, serial over USB and TCP (4403). This implementation uses the first two only. LifeLine LAN is a different protocol. The reviewed sources below are independent reference snapshots. They do not establish a tested device compatibility matrix.

| Reference | Verified behavior |
| --- | --- |
| [Protobuf release v2.8.3](https://github.com/meshtastic/protobufs/releases/tag/v2.8.3) and [mesh.proto](https://github.com/meshtastic/protobufs/blob/v2.8.3/meshtastic/mesh.proto) | Field numbers and wire types below. The configuration request uses want_config_id, the schema equivalent of the overview's startConfig description. |
| [Port numbers v2.8.3](https://github.com/meshtastic/protobufs/blob/v2.8.3/meshtastic/portnums.proto) | Text 1 and routing 5. Position 3, node info 4 and other application ports are outside this profile. |
| [Python BLE client 2.7.11](https://github.com/meshtastic/python/blob/2.7.11/meshtastic/ble_interface.py#L19-L24) and [write behavior](https://github.com/meshtastic/python/blob/2.7.11/meshtastic/ble_interface.py#L214-L222) | GATT identifiers and writes with response. |
| [Python serial client 2.7.11](https://github.com/meshtastic/python/blob/2.7.11/meshtastic/serial_interface.py#L63) | 115200 baud. Windows uses 8N1, exclusive access and no hardware or software flow control. |
| [Firmware beta 2.7.26.54e0d8d](https://github.com/meshtastic/firmware/releases/tag/v2.7.26.54e0d8d), [generated limits](https://github.com/meshtastic/firmware/blob/v2.7.26.54e0d8d/src/mesh/generated/meshtastic/mesh.pb.h#L807), [radio limit](https://github.com/meshtastic/firmware/blob/v2.7.26.54e0d8d/src/mesh/RadioInterface.h#L18), [router checks](https://github.com/meshtastic/firmware/blob/v2.7.26.54e0d8d/src/mesh/Router.cpp#L569-L598) | The decoded payload field has a 233-byte bound. The firmware checks encoded data plus radio headers and applicable public-key overhead against a 255-byte limit. |
| [Mesh algorithm](https://meshtastic.org/docs/overview/mesh-algo/) and [Routing](https://github.com/meshtastic/protobufs/blob/v2.8.3/meshtastic/mesh.proto#L1064-L1199) | Broadcast rebroadcast evidence differs from direct routing ACK or NAK. No routing event proves app storage, a human read or rescue dispatch. |

## Platform contract

The original Flutter MethodChannel disasterlink/mesh exposes discover, open, write, read and close. These are local bridge method names. The Dart RadioLink interface is injectable. The platform bridge owns only discovery and native I/O.

Android uses [runtime Bluetooth permissions](https://developer.android.com/develop/connectivity/bluetooth/bt-permissions), [GATT client operations](https://developer.android.com/develop/connectivity/bluetooth/ble/connect-gatt-server) and [callbacks](https://developer.android.com/reference/android/bluetooth/BluetoothGattCallback). The [official Android client repository](https://github.com/meshtastic/Meshtastic-Android) is a reference only. Request MTU 512, require a negotiated MTU of at least 512 and bound writes by MTU minus three. Subscribe before requesting configuration to avoid missed notifications. Drain FromRadio after the request and after FromNum notifications until a zero-length read. BLE values carry raw protobuf bytes.

| GATT component | UUID |
| --- | --- |
| Service | 6ba1b218-15a8-461f-9fa8-5dcae273eafd |
| ToRadio write | f75c76d2-129e-4dad-a1dd-7866124401e7 |
| FromRadio read | 2c55e69e-4993-11ed-b878-0242ac120002 |
| FromNum notify | ed9da18c-a800-4f66-a670-aa7547e34453 |

Windows enumerates COM aliases and uses [Win32 communications handles](https://learn.microsoft.com/en-us/windows/win32/devio/communications-resource-handles) with [immediate reads and bounded writes](https://learn.microsoft.com/en-us/windows/win32/api/winbase/ns-winbase-commtimeouts). Each serial record starts with 94 C3 hexadecimal, a two-byte big-endian length, then 1–512 bytes of protobuf. Debug noise is discarded. The parser retains partial records and handles multiple frames per read. The length excludes the four-byte header. No serial framing is used on BLE.

## Wire subset and application profile

Original Dart code implements a strict subset of [protobuf binary encoding](https://protobuf.dev/programming-guides/encoding/). It does not implement the full schema. Malformed lengths, invalid wire types, conflicting variants and duplicate singular fields are rejected. Unknown configuration records and unrelated applications are ignored. No raw configuration is written to SQLite.

| Message | Relevant field numbers |
| --- | --- |
| [ToRadio](https://github.com/meshtastic/protobufs/blob/v2.8.3/meshtastic/mesh.proto#L3215-L3234) | packet 1 or want_config_id 3 |
| [FromRadio](https://github.com/meshtastic/protobufs/blob/v2.8.3/meshtastic/mesh.proto#L2392-L2433) | packet 2, my_info 3, config_complete_id 7 |
| [MyNodeInfo](https://github.com/meshtastic/protobufs/blob/v2.8.3/meshtastic/mesh.proto#L2274) | my_node_num 1, uint32 |
| [MeshPacket](https://github.com/meshtastic/protobufs/blob/v2.8.3/meshtastic/mesh.proto#L1811-L1898) | from 1, to 2 and id 6 are fixed32. Channel 3 defaults to primary. Decoded data 4 and want_ack 10. |
| [Data](https://github.com/meshtastic/protobufs/blob/v2.8.3/meshtastic/mesh.proto#L1208-L1243) | portnum 1, payload 2, request_id 6 fixed32 |
| Routing | error_reason 3. Explicit zero indicates radio ACK. A nonzero value is a radio NAK. An absent reason supplies no ACK. |

The handshake requires a nonzero local node number and a matching fresh configuration token within 20 seconds. The client does not enforce a firmware version or authenticate the device. No device response certifies RF connectivity.

The opt-in adapter profile uses primary-channel direct text. Use eight lowercase hexadecimal digits for each node and the application conversation mesh.primary. A payload contains ASCII DL1, a space, a canonical 36-character UUID, another space and UTF-8 text. This original convention uses 41 bytes of a conservative 200-byte application cap, leaving 159 bytes. It is not a firmware feature. The inbound timestamp is the local ingress time with a local 24-hour expiry. Original sender timestamps and lifetime are not transmitted. Arbitrary JSON, broadcasts, plain third-party chat, other channels, attachments, SOS, group metadata, operator replies and fragmentation are unsupported. No truncation or fallback into another mode occurs.

A write result represents only interface handoff. Routing evidence is correlated to a pending packet ID, the local destination and the expected peer for up to five minutes. It remains unverified, is not persisted, and never generates a DeliveryReceipt. Unmatched, relay and locally generated negative reports are not interpreted as recipient evidence. This profile does not verify optional ACK proofs. Application delivery and reliable retries after RF loss are future work.

## Physical validation checklist

- [ ] Record board, regional configuration, firmware build, USB driver, OS and Bluetooth versions. Use dedicated test identities and an authorized test environment.
- [ ] Build Android and verify permissions denied, Bluetooth disabled, unsupported service, scan timeout, pairing, MTU negotiation, notification subscription, reconnect and process cleanup.
- [ ] On Windows verify port discovery, busy port, successful handshake, unsupported device rejection using a controlled fixture, cable removal and handle reuse.
- [ ] Verify matching token and node identity on both platforms, long configuration streams and disconnect mid-frame. Check that device secrets and other users' text are absent from logs and storage.
- [ ] Before enabling the test-only text path on controlled hardware, review device ownership, applicable radio rules, privacy and licensing. Validate short ASCII and multi-byte text in both directions between independent devices, exact byte boundaries, duplicate handling and rejection of unsupported features.
- [ ] Compare peer routing reports, absent ACK, local NAK and relay-only behavior against device logs. Confirm no application receipt or dispatch claim occurs.
- [ ] Repeat with no internet. Record observed results separately from mock evidence. Keep general hardware messaging disabled until reviewed.
