# Virtual network exercise

Choose **Network → Simulation → Open simulation dashboard**. On a phone, Network is under More. This switches off LAN participation and stops any local host. The fixed Simulation Mode banner identifies simulated records on every application page. No data is emitted over a radio or LAN by the simulator.

## Demonstrate store and forward

1. Choose Flood and pause playback. Submit a simulated emergency. The app stores a synthetic SOS locally and places it in the citizen terminal queue.
2. Select Step. With the default settings the packet reaches the community relay on tick 1. Turn that node offline. Additional ticks leave the message in its queue.
3. Restore the relay. The next tick delivers the packet to the emergency operations center and creates a simulated incident. The acknowledgement starts its own return journey. Two more successful hops complete the exchange.
4. View Simulation history and Incidents. A received message can still be waiting for its acknowledgement. Reset run ends pending demonstration messages, closes simulated incidents and clears the run display. History is retained. No LAN records change.
5. For an automatic outage demo select Temporary network partition, submit an emergency and choose Play. The relay returns at tick 8. The eight-tick disconnect button can also interrupt a running exercise.

## Scenario defaults

| Exercise | Synthetic conditions |
| --- | --- |
| Flood | One tick per edge, no loss or duplicates |
| Earthquake | Two ticks on the citizen edge and a 50% duplicate chance on that edge |
| Severe storm | 35% and 25% loss on the first and second edges, with three ticks on the second edge |
| Temporary network partition | Relay initially offline, scheduled to return at tick 8 |

The three node IDs are citizen, relay and eoc. Each has its own queue. Toggle node availability or expand Configure simulation to change battery levels, enable or disable links, set link delays (1–10 ticks), choose loss and duplication percentages, and set the lifetime of new packets (1–120 ticks). Zero battery disables a node. Battery is an input and does not model consumption.

## Timing and reproducibility

The graph advances in discrete steps. Play schedules approximately one tick per second while work is pending. Step pauses and advances once. A packet traverses at most one edge per tick. Breadth-first routing uses available nodes and enabled undirected links. An incomplete path holds the packet at its current node. Each hop is attempted at most three times after loss. Duplicate copies are suppressed at that hop. Return acknowledgements are subject to the same link rules. If the return fails, the recipient receipt remains valid.

The initial random seed is 42. Choose a seed from 1 to 100 and restart to repeat an exercise. Use Step, the same app build, the same configuration and the same sequence of submissions and changes. Event ordering and random decisions repeat. UUIDs and UTC audit times intentionally differ. A virtual deadline wins at its boundary. A separate 24-hour UTC application limit still applies to submissions from the dashboard.

## Scope and persistence

The event log displays the latest 40 events and the outcome list the latest 10 messages in this run. SQLite retains messages, receipts and incidents by mode. Playback pauses when the adapter disconnects. Returning to Simulation in the same process preserves the graph. After process restart, pending undelivered records can start again from the source with their original UUID and scenario defaults. Per-hop progress, custom settings, random generator state, return packets and run logs are memory-only. Reset marks unfinished outgoing records failed, preserving existing received and acknowledged states.

This is an abstract graph exercise. Delays, battery readings, loss rates and scenario choices are fictional. There is no RF propagation, geography, measured LoRa performance, range, capacity, spectrum or coverage model. An acknowledgement is a simulated application event. It does not indicate contact with responders or a dispatch.
