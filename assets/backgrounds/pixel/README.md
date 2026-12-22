# Pixel-art arena backgrounds

The three playable stages now use a consistent pixel-art treatment assembled from the **Sengoku Pixel Pack** background props supplied with this project.

| Stage | Visual theme | Layers |
|---|---|---|
| 0 — Moonlit Dojo | Moonlit castle/temple, Fuji silhouette, sakura and stone lanterns | Sky, far, mid, near, floor |
| 1 — Mist Bridge | Purple dusk, mountain/waterfall scenery, red bridge, temple and maple tree | Sky, far, mid, near, floor |
| 2 — Lantern Temple | Warm dusk, palace complex, pagodas, maple tree and large lantern silhouettes | Sky, far, mid, near, floor |

## Technical format

- The game viewport is 1280×720. Each full-scene layer is stored at 640×360 and drawn at exactly 2× scale.
- The floor strip is stored at 640×68 and drawn at 2× scale, beginning at logical y=584 so the arena ground line remains aligned with fighter foot positions.
- `TextureFilter.NEAREST` / `CanvasItem.TEXTURE_FILTER_NEAREST` is set on every background sprite. No linear filtering, mipmaps or post-processing are required.
- Five `Sprite2D` layers are visible at a time: sky, far, mid, near and floor. Their z-indices are kept below the fighter and VFX nodes, so foreground scenery never covers the combatants. The stage switch only toggles preloaded roots; the fixed-tick combat simulation and LAN state are not affected.
- The far, mid and near layers move at subtle parallax factors of 0.06, 0.18 and 1.0. The sky and floor remain fixed.
- All textures are local project resources. There are no first-launch background downloads.

## Source and licence

Background props are from the user-provided **Sengoku Pixel Pack**. That pack contains 107 background pieces and is distributed under **CC0 1.0 Universal**. The full licence is copied beside these assets as `LICENSE.txt`. The individual source prop names used in each composed stage are recorded in `source_manifest.json`.

These are curated compositions of the supplied pack, not the separately listed third-party itch.io background pack. This keeps the game’s Japanese/Sengoku art direction consistent and avoids redistributing an asset pack whose own licence prohibits redistribution.
