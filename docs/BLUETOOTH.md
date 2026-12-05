# Local wireless duels (Android, Nearby Connections)

Two phones, one match, no internet and no pairing: the "Nearby" opponent in the quick-battle
lobby uses **Google Nearby Connections** to find the other phone and open a direct
Bluetooth/Wi-Fi link. The first prototype used Bluetooth Classic (RFCOMM); it was replaced because
Android discoverability, OEM Bluetooth quirks and pairing made it unreliable. The gameplay layer
(`net.lua`, `net_battle.lua`) did not change.

## Why Nearby Connections

- Finds and connects phones automatically; no discoverable mode, no pairing, no manual address.
- Works fully offline; it uses Bluetooth and/or Wi-Fi under the hood.
- Connection is encrypted by the SDK.
- The project already ships Google Play Services (AppLovin, Firebase), so the extra dependency is
  small.

Limitation: devices without Google Play Services (some Huawei/Xiaomi builds without GMS) cannot use
it. For those, a BLE/Wi-Fi fallback would be needed.

## Files

```
potato_bluetooth/                         native extension (folder name kept from the prototype)
  ext.manifest                            name: PotatoBluetooth
  src/bluetooth.cpp                       JNI bridge, exposes the Lua module "potato_bluetooth"
  src/java/.../BluetoothBridge.java       Nearby advertising/discovery/connection/payloads
  manifests/android/AndroidManifest.xml   Bluetooth + nearby Wi-Fi permissions
  manifests/android/build.gradle          play-services-nearby dependency
  manifests/android/potato_bluetooth.keep R8 keep rules

lua_modules/bluetooth.lua                 safe wrapper: no-op on non-Android platforms
lua_modules/net.lua                       session: advertise/discover, handshake, JSON packets
lua_modules/net_battle.lua                gameplay glue: turns, shots, moves, snapshots
gui/main_menu/menu_lobby.lua              third opponent option + Create/Join buttons
gui/main_menu/menu_net.lua                nearby device discovery window
```

## How the match works

```
host lobby: [Create game]
  -> Nearby.startAdvertising(localName, SERVICE_ID, P2P_POINT_TO_POINT)
guest: [Join] -> Nearby.startDiscovery(SERVICE_ID)
  -> discovery lists endpoints as "Pixel 7 4821"
  -> tap -> Nearby.requestConnection(guestName, endpointId)
both sides -> onConnectionInitiated -> acceptConnection
both sides -> onConnectionResult(success) -> "connected"

connected (both sides):
  hello                       (name / role)
  host -> start {config, seed}
  guest -> ready
  host -> go                  (both sides leave the intro when net.go is true)

in match:
  host -> turn {n, team, unit, wind, units[]}   at every turn start
  both -> shot {weapon, origin, velocity, owner, target}
  both -> move {id, x, y, facing}               10 Hz while the local unit walks
  host -> end {winner}                          at match end
```

Authority model:

- The **host** owns the turn order, the wind and the winner.
- Both phones simulate the same shot from the same launch parameters.
- The **host sends a snapshot** of positions/HP at every turn start. The guest applies it before
  beginning the turn, so small divergences never accumulate across turns.
- `world_events` (airship, airdrop) is disabled during net matches because it would roll random
  events independently on both phones.

Match setup is symmetric:

- The host's lobby settings (fighter count, hats, biome, terrain) are sent to the guest.
- The seed is shared, so terrain generation and spawn slots are identical on both phones.
- Profile meta bonuses (extra HP, bonus starting weapons) are disabled for the duel; PvP is
  `opponent_type = "human"` and uses the quick-battle loadout.

## Building

1. Make sure the extension folder is at the project root. The `build.gradle` inside it adds
   `com.google.android.gms:play-services-nearby:19.3.0`.
2. Open the project in Defold and run **Project > Build** or bundle for Android. The Extender
   compiles the C++/Java parts and resolves the Nearby dependency.
3. Bundle `arm64-android` / `universal-android` and install the APK on both phones.

The extension compiles to stubs on non-Android platforms, so desktop and HTML5 builds keep working.

## Testing on two devices

1. Install the same build on both phones and keep them within a few metres.
2. Grant the "Nearby devices" permission when asked (one dialog covers Bluetooth + Wi-Fi).
3. Phone A: **Quick battle > Nearby > Create game**. The lobby shows
   `Waiting for a player... Phone: <model> <number>`.
4. Phone B: **Quick battle > Nearby > Join**. The host's phone appears in the list under the same
   name; tap it.
5. Both phones load the same arena; the intro waits until both are ready.

If the list is empty:

- The host must have pressed **Create game** (that starts advertising).
- Both phones must have the "Nearby devices" permission granted.
- Google Play Services must be installed and up to date.
- Try turning Wi-Fi on (Nearby uses it as well as Bluetooth) and keep the phones close.

Debug logs:

```
adb logcat -s Defold PotatoNearby
```

## Current limitations / next steps

- **Android with Google Play Services only.** No GMS, no Nearby.
- **Two players, one match.** The protocol is host/guest; more players need a host that relays
  between guests.
- **Terrain divergence.** Direct shots match on both phones, but weapons with random sub-projectiles
  (clusters, napalm) can carve slightly different terrain. HP/positions are corrected every turn;
  craters are not synced yet. A future step is to log crater events on the host and replay them on
  the guest.
- **No reconnect.** A link loss returns both players to the main menu; the host's "bye" packet is
  sent when leaving through the pause menu.
- **No authentication.** The host accepts the first guest that connects; Nearby encrypts the link,
  but there is no identity check. Fine for a casual duel, not for ranked play.
- **Rewards.** Both sides run the normal quick-PvP result flow, shown from the local perspective.
  If PvP rewards should be granted only once (or only to the winner), gate `match_results.build` on
  `game_state.net.is_host`.
