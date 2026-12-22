# Frame-authored weapon grip tracking

The previous externally downloaded floating-weapon setup has been replaced. The current integration uses source-pack grip pixels and per-animation-frame hand sockets in `assets/sengoku/atlas_manifest.json`.

The Onmyoji and Miko base atlases have their original handheld props removed around the grip points. A selected weapon sprite is positioned so its exact source grip pixel meets the active hand socket. Both mounts and the character sprite use the same pivot/facing transform. The character is rendered above the weapon mount, allowing the hand/sleeve to overlap the handle. Dual Jitte use a second independent socket; unarmed hides both weapons.

The runtime does not guess wrists from alpha contours. It reads cached numeric socket entries and updates transforms only. `tests/weapon_visual_attachment_smoke.gd` covers all frames and both facing directions.

The art change does not modify combat hitboxes, frame data, fixed-step state, checksums or LAN packet layout. Godot parser/runtime and physical Android validation must still be run in the Godot environment.
