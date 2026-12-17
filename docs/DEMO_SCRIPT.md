# Three-minute hackathon demonstration

Two presenters: **A** drives the Windows operator desk on the projector, **B** holds an Android phone (or a second Windows laptop running the citizen build). All data is synthetic. Rehearse twice; the timings assume both devices are already on the same private Wi-Fi with internet unplugged.

## Setup checklist (before going on stage)

- [ ] Desk build provisioned with the public verifier; private operator code ready on paper, not on screen.
- [ ] Router WAN cable unplugged and mobile data off on the phone. Show this in the first 10 seconds.
- [ ] Desk unlocked as Emergency operator, host started, desk joined as participant `eoc-desk`.
- [ ] Phone joined as `alpha` in Local Network. Status shows Connected.
- [ ] Desk app language English; phone app language Myanmar (to show localization).
- [ ] Backup: if Wi-Fi fails, run the whole story in Simulation mode on the desk (start from the 1:50 row). Say so openly.

## Script

| Time | Who | Action | Say |
|---|---|---|---|
| 0:00 | A | Show the unplugged router and phone in airplane mode with Wi-Fi on | "Towers and internet are down after a flood. These two devices only share a local Wi-Fi hotspot." |
| 0:15 | A | Desk Home: Overview counts at zero, Network shows Local Network · Connected | "This is a telecom operations desk running LifeLine on a laptop. Every number here comes from its local database." |
| 0:30 | B | Phone: red SOS button → recipient `eoc-desk`, Flood emergency, Urgent, 4 people, "Water at roof level, synthetic drill". Synthetic demo point, tick consent, Review, Submit | "A citizen sends an SOS in Myanmar. Location is shared only after explicit consent." |
| 1:00 | B | Show status moving from Queued to Recipient app acknowledged | "This tick means the desk's app stored the request. We never show 'delivered' until the other device confirms it." |
| 1:10 | A | Incoming row appears. Select it, show category, people count, map location | "The desk sees it immediately, with the coordinates on an offline map. No map tiles, no cloud." |
| 1:30 | A | Acknowledge to sender, then Mark as Under review | "The operator acknowledges. That is a separate return message." |
| 1:40 | B | Show "Operator acknowledgement received · No dispatch confirmed" | "The citizen knows a person saw it. We are careful not to promise rescue." |
| 1:50 | A | Network → Simulation → Simulator: Temporary network partition, Submit simulated emergency, Play. Switching mode stops the LAN host, which is expected at this point | "For areas beyond Wi-Fi range, the design uses LoRa radios. Today we have no radios, so this is a clearly labelled simulation of a three-node relay." |
| 2:15 | A | Relay goes down, message waits at Queued · no path, relay restores at tick 8, acknowledgement returns | "When the relay fails, messages wait instead of being lost, then complete when it comes back." |
| 2:35 | A | Network → Hardware shows Hardware Not Connected | "The Meshtastic hardware boundary is built and tested with protocol fixtures, but it stays unverified until we test real radios." |
| 2:45 | A | Network → Local Network, then Home Overview with updated counts | "Built for telecom ownership: original software separated from open-source and future firmware. Next step is field trials with real LoRa hardware." |
| 3:00 | | End | |

## Honesty rules for Q&A

- Local Network is real Wi-Fi traffic, not LoRa.
- Simulation is virtual and transmits nothing.
- Hardware mode has never been tested with a physical radio.
- No emergency service is contacted. This is a prototype for exercises.
- The Android build has not yet been verified on a device if the APK was not produced on the packaging machine.
