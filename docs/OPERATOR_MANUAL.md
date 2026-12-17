# Operator manual (operations centre)

The operator role turns a Windows computer into a local operations desk for exercises. It is a demonstration of how a telecom-run emergency desk could work during an outage. It is not connected to any dispatch system. Use synthetic records only.

## Before the exercise

1. Get a desk build provisioned with a public verifier and the matching private operator code. See [Installation → Operator desk builds](INSTALLATION.md#operator-desk-builds).
2. Connect the desk and all phones to the same private Wi-Fi or hotspot. Internet is not needed. Guest Wi-Fi with client isolation will block traffic.
3. Allow the app through Windows Defender Firewall on the **Private** profile only, as described in [LAN testing](LAN_TESTING.md#platform-setup).

## Unlock the desk

Settings → Demonstration role → Emergency operator → enter the provisioned code → Unlock. Access lasts 15 minutes. Switching to Citizen or restarting the app locks it again. A wrong code locks entry for three seconds.

## Host a Local Network session

1. Network → Local Network → List local addresses. Pick the private address of the Wi-Fi or Ethernet adapter in use.
2. Keep port 8750 or choose another between 1024 and 65535. Choose Start host.
3. Choose Reveal participant invite and share the address, port and invite privately with each participant, then Hide invite.
4. Join your own host as a participant with Use this host below. The desk must be a participant to receive SOS requests addressed to it.
5. Connected clients lists the IDs that joined. Stopping the host ends the session for everyone.

## Work the operations centre

Open Home. The sections are:

| Section | Use |
|---|---|
| Overview | Counts of total, active, unreviewed and resolved incidents, pending messages, connected clients and failures. All counts come from this desk's local database |
| Incoming | Table of received SOS requests with search and filters by category, urgency, status and community |
| Communication | Recent message metadata. Private chat text is not shown |
| Announcements | Send a community notice to selected participants |
| Nodes | Connected LAN clients, or virtual nodes in Simulation |
| Incident map | Shared coordinates on an offline grid |
| Audit history | Time-stamped record of stage changes, notes and acknowledgements |
| Simulator | The virtual network controls when the desk is in Simulation mode |

### Handle an incoming SOS

1. Select the row in Incoming. Review category, urgency, people affected, description and any consented location.
2. Choose Acknowledge to sender. This sends a separate return message. The citizen sees "Operator acknowledgement received · No dispatch confirmed".
3. Assign a synthetic community and add operator notes. Notes stay on this desk.
4. Move the incident through Under review, Accepted for coordination, Assistance planned, Resolved and Closed with Mark as. These stages are local records only and are not sent to the citizen.

## Simulation drills without devices

Switch Network to Simulation. The Simulator section runs a virtual citizen, relay and operations centre. Choose a scenario such as Temporary network partition, submit a simulated emergency, and use Play, Pause or Step. Disconnect relay for 8 ticks and Restore relay now show how queued messages survive an outage. Packet loss, duplicates and delay are adjustable. Nothing is transmitted by radio, and results do not predict LoRa performance.

## After the exercise

Stop the host, delete shared locations if requested, and close the app. To remove all records delete `%APPDATA%\com.example\disasterlink`. See [Privacy and disposal](SECURITY_THREAT_MODEL.md#privacy-and-disposal).
