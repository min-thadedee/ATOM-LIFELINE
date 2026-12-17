# LifeLine 0.1.0 release folder

Experimental offline communication prototype for Android and Windows. Not a certified emergency service. Synthetic exercises only.

Artifacts in this folder are generated and are not committed to Git. Recreate them from the repository root:

```powershell
.\tool\package_release.ps1
```

| Artifact | Status in the 2026-12-17 package |
|---|---|
| Windows x64 zip (citizen build, operator desk locked) | Built and checksummed |
| Windows x64 operator desk zip | Build on demand with `-OperatorVerifier <public verifier>` |
| Android APK (citizen build, debug-signed) | Built and checksummed. Not yet installed on a phone |
| `docs/` | Installation, user and operator manuals, demo script, architecture, test report, limitations, licences, SBOM, IP and security documents |

Start with `docs/INSTALLATION.md`. For the stage demo use `docs/DEMO_SCRIPT.md`.

What is real, simulated and unverified:

| Capability | Status |
|---|---|
| Local Network messaging and SOS over Wi-Fi or hotspot | Implemented. Verified over Windows loopback TCP and TLS. Android and two physical devices unverified |
| Three-node LoRa network | Simulation only. No radio transmission |
| Meshtastic hardware | Connection boundary only. Never tested with a radio. App messages are not sent over radio |
| Emergency dispatch | Not provided. Acknowledgements mean app storage or an operator reply, never rescue |
