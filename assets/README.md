# Art and audio assets

- `backgrounds/pixel/`: three bundled 5-layer pixel-art arena compositions made from the Sengoku Pixel Pack background props. They render at 2× with nearest-neighbour filtering. See `backgrounds/pixel/README.md` and `source_manifest.json`.
- `sengoku/`: bundled CC0 Sengoku Pixel Pack integration. It contains weaponless Onmyoji/Miko sprite atlases, the per-frame hand-socket and weapon-grip manifest, four weapon families in four evolution stages, and the original CC0 licence. The selected in-match weapon is rendered locally at the corresponding hand socket; there are no remote fighter/weapon downloads.
- `audio/*.ogg`: looped ambience, hit/dash effects, an original generated metallic weapon-clash fallback, and offline fallback announcements for the three rounds plus FIGHT. The previous `parry.ogg` clash asset has been removed.
- `audio/myinstants/`: optional Myinstants round-start MP3s and the optional `weapon_clash.mp3`. Round clips replace the round fallbacks; the weapon-clash MP3 takes priority over the bundled original fallback. See `audio/myinstants/README.md` for installation instructions and rights notes. Combo callouts are visual-only and have no voiceover.

Pixel-art background textures are stored at half logical resolution (640×360, floor 640×68) and displayed at 2× scale. Do not change their filtering to linear or enable mipmaps; nearest-neighbour filtering preserves crisp pixel edges.
