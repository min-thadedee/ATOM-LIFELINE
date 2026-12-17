# Phase 11 private LAN verification

Development only. [Provision and unlock the Windows operator](SECURITY_THREAT_MODEL.md#provision-an-isolated-exercise) before hosting. TLS protects each hop. The host can read all traffic. Verify the invitation and ID privately. Use fictional messages and a trusted isolated network. Do not expose or forward the port to the internet. This is not an emergency service.

## Platform setup

- Windows runs the optional TCP host. Select the private IPv4 address for the intended Wi-Fi or Ethernet adapter. Only that address is bound. Use 127.0.0.1 solely for same-computer clients. Numeric private endpoints avoid cloud discovery, DNS and proxy servers. Ports 1024–65535 are accepted, with 8750 as the default.
- Android and Windows can join manually. The Flutter 3.50.3 project currently targets Android API 36 and declares INTERNET in the main manifest for sockets. No location permission, Wi-Fi scanning or multicast is needed. When increasing targetSdk to 37 or later, add the ACCESS_LOCAL_NETWORK declaration and runtime permission flow before shipping. See [Android local network permission](https://developer.android.com/privacy-and-security/local-network-permission).
- Keep Windows Defender Firewall on. If inbound LAN connections are blocked, use Windows Defender Firewall with Advanced Security on the host. Add a temporary custom inbound allow rule for the exact disasterlink.exe path, TCP, selected local port, selected local IPv4 address, authorized client IPs or LocalSubnet, and **Private** profile only. Do not enable public profiles. Remove the temporary rule after testing. See [Microsoft firewall rule options](https://learn.microsoft.com/en-us/powershell/module/netsecurity/new-netfirewallrule). No firewall rule is changed by the app.
- Devices need routed access to each other. Guest Wi-Fi or hotspot client isolation may prevent this. Build and install the apps before removing internet access. Keep the apps foregrounded and device clocks reasonably synchronized.

## Manual acceptance checklist — pending physical verification

1. Launch the Windows build. Open Network → Local Network → List local addresses. Select the intended private LAN interface, set the listen port and choose Start host. Share the IP, port and invite privately. The host itself is a relay.
2. On Android open More → Network → Local Network. Enter the numeric host address, port, fictional ID `alpha` and invite. Connect. Check the status and host list.
3. Connect a second participant `bravo` on another device. Use a separate citizen profile for chat. The host desk has a restricted operations view. Check both IDs on the host. Avoid multiple desktop windows sharing the same app data directory.
4. On alpha open Messages → New conversation, select bravo, type synthetic text and choose Send. Check the unread badge before opening the thread. Reply from bravo using Write message. Verify the text, sender and recipient in both histories.
5. Confirm Recipient app acknowledged on the sender. This means the destination application confirmed storage. It says nothing about a person reading the message.
6. Disconnect bravo, leaving the host running. Confirm removal from the host list. Queue one message on bravo and another addressed to bravo on alpha. Neither should be confirmed while offline.
7. Reconnect bravo with the same ID and invite. Check delivery of both pending messages and a single history entry per UUID. Briefly interrupt client Wi-Fi and restore it during the retry window. Check automatic reconnection and queue recovery. After retries are exhausted, reconnect manually.
8. Repeat with the router WAN disconnected and cellular data disabled while Wi-Fi stays connected. Verify two-way delivery without external connectivity. Stop the Windows host and verify both clients disconnect. A new host session uses a new invite and cannot dispatch the old session's messages.

## Automated Windows loopback checks

Run `flutter test test/lan_test.dart -r expanded`. These tests use an actual local TCP listener, independent client sockets, engines and isolated SQLite databases in one test process. They never bind an external interface. This does not verify an APK, separate native processes, Wi-Fi routing, firewall behavior or a physical internet outage.

## Test SOS with synthetic identities

Join the Windows host locally as bravo using Use this host below for this separate SOS test. With both endpoints and host upgraded, disconnect alpha after joining. From alpha submit a fictional flood exercise to bravo with no location. Check Submitted and Queued. Rejoin alpha with the same host invite and ID. Keep bravo unlocked. Check that bravo has one incoming request and that alpha shows recipient acknowledgement separately from coordination. On bravo advance the incident through closure. Verify its local history and confirm alpha does not report those local decisions. Repeat with consented fictional directions. Never use real incident details.

## Operations center acceptance

1. Use the Phase 11 protocol on both devices. In Windows Settings select Emergency operator. Start the private host, then use the host participant form to join as desk. On Android join as citizen. Verify the client roster. Use fictional records only.
2. Send an Android SOS to desk. Check Incoming on Windows. Match the incident ID and severity, then filter by category and urgency. Confirm that automatic storage acknowledgement on the phone has no operator acknowledgement yet.
3. Disconnect the phone and choose Acknowledge to sender on Windows. Verify the separate return message is queued. Reconnect the phone to the original room. Verify the operator acknowledgement in Android Incidents and recipient application acknowledgement for the return on Windows. Neither proves dispatch.
4. Add a local note, synthetic community and status change. Inspect Audit history. Check that the phone does not receive operator notes. Use a private chat fixture to check that Windows Communication shows metadata only.
5. Repeat with consented fictional coordinates and check Incident map. Close and reopen both applications after delivery to verify both records locally. Host restart creates a new room. Repeat with WAN disconnected and cellular disabled. Physical acceptance remains pending.

For Phase 9 repeat the SOS test with Synthetic demo point. Compare the source label and coordinates on Windows with Android's preview. Use Incident map with WAN disabled and no layer, then with a locally provisioned [exercise layer](OFFLINE_MAPS.md). Verify deletion on Windows clears only the receiving device's local structured fields.
