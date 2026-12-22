# Fighter archetype and art pipeline

## Weapon defines the fighter

The selected combat style determines the entire fighter identity, not just the weapon sprite. `combat/fighter_archetypes.gd` maps each style ID to a distinct character model, animation set, weapon presentation and combat profile:

| Style ID | Weapon | Fighter | Runtime asset | Equipment mode |
|---:|---|---|---|---|
| 0 | Katana / uchigatana | Miyamoto Musashi | `musashi` | Native weapon-bearing source animation frames |
| 1 | Naginata | Hattori Hanzō | `hanzo` | Native polearm-bearing source animation frames |
| 4 | Nodachi | Oda Nobunaga | `nobunaga` | Native long-blade source animation frames |
| 2 | Dual Jitte | Miko | `miko` | Two modular Jitte sprites using frame-authored sockets |
| 3 | Unarmed | Onmyoji | `onmyoji` | No weapon sprite |

The word `weapon` remains in the deterministic simulation API, but its value now doubles as the archetype/loadout ID. Player 1 and Player 2 can pick any archetype independently. The local practice opponent uses the separate opponent selection.

## Atlas preprocessing

All character art is from the user-provided Sengoku Pixel Pack under CC0 1.0 Universal; the source licence is bundled in `assets/sengoku/LICENSE.txt`.

All runtime atlases use 112px-high frame cells and a shared ground baseline at y=104. The standard Musashi, Hanzō, Miko and Onmyoji models use 192×112 cells with x pivot 96. Nobunaga's special-action cels are wider, so his atlas uses 224×112 cells with x pivot 112. `FighterAssets.get_frame_size()` and `get_atlas_pivot()` read dimensions and pivot per model; `FighterView` applies that pivot to both the character sprite and any equipment mounts.

Musashi, Hanzō and Nobunaga atlases are assembled from their source-pack per-animation PNGs, preserving native katana, polearm and long-blade imagery. Miko and Onmyoji use the prepared modular weaponless atlases. Their manifest entries include per-frame primary and offhand sockets. Every model exposes the same runtime animation names: idle, walk, attack, block, cast, dash, jump, fall, hurt and death.

## Runtime selection

`FighterView.setup()` reads the initial `simulation.weapon[player_index]` value and resolves the character through `FighterArchetypes`. During play, the view checks for a loadout change and switches to that fighter's preloaded `SpriteFrames`. Character animation follows deterministic simulation state; visual state is not transmitted over the network.

Weapon presentation follows the selected archetype:

- Musashi, Hanzō and Nobunaga have native weapons in their original animation cels. Overlay nodes are cleared and hidden to prevent duplicate weapons.
- Miko uses two Jitte sprites with source grip pixels attached to per-frame primary/offhand sockets. Both mounts are children of the same mirrored body transform.
- Onmyoji is unarmed and both equipment mounts remain hidden.

## Combat profiles

The existing first four style IDs retain their meanings. Nodachi is added as style ID 4 with a separate frame-data profile: slower startup and recovery, longer reach than katana, and higher impact damage. The style ID selects both presentation and combat values from `combat/frame_data.gd`.

## LAN behavior

No input or authoritative-frame packet fields are added. The existing reliable match-setup handshake and rematch request already exchange each player's selected style integer. The same style ID now resolves to the same fighter model on both peers using local bundled assets. The two devices must run the same build, including the Nodachi style ID. Input packet size, frame packet size, simulation tick timing and ENet transport are unchanged.

## Performance

All five SpriteFrames atlases and weapon images are loaded once through autoloads. Archetype changes swap a preloaded SpriteFrames resource and update sprite visibility; they do not decode images, allocate atlases or transmit art. Every fighter uses one character sprite with at most two equipment sprites. The project retains nearest-neighbour sampling and the Compatibility renderer. 60 FPS and thermal targets still require measurement on real Android hardware.
