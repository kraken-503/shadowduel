# Shadow / Duel

A compact 2D martial-arts fighting-game prototype for Android, built with Godot 4.8 and GDScript. The project includes a playable local practice mode, Android-oriented multi-touch controls, three fully pixel-art, five-layer parallax arenas, five weapon-driven fighter archetypes using bundled Sengoku Pixel Pack art, and LAN room discovery plus two-device input lockstep.

> **Build status:** this is a Godot project/source deliverable, not a tested APK. The current build environment did not contain the Godot editor or Android export templates, so I could not run Godot's parser/importer, export an APK, or measure performance on a physical phone. Open the project with Godot 4.8 Stable and complete the verification checklist before treating it as release-ready.

## Open and run

1. Install **Godot 4.8 Stable** and its matching export templates.
2. Open this folder's `project.godot` in Godot.
3. Run `Main.tscn` (F6) or press F6 from the main scene.
4. Use the **Your Fighter** selector and, for local matches, the **Practice Opponent** selector; then choose **Local Practice**. Each weapon choice selects a unique character model, native animation set and combat profile. In LAN matches, each device selects its own fighter before hosting or joining.

The project uses GDScript only. It does not require a third-party plugin, backend service, account, or cloud relay.

## Controls

### Android

- Left virtual stick: move left/right; drag up to jump; drag down to crouch.
- Guard: block and parry.
- Light / Heavy: standard strikes.
- Dash: short evasive burst with a brief invulnerability window.
- KI: stamina-cost special attack.
- PAUSE: pauses local practice; in LAN mode the pause request is synchronized with the host.
- DBG: show/hide the FPS, ping, and simulation-tick overlay.

Multi-touch + Combo Input is enabled by default in the title-screen settings and can also be toggled from the in-game pause menu. Each finger is tracked independently (up to 16 contacts), and its control contribution is OR-combined with the others. Hold one finger on movement while another presses Light, Heavy, Guard, Dash or KI; multiple action buttons can also be held together. Active virtual buttons brighten while held. Disable the setting to return to one active touch contact. Opacity and scale remain adjustable on the title screen.

**Built-in combinations:** forward + Light/Heavy performs an advancing variant; back + Heavy performs a counter-style variant; jump + attack selects a high strike; crouch + attack selects a low strike; and **Light + Heavy together triggers a weapon-specific combo strike**. The two attack edges are buffered independently, so the second tap can link during the opening eight simulation ticks of the first strike, provided it has not already landed.

### Desktop editor testing

`A` / `D` move, `W` jump, `S` crouch, `J` light, `K` heavy, `L` guard, `Space` dash, `U` special, `F3` debug overlay, `Esc` pause/resume.

## Combat implementation

- 60 Hz fixed-step simulation with integer/fixed-point world coordinates (1/16 logical pixel).
- Light, heavy, special, and Light + Heavy combo attacks have explicit startup, active, recovery, reach, damage and stamina values in `combat/frame_data.gd`.
- Nine-tick input edge buffer (150 ms at 60 Hz).
- Directional strike variants plus low/mid/high selection: forward + attack produces an advancing strike, back + heavy produces a shorter counter-style heavy; crouch + attack selects low, jump + attack selects high, otherwise the strike is mid.
- Facing-aware reach tests and vertical hurt bands in `combat/hitbox.gd`.
- Block stamina drain, chip damage, a short parry window, guard-break stun, knockback, hitstop, and camera shake.
- Best-of-three match flow (first to two round wins), 60-second round timers, synchronized pre-round introductions, intermissions, round scoring, final tiebreak and rematch flow. Round starts use optional Myinstants MP3 cues when installed, with bundled OGG fallback announcements and a standalone FIGHT cue if an MP3 is absent. Combo chains and Light + Heavy specials trigger animated HUD callouts only; combo voiceovers have been removed.
- Weapon-driven fighter archetypes: Miyamoto Musashi (katana), Hattori Hanzō (naginata), Oda Nobunaga (nodachi), Miko (dual jitte) and Onmyoji (unarmed). The title screen selects a fighter, not just a weapon: model, native animation set, weapon presentation and combat profile change together. The practice opponent has an independent fighter selection; each LAN player chooses their own archetype on their device.

Frame data is expressed in simulation ticks. It is a starting balance pass, not final competitive tuning.

## LAN multiplayer

### Topology

- Host: `ENetMultiplayerPeer.create_server()` on UDP port **28742**.
- Joiner: `ENetMultiplayerPeer.create_client()` to the host's private IPv4 address.
- Room discovery: UDP broadcast beacons on port **28741**, sent once per second.
- Manual IPv4 entry is provided when broadcast discovery is unavailable.
- A match supports one host and one joining player.

