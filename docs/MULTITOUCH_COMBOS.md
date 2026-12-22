# Multi-touch and combo input

## Touch aggregation

`ui/touch_controls.gd` tracks up to 16 concurrent `InputEventScreenTouch` indices. Each contact is mapped independently to a virtual-stick direction or one action button. The resulting bitmasks are OR-combined, so one finger can hold movement while another holds an attack, and two fingers can hold Light and Heavy at the same time. Screen-drag events update only the matching finger's position. Touch state is cleared when the game loses window focus or Android pauses the application.

The **MULTI-TOUCH + COMBO INPUT** checkbox is enabled by default on the title screen and is also available in the in-game pause menu. Turning it off limits the virtual controls to one active touch contact. Keyboard input remains independently composable.

## Supported combinations

- Forward + Light/Heavy: advancing attack variant.
- Back + Heavy: counter-style heavy variant.
- Jump + attack: high strike.
- Crouch + attack: low strike.
- Light + Heavy: weapon-specific combo attack (attack kind `4`).
- Light and Heavy taps that begin within the opening eight simulation ticks of the first strike can still link into the Light + Heavy combo, provided the first strike has not already landed.

The combo has its own weapon-dependent startup, active, recovery, reach, damage and stamina cost in `combat/frame_data.gd`.

## LAN compatibility

No network packet changes are required. Multiple simultaneous actions are represented by setting multiple existing bits in the `u16` input mask. The six-byte input packet and twelve-byte authoritative frame packet remain unchanged. Both peers receive the same combined input mask, so combo selection is deterministic.

## Validation

Run:

```bash
godot --headless --path . -s res://tests/multitouch_combo_smoke.gd
```

The test checks two simultaneous virtual action touches, movement plus an attack on separate contacts, the input-buffer chord, combo attack activation, the single-touch option, and jump/direction/attack combination handling.
