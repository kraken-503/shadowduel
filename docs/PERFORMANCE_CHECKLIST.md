# Android profiling and release checklist

Do not declare the 60 FPS target achieved until these checks pass on real hardware. Test at least one mid-range and one low-end Android device, with the same release-mode build intended for users.

## Frame pacing and rendering

- [ ] Run a 10-minute match at 60 Hz with both fighters attacking, dashing, and triggering VFX.
- [ ] Confirm both bundled Sengoku atlases and local weapon PNGs load on a clean install with airplane mode enabled; there should be no art download requests.
- [ ] Confirm each character atlas is downsampled to a maximum 192×192 frame before GPU upload and that both `AnimatedSprite2D` nodes share their respective atlas textures across all animation frames.
- [ ] Confirm the simulation tick remains at 60 updates per second.
- [ ] Profile frame-time percentiles; target a stable frame budget under **16.67 ms** rather than relying only on average FPS.
- [ ] Check for spikes when the result panel appears, when arenas change, and when LAN packets arrive.
- [ ] Inspect Godot's Rendering monitors and Android GPU tools for 2D draw calls, texture switches, and overdraw.
- [ ] Confirm the particle pool never exceeds 48 active entries and does not create new nodes during combat.
- [ ] Test all three pixel-art arenas (Moonlit Dojo, Mist Bridge, Lantern Temple) for nearest-neighbour crispness, floor/foot alignment, and parallax edge coverage.
- [ ] Confirm exactly five background Sprite2D layers are visible per stage and that switching stages does not create duplicate roots or sprites.
- [ ] Profile the decoded texture memory of the 15 background images on a low-memory Android device; current 640×360 layer dimensions imply approximately 11 MiB RGBA if all are resident.
- [ ] Confirm the enlarged fighter silhouettes remain within the arena floor/camera bounds on common Android aspect ratios.
- [ ] Test the local weapon selector and confirm the selected uchigatana, naginata, dual jitte or unarmed state changes both the combat properties and the separate in-match weapon sprites. Verify hand alignment while idle, walking, attacking, blocking, jumping, dashing and taking damage.

## CPU, allocations, and memory

- [ ] Profile `_physics_process`, combat stepping, sprite animation updates, UDP receive, and ENet packet handling.
- [ ] Measure the two atlas textures' GPU memory after startup; confirm no per-frame texture, SpriteFrames, AtlasTexture, Node, or shader material creation.
- [ ] Confirm the fixed input/frame buffers are reused and that no per-tick dictionaries, arrays, Nodes, or AudioStreamPlayers are created.
- [ ] Measure Android process PSS/RSS after cold start and after 20 minutes of play.
- [ ] Watch for memory growth across repeated rematches and LAN disconnect/reconnect cycles.
- [ ] Check that audio playback does not accumulate voices; keep effects to the existing limited players or a small pool.
- [ ] Capture a thermal/battery trace after 15–20 minutes; reduce background redraw, particle lifetime, or audio level if heat rises continuously.

## LAN latency, jitter, and desync

- [ ] Connect two devices on the same Wi-Fi LAN and repeat on a phone hotspot.
- [ ] Verify room discovery and manual IP entry independently.
- [ ] Test with one device hosting and the other joining, then reverse roles.
- [ ] Record the in-game ping display during a 5-minute match; watch for bursts rather than only the mean.
- [ ] Verify both devices agree on the best-of-three result: a 2–0 match ends after Round 2, a 1–1 score enters Round 3, and both peers report identical winner/health/round outcomes without checksum warnings.
- [ ] Test a temporary Wi-Fi interruption, app background/resume, host exit, and joiner exit. The current expected recovery is disconnect to lobby, not seamless mid-round migration.
- [ ] Test with a router that has client isolation enabled; discovery or direct traffic may be blocked by the network rather than the game.

## APK and device compatibility

- [ ] Export a debug APK with the ARM64 architecture and network permissions enabled.
- [ ] Install and cold-launch on Android devices using the minimum Android version supported by the selected Godot export template.
- [ ] Confirm landscape orientation, immersive mode, UI safe-area behaviour, virtual-button scale/opacity, and multi-touch on different aspect ratios.
- [ ] Measure the actual APK size and installed size; do not estimate from source asset sizes.
- [ ] Check logs for UDP bind failures, ENet connect errors, frame checksum mismatches, missing audio imports, and GLES compatibility warnings.
- [ ] Produce a signed release build only after the debug build passes all checks.

## Quick commands

```bash
# Install a debug APK on a connected Android device.
adb install -r build/ShadowDuel.apk

# Check the app's process memory (replace the package ID if changed).
adb shell dumpsys meminfo com.example.shadowduel

# Watch runtime logs while testing networking and device lifecycle.
adb logcat | grep -i -E 'godot|shadow|enet|udp'

# Run the deterministic combat smoke test from the project directory.
godot --headless --path . --script tests/combat_smoke.gd
godot --headless --path . --script tests/weapon_loadout_smoke.gd
```


## Fighter renderer profiling

The preferred fighter path uses two bundled 2D sprite atlases with nearest-neighbour sampling. Measure local texture import/upload time, GPU texture memory, CanvasItem draw calls, frame-time percentiles and temperature on a representative low-end Android device. Test a clean offline install; no art download should occur. The 16-joint procedural renderer remains available only as a fallback if a local atlas fails to load. The normalized sprite target height is approximately 208 logical pixels in the 720px arena. Selected weapons are separate in-match sprites mounted beneath each character sprite at frame-authored hand sockets; dual Jitte use two sprites. Profile the additional draw calls and verify grip alignment across facing directions and every animation before release.

- [ ] Run `godot --headless --path . --script res://tests/round_combo_smoke.gd`; verify the first player to two round wins takes the match, a 1–1 score enters Round 3, round intros/FIGHT countdown freeze gameplay input, combo banners trigger at two or more landed hits, and exact final ties report DRAW.
- [ ] On two LAN devices, confirm each round-start MP3 (or bundled OGG fallback) plays once on each device; confirm combo callouts are visual-only and no combo voiceovers play.
