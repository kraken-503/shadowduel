# Sengoku fighter archetypes and equipment

Source: user-provided Sengoku Pixel Pack. License: CC0 1.0 Universal (see `LICENSE.txt`).

## Weapon-driven fighter roster

The selected combat style is also the fighter archetype ID. Every selectable style resolves to a different character model and its own animation set:

| Style ID | Weapon | Fighter | Character art | In-match weapon presentation |
|---:|---|---|---|---|
| 0 | Uchigatana | Miyamoto Musashi | `musashi_integrated_weapon_atlas.png` | Native sword cels; no second weapon sprite |
| 1 | Naginata | Hattori Hanzō | `hanzo_integrated_weapon_atlas.png` | Native polearm cels; no second weapon sprite |
| 4 | Nodachi | Oda Nobunaga | `nobunaga_integrated_weapon_atlas.png` | Native long-blade / slash cels; no second weapon sprite |
| 2 | Dual Jitte | Miko | `miko_modular_atlas.png` | Two Jitte sprites attached to primary/offhand frame-authored sockets |
| 3 | Unarmed | Onmyoji | `onmyoji_modular_atlas.png` | No weapon sprites |

The mapping lives in `res://combat/fighter_archetypes.gd`. Style IDs 0–3 retain their previous meanings; Nodachi is appended as ID 4. A selected style changes the character model, animation set and combat profile together. Both LAN devices resolve the same style ID against their local bundled files; no character or weapon art is sent over the network.

## Animation atlases

All five models provide idle, walk, attack, block, cast, dash, jump, fall, hurt and death animation names. The four standard canvases use 192×112 cells with x pivot 96. Nobunaga's wider special-action cels use 224×112 cells with x pivot 112. All use the same y=104 ground baseline. The per-model dimensions and pivots are stored in `atlas_manifest.json` and read through `FighterAssets`, not hardcoded in the renderer.

Musashi, Hanzō and Nobunaga are built from the source pack's individual weapon-bearing animation frames, aligned using the pack's `body_x` and `foot_y` values. Their native weapon pixels remain part of the frame art. Miko and Onmyoji use the prepared weaponless frames; the Miko sockets mount separate Jitte sprites.

## Weapon art

Four-stage CC0 evolution sprites are bundled locally for uchigatana, naginata, nodachi and jitte. The gameplay models use native weapon cels for Musashi, Hanzō and Nobunaga; Miko uses paired modular Jitte; Onmyoji is unarmed. The weapon family art is also available locally through `WeaponAssets` for previews and future equipment variations.

No character or weapon art is downloaded at runtime. Texture and SpriteFrames resources are loaded locally by autoloads.