### Input-delay lockstep

This prototype uses **three ticks of input delay** rather than rollback. Each client input is encoded into a six-byte payload:

| Bytes | Field |
|---:|---|
| 0–3 | Tick index (`u32`, little-endian) |
| 4–5 | Input bitmask (`u16`, little-endian) |

The host waits until both players' input for a tick is present, advances the shared simulation, then sends a 12-byte frame packet containing tick, both input masks, and the post-step checksum. The client replays the same pair of inputs and compares checksums. Input and frame packets use reliable ENet RPC delivery; ping probes are unreliable and do not affect simulation state.

This design is appropriate for a first LAN prototype because a local network normally has low latency. It does **not** predict missing inputs or roll back state: loss/jitter can make the host wait for a missing reliable input and increase latency. Checksum mismatch is detected and displayed, but automatic snapshot resynchronization is not implemented.

### Two-device setup

1. Install the same debug APK on both Android devices.
2. Connect both devices to the same Wi-Fi network, or connect both to one device's local hotspot. Ensure the hotspot/router permits client-to-client traffic.
3. On device A, open **Host a LAN Room**. Keep the displayed host IPv4 address visible.
4. On device B, open **Join a LAN Room** and tap the discovered room.
5. If the room does not appear, enter the host IPv4 address manually. The game transport still uses UDP port 28742.
6. The host starts the match handshake once the joiner connects. Host controls Player 1; joining device controls Player 2.
7. Use the in-game `DBG` overlay to inspect FPS, ping, and simulation tick. Both devices should report matching combat outcomes and no desync warning.

There is no port forwarding requirement for a normal same-LAN match. Some Android hotspots and guest Wi-Fi networks isolate connected clients; in that case, discovery and direct connection may fail even when both devices show the same SSID. Test with a different hotspot/router or use a network that permits peer-to-peer traffic.

### Bundled Sengoku character and weapon art

The game uses local art from the user-provided **Sengoku Pixel Pack**, licensed under **CC0 1.0 Universal**. The selected weapon style now selects the fighter model as well: Musashi for katana, Hanzō for naginata, Nobunaga for Nodachi, Miko for dual jitte, and Onmyoji for unarmed. Musashi, Hanzō and Nobunaga use their original weapon-bearing animation cels; Miko and Onmyoji use the existing modular weaponless atlases.

The fighter atlases are pre-aligned to 112px-tall cells and a shared ground baseline at y=104; each model carries its own x pivot (96px for the standard models, 112px for Nobunaga’s wider action cels). `atlas_manifest.json` stores per-frame primary/offhand grip coordinates and angles for idle, walk, attack, block, cast, dash, jump, fall, hurt and death. The character and both weapon mounts use the same mirrored pivot transform. The body is drawn over the weapon grip so the hand/sleeve visually overlaps the handle.

Each fighter's simulation style value resolves through `combat/fighter_archetypes.gd` to a unique character model and animation set. Musashi, Hanzō and Nobunaga retain their source-integrated katana, naginata and Nodachi cels, so no second overlay is drawn. Miko uses two Jitte sprites attached at primary and offhand frame sockets. Onmyoji renders unarmed. The existing LAN setup and rematch handshakes already exchange the style ID, so the same character is selected on both peers without sending art or changing packet layouts. Four weapon-art families are bundled locally with four evolution stages each: uchigatana, naginata, nodachi and jitte. No character or weapon download is needed, and the art works offline from first launch.

The attachment is a lightweight sprite/socket rig, not a deforming skeletal mesh: sockets are read from metadata once per rendered animation frame, and texture resources are preloaded by autoloads. See `docs/FIGHTER_ART_PIPELINE.md` and `docs/WEAPON_ART_INTEGRATION.md` for details. The source CC0 licence is included at `assets/sengoku/LICENSE.txt`.

## Android network permissions

The Android export preset enables:

- `INTERNET` for UDP/ENet sockets.
- `ACCESS_NETWORK_STATE`.
- `CHANGE_WIFI_MULTICAST_STATE` for devices that require it to receive broadcast traffic.

Godot's `PacketPeerUDP` documentation notes that Android network traffic requires the `INTERNET` permission and that some devices require `CHANGE_WIFI_MULTICAST_STATE` for broadcast reception. Manual IP entry remains the fallback. See the official [PacketPeerUDP documentation](https://docs.godotengine.org/en/4.8/classes/class_packetpeerudp.html).

## Android export

