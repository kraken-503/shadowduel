# Fighter selection and weapon art integration

## Weapon-driven roster

The loadout selector is also the fighter selector. Selecting a style changes the model, animation set, native weapon presentation and deterministic combat profile:

| Selection | Fighter model | Weapon rendering | Combat behavior |
|---|---|---|---|
| Katana / uchigatana | Miyamoto Musashi | Native sword-bearing frames; no overlay | Balanced reach and recovery |
| Naginata | Hattori Hanzō | Native polearm-bearing frames; no overlay | Very long reach; slower recovery |
| Nodachi | Oda Nobunaga | Native long-blade / slash frames; no overlay | Highest impact and long recovery |
| Dual Jitte | Miko | Two Jitte sprites attached at independent hand sockets | Fast startup/recovery; short reach |
| Unarmed | Onmyoji | No weapon sprites | Close-range strikes and kicks |

Character preview textures in the main menu come from each model's idle frame. The HUD displays the selected fighter's name above each health bar. Local practice offers independent fighter selectors for both players. In LAN mode, each device selects its own archetype before starting or joining; the setup handshake passes the style ID to the other peer.

## Native and modular weapon presentation

Musashi, Hanzō and Nobunaga use the Sengoku Pixel Pack's original weapon-bearing animation frames. Keeping weapon and body in the same frame prevents hand/weapon drift and avoids a duplicate overlay. Miko's prepared weaponless atlas uses per-frame primary and offhand sockets for the two Jitte. Onmyoji is an unarmed character and has no weapon overlay.

The source grip pixel is placed at each Miko socket origin, and both mounts remain children of the same body transform. The sprite body is layered over the grip so hand/sleeve pixels conceal the handle junction. Atlas pivots are read per character because Nobunaga's source cels require a wider 224×112 frame canvas; the other four models use 192×112 frames. All share the y=104 ground baseline.

## Style IDs and LAN synchronization

| ID | Style | Fighter |
|---:|---|---|
| 0 | Katana | Musashi |
| 1 | Naginata | Hanzō |
| 2 | Dual Jitte | Miko |
| 3 | Unarmed | Onmyoji |
| 4 | Nodachi | Nobunaga |

The first four IDs retain their previous meanings; Nodachi is appended as ID 4. The existing LAN setup and rematch RPCs exchange the style integer, so each peer resolves the same model locally. No art assets are transmitted over ENet and packet sizes remain unchanged. Both peers must run the same game build to understand style ID 4.

## Validation

Run these checks after opening the project in Godot 4.8:

```bash
godot --headless --path . -s res://tests/fighter_archetype_smoke.gd
godot --headless --path . -s res://tests/sengoku_fighter_asset_smoke.gd
godot --headless --path . -s res://tests/sengoku_fighter_setup_smoke.gd
godot --headless --path . -s res://tests/weapon_visual_attachment_smoke.gd
godot --headless --path . -s res://tests/weapon_loadout_smoke.gd
```

The tests check five one-to-one style/model mappings, preview assets, every animation set, embedded weapon cels (without duplicate overlays), unarmed rendering, Miko's dual-Jitte sockets and Nodachi combat values. Actual runtime visuals and Android performance still require engine/device testing.
