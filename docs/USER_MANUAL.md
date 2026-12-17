# User manual (citizen role)

LifeLine helps people exchange messages and test SOS requests when phone towers and internet are down. This version is an experimental prototype. It does not contact police, fire, ambulance or any rescue service. Use made-up names, places and messages only.

## The screen

- **Windows:** a navy sidebar on the left. Narrow windows collapse it to icons.
- **Android:** a bar at the bottom with Home, Messages, SOS, Incidents and More. More holds Offline map, Network and Settings.
- **Red** always means an emergency action. A yellow bar at the top means Simulation mode: nothing is transmitted.

## Choose a language

Settings → Language → English or မြန်မာ. The choice is saved on the device. Messages and IDs that people typed are shown as written.

## Choose how to communicate

Open Network and pick one mode. The app always shows which one is active.

| Mode | What actually happens |
|---|---|
| Local Network | Real messages over Wi-Fi or a phone hotspot to a host computer. No internet needed. Development grade security (TLS to the host) |
| Simulation | A virtual three-node network (citizen, relay, operations centre) inside the app. Nothing leaves the device. Use it to practise |
| Hardware | Checks whether a Meshtastic radio is reachable. It does not send app messages over radio. No LoRa transmission happens in this version |

### Join a Local Network session

1. The exercise lead starts a host on a Windows computer and tells you its address, port and invite privately.
2. Network → Local Network. Enter the host address, port, your test ID (for example `alpha`) and the invite. Choose Connect.
3. The status line shows Connected with your ID. If it shows Disconnected • Retrying, the app is trying again on its own.

## Send a message

1. Messages → New conversation. Pick one recipient for a direct chat, several for a group, or Community announcement for a one-way notice.
2. Type the message and choose Send.
3. Watch the status under each message:

| Status | Meaning |
|---|---|
| Saved locally / Queued | Stored on this device, waiting for a connection |
| Sent to transport | Handed to the network. Not yet confirmed |
| Recipient received | The other device stored it |
| Recipient app acknowledged | The other app confirmed storage. A person may not have read it |
| Failed / Expired | Not delivered. Open Outbox to retry |

Messages wait in the queue while you are offline and go out when you reconnect, until they expire (24 hours by default).

## Send a test SOS

1. Tap the red Emergency SOS button.
2. Pick a category (flood, earthquake, medical and others), urgency and a short made-up description. People affected is optional.
3. Location is optional. You can type coordinates, use Synthetic demo point, or read the device location once. Nothing is shared until you tick the consent box.
4. Choose Review test SOS, check everything, then Submit test SOS.
5. Incidents shows two separate things: whether the request was delivered, and whether an operator acknowledged it. An acknowledgement does not mean help is coming.

## Offline map

Offline map shows the locations you shared, plotted on a coordinate grid. No map data is downloaded. Delete location removes stored coordinates from that message on this device. It cannot pull back copies other people already received.

## Settings

- **Larger text** makes text 20% bigger.
- **Terms of use** and **Privacy notice** explain what the prototype stores and shares.
- **Reset preferences** returns to Citizen, Local Network and standard text size. Your language stays.

## Privacy in short

Everything is stored in a local database on your device without encryption. It only leaves the device when you send to someone in a Local Network session. There are no accounts, cloud services, analytics or ads. Location is never collected in the background.
