# Weapon-driven fighter archetypes

The weapon style ID is the fighter archetype ID. This keeps the existing match handshake compact: the peers continue to exchange the same integer style value and do not transmit animation or texture data.

| Style ID | Weapon | Fighter model | Native weapon art | Combat role |
|---:|---|---|---|---|
| 0 | Uchigatana | Miyamoto Musashi | Embedded in source animation cels | Balanced |
| 1 | Naginata | Hattori Hanzō | Embedded in source animation cels | Long reach |
| 4 | Nodachi | Oda Nobunaga | Embedded in source animation cels | Heavy impact / slow recovery |
| 2 | Dual Jitte | Miko | Two socket-mounted local sprites | Fast close-range |
| 3 | Unarmed | Onmyoji | No weapon sprite | Close-range strikes and kicks |

Each view reads the simulation's per-player style value and replaces its character `SpriteFrames` when the style changes. The preview texture, menu label, HUD name and animation set are resolved from `combat/fighter_archetypes.gd`. Miko's dual Jitte continue to use frame-authored primary/offhand sockets. The three weapon-bearing samurai models use their original full animation cels, avoiding duplicate overlays.

Nobunaga's special-action source cels are wider than the standard fighter canvases. His atlas therefore uses 224×112 cells and an x pivot of 112; the other current atlases use 192×112 cells and an x pivot of 96. `FighterAssets.get_frame_size()` and `get_atlas_pivot()` read the values per hero, and the fighter renderer uses that model-specific pivot for sprite offset and equipment sockets. All models share the same ground baseline at y=104.

## LAN compatibility

Style values 0–3 keep their existing meanings. Nodachi is added as style value 4. The host/join ready handshake already transmits the selected style integer, so no input packet or frame packet layout changes are required. Both devices must run the same build containing style 4. `CombatSim.set_weapon()` clamps untrusted/invalid values to the known style range.

## Performance

All atlases and weapon sprites are bundled under `res://assets`; there is no runtime download. `SpriteFrames` and textures are loaded by autoloads. Model changes only occur when a player's selected style ID changes; animation playback remains render-side and does not alter the deterministic simulation.