The included `export_presets.cfg` contains an Android preset configured for ARM64, landscape orientation through project settings, immersive mode, and the LAN permissions.

1. Open the project in Godot 4.8 Stable.
2. Install the matching export templates when prompted.
3. In Godot 4.8, use **Project → Setup Android Build…** or the link in the Android export preset to let the editor configure Java and the Android SDK. Godot 4.8 added automatic Android/Java SDK setup on Windows, macOS, and Linux.
4. Open **Project → Export → Android** and confirm that the preset's ARM64 architecture and network permissions are enabled.
5. Export a debug APK to `build/ShadowDuel.apk`.
6. Install to both devices with Android Studio/ADB or transfer the APK to each device.

For manual setup, the Godot 4.8 Android export guide recommends OpenJDK 17 and documents the Android SDK packages required by the matching release. See [Exporting for Android — Godot 4.8](https://docs.godotengine.org/en/4.8/tutorials/export/exporting_for_android.html).

For a Play Store release, create and protect a release keystore, export an AAB as required by the store, and replace the example package ID `com.example.shadowduel` with the final application ID.

## Project layout

```text
ShadowDuel/
├── project.godot
├── Main.tscn
├── export_presets.cfg
├── combat/
│   ├── combat_sim.gd       # fixed-step match state machine
│   ├── fighter_archetypes.gd # weapon-style ID -> fighter model, animations and identity
│   ├── frame_data.gd       # attack startup/active/recovery and weapon stats
│   ├── hitbox.gd           # facing-aware reach and vertical hurt bands
│   └── input_buffer.gd     # independent 9-tick input edge buffers
├── net/
│   ├── lan_session.gd      # UDP discovery, ENet host/join, compact frame transport
│   └── tick_ring_buffer.gd # fixed-capacity tick slots for input/frame sync
├── art_audio/
│   ├── arena_view.gd       # arena background and parallax/foreground layers
│   ├── fighter_view.gd     # weapon-driven fighter swaps and modular equipment sockets
│   ├── fighter_asset_loader.gd # local SpriteFrames from normalized Sengoku atlases
│   ├── weapon_asset_loader.gd  # local weapon textures and grip metadata
│   └── vfx_pool.gd         # fixed-capacity pooled sparks and dust
├── ui/
│   ├── main.gd             # title/lobby/match orchestration and RPC handshake
│   ├── hud_overlay.gd      # health, stamina, three-round score, announcer and combo callouts
│   └── touch_controls.gd   # independent multi-touch contacts and button chord aggregation
├── assets/
│   ├── backgrounds/pixel/ # three 5-layer pixel-art stages (nearest filtered)
│   ├── sengoku/            # CC0 modular fighter atlases, weapon art, grip/socket manifest
│   └── audio/              # OGG ambience/combat SFX; optional Myinstants round-start MP3s
├── docs/
│   ├── LAN_PROTOCOL.md
│   ├── WEAPON_ART_INTEGRATION.md
│   ├── FIGHTER_ARCHETYPES.md
│   ├── PERFORMANCE_CHECKLIST.md
│   └── ROUND_AND_COMBO_PRESENTATION.md
└── tests/
    ├── combat_smoke.gd
    ├── weapon_loadout_smoke.gd
    ├── sengoku_fighter_asset_smoke.gd
    ├── sengoku_fighter_setup_smoke.gd
    ├── sengoku_weapon_asset_smoke.gd
    ├── multitouch_combo_smoke.gd
    └── round_combo_smoke.gd
```

## Visual and audio pipeline

The five-fighter roster is selected by weapon style: Musashi (katana), Hanzō (naginata), Nobunaga (Nodachi), Miko (dual Jitte) and Onmyoji (unarmed). Each uses a distinct model and its own animation frames. Musashi, Hanzō and Nobunaga retain their native weapons in the animation cels. Miko's Jitte use two frame-authored sockets, while Onmyoji has no weapon sprite. All atlases use normalized 112px-high frames with a shared ground line and per-model x pivot, and their visible height is scaled to approximately 208px in the 720px arena. The 16-joint procedural rig remains as a fallback if a local atlas is missing; it uses anatomically tapered Bezier contours and smooth presentation interpolation. Combat and LAN state are presentation-independent. The 48-slot VFX pool reuses particle storage. See `docs/FIGHTER_ART_PIPELINE.md` and `docs/WEAPON_ART_INTEGRATION.md` for details. All three arenas now use five local pixel-art layers (sky, far, mid, near and floor) composed from the supplied Sengoku Pixel Pack: Moonlit Dojo, Mist Bridge and Lantern Temple. Each layer is stored at 640×360 (floor 640×68) and drawn 2× using nearest-neighbour filtering. See `assets/backgrounds/pixel/README.md` for the source manifest and layout.

Audio is stored as short OGG Vorbis files for ambience and combat SFX. The weapon-clash event now uses an original metallic OGG fallback; when `assets/audio/myinstants/weapon_clash.mp3` is installed locally, it takes priority. The old `parry.ogg` clash asset has been removed. Optional Myinstants MP3 round-start cues continue to load from `assets/audio/myinstants/` when installed; otherwise bundled OGG round/fight fallbacks play. Combo callouts are visual-only and have no voice playback. See `assets/audio/myinstants/README.md` for the selected clash listing and its redistribution limitations.

## Performance targets and current limits

The project is designed around a 60 Hz simulation, a 2D compatibility renderer, five visible pixel-art background sprites per stage, five local fighter atlases, small local weapon textures, a procedural fallback, a 48-particle cap, compressed audio, and no full-screen post-processing. The three stages use 15 compressed source PNGs (about 11 MiB of decoded RGBA textures if all are resident), with only five background draw layers visible at once. Packet buffers and tick rings are allocated once and reused in the gameplay loop.

**A locked 60 FPS, low thermal load, final APK size, and memory ceiling have not been verified.** GDScript RPC serialization still has engine-managed overhead; strict near-zero allocation under network send/receive would require profiling and potentially moving packet transport into a native GDExtension. Use the profiling checklist before making device-performance claims.

## Weapon selector and asset smoke tests

After opening the project in Godot, run `godot --headless --path . -s res://tests/fighter_archetype_smoke.gd` to check the one-to-one weapon-to-character roster and menu previews. Run `godot --headless --path . -s res://tests/sengoku_fighter_asset_smoke.gd` to check all five fighter atlases and animation ranges, including sockets for the modular Miko/Onmyoji models. Run `godot --headless --path . -s res://tests/sengoku_weapon_asset_smoke.gd` to check the bundled weapon art and grip metadata. Run `godot --headless --path . -s res://tests/sengoku_fighter_setup_smoke.gd` to check that changing the style changes each player's character model. Run `godot --headless --path . -s res://tests/weapon_visual_attachment_smoke.gd` to check native-weapon integration, unarmed rendering and Miko's dual-Jitte socket alignment in both facing directions. Run `godot --headless --path . -s res://tests/weapon_loadout_smoke.gd` to check weapon IDs and combat frame-data values. Run `godot --headless --path . -s res://tests/multitouch_combo_smoke.gd` to verify simultaneous touch contacts, movement-plus-attack aggregation and combo input.


## Three-round match flow

Every match is best-of-three: the first player to win two rounds wins the match, so a 2–0 match ends after Round 2. Round 3 is played only when the score is 1–1 after two rounds. Each round begins with a deterministic 2.5-second lockstep introduction: a local Myinstants round-start MP3 plays at the opening tick when installed; the bundled OGG round announcement and a separate “Fight!” fallback play when that MP3 is absent. The FIGHT! banner remains visible briefly during active play. Inputs are sampled normally but the simulation ignores them until the intro finishes. Each round uses its own health/stamina reset and a 60-second timer. Round wins are scored; equal-health timeouts are round draws. If neither player reaches two wins in the first two rounds, Round 3 decides the set. If round wins remain tied after Round 3 (for example, a drawn decider), aggregate remaining health across the rounds played is the tiebreak; an exact tie is a draw.

Clean hits chain into a combo while the next hit lands within two seconds. Two or more hits show a timed, outlined combo banner; the existing Light + Heavy combo strike has its own “SPECIAL COMBO!” banner. These counters, countdowns and match tiebreak values are integer simulation state and are included in the state checksum, so both LAN peers render the same events without expanding the network packet format. Combo callouts have no voiceovers. Myinstants sound sources, manual download steps and rights information are documented in `assets/audio/myinstants/README.md`.

Run the round/combo state and pixel-background smoke tests with:

```bash
godot --headless --path . --script res://tests/round_combo_smoke.gd
godot --headless --path . --script res://tests/round_audio_smoke.gd
godot --headless --path . --script res://tests/pixel_background_smoke.gd
```

`round_audio_smoke.gd` checks that combo voice playback has been removed, that the round MP3 paths are wired into the presentation layer, and that any locally installed MP3s import as `AudioStreamMP3`. The Myinstants MP3 files are not bundled in this archive; see `assets/audio/myinstants/README.md` for the exact source links and filenames.

