# Location and offline layers

## Exercise workflow

Open Emergency SOS. A location is never required. Use Synthetic demo point for demonstrations. For manual entry provide both coordinates in decimal degrees, directions alone, or both. Simulation offers manual and synthetic input only. Local Network also offers Current device location and Last-known location. Neither opening the page nor loading a map requests permission. A lookup uses one system request. Cancel lookup discards the result. It cannot close an OS prompt already displayed.

Read the source, local measurement time and horizontal accuracy when available. A device fix can come from GPS or another platform source. A reading older than two minutes, future-dated or explicitly retrieved from cache is presented as last-known. Mock readings reported by the platform are marked synthetic. The source is reported by the sender and cannot be independently verified. Permissions can be denied and services or cache may be unavailable. Manual input and submission without a position remain available.

Review the named recipient before checking consent. Changes to the recipient, coordinates, source or directions reset consent. Review test SOS displays the outgoing location. Cancel or clear it to omit the fields. A device reading is not saved unless the form is submitted. Chat retains its manual coordinate preview and separate consent.

Citizen Offline map shows this device's outgoing SOS locations. Operator Incident map shows received LAN cases or virtual exercise records. Choose category or status and select a row or marker. Directions without coordinates appear only in the list and details. No geocoder is contacted.

## Optional vector file

The application reads `offline.geojson` in the application support directory beside `disasterlink.sqlite`. Provision a licensed file locally before launch. The directory is resolved by path_provider and can be private to the application on Android. There is no public tile server, remote URL resolver or automatic download. Without a readable file the map plots authorized points on a north-up coordinate grid.

Use a UTF-8 FeatureCollection with a top-level attribution string (1–500 characters), LineString features for reference lines and Point features with unique properties.name strings (1–60 characters) for community labels. Use [RFC 7946](https://www.rfc-editor.org/rfc/rfc7946) longitude then latitude in decimal degrees. Only two-dimensional points are supported. Limits are 1 MiB, 12,000 coordinate pairs and 100 communities. Invalid data rejects the entire layer. Attribution is displayed as plain text and is not a license check. Use public reference features only. Both roles can see this file.

The following original fictional exercise layer is suitable for testing near Synthetic demo point. It has no geographical significance.

```json
{
  "type": "FeatureCollection",
  "attribution": "LifeLine synthetic exercise · fictional reference only",
  "features": [
    {"type":"Feature","properties":{"name":"Demo community"},"geometry":{"type":"Point","coordinates":[45.679,12.346]}},
    {"type":"Feature","properties":{},"geometry":{"type":"LineString","coordinates":[[45.676,12.344],[45.677,12.345],[45.679,12.346]]}}
  ]
}
```

## Licensing

No provider map or tiles are bundled. The [OSMF tile policy](https://operations.osmfoundation.org/policies/tiles/) prohibits bulk downloads and offline use of the standard public tile service. OpenStreetMap data has separate [copyright, attribution and ODbL obligations](https://www.openstreetmap.org/copyright). Use only data with permission for offline use and distribution. Supply the required credit and license information. Do not deploy a layer if its terms cannot be met in this interface.

## Privacy and removal

Use fictional records for all test exchanges. Storage remains unencrypted. TLS terminates at the host. Delete local location removes the structured coordinates, accuracy, measurement time and directions from the selected stored message. For outgoing groups this covers its local recipient copies. Pending sends are removed from the local queue. An already started transmission may complete. Removed records cannot be retried. The action preserves message text, incident history and delivery evidence. It cannot remove recipients' copies, free text, OS location history, database remnants or backups. Remove an optional layer separately by removing its file while the app is closed. Operator grants require local provisioning.

## Remaining device checks

Verify permission denial, approximate access, disabled services and cache availability on an Android emulator with a synthetic position. On Windows verify service availability and denial using system privacy settings. Do not send real device coordinates in prototype tests. Use the [LAN exercise](LAN_TESTING.md) with synthetic coordinates, disconnect WAN and verify the receiver can select the incident offline both with and without the example layer. Delete locally and restart to confirm removal.
