# Three-round match flow, announcer and combo callouts

## Match rules

- A match is best-of-three: the first fighter to win two rounds takes the match. A 2–0 result ends after Round 2; Round 3 is played only when the score is 1–1 after two rounds.
- Every round is preceded by a 150-tick (2.5-second) synchronized intro. “Round one”, “Round two” or “Round three” plays at the start. “Fight!” plays on the exact tick the 150-tick intro reaches zero. The FIGHT! banner remains on screen for 42 ticks (0.7 seconds) while gameplay is active.
- Each round resets health, stamina, positioning, attacks and combo state. The round timer is 60 seconds.
- A round is awarded to the player with more remaining health. Equal-health timeouts are round draws.
- If neither player reaches two wins in the first two rounds, Round 3 is the decider. After Round 3, the higher round-win count decides the match. If round-win counts are equal, accumulated remaining health across the rounds played is the tiebreak. If that is also equal, the match result is DRAW.

## Combo presentation

- A clean (unblocked) hit starts or extends a combo chain.
- A subsequent clean hit within 120 simulation ticks (two seconds at 60 Hz) increments the chain.
- At two hits, the HUD displays an outlined “2 HIT COMBO” callout; the number updates as the chain grows. The visual stays briefly after a hit and fades when its timer expires.
- The Light + Heavy attack (attack kind 4) gets a distinct “SPECIAL COMBO!” banner. Combo and special-combo callouts are visual-only; there are no combo voiceovers.
- Taking a clean hit or having an attack blocked breaks the active chain.

## Synchronization

The intro countdown, round score, aggregate health tiebreak, combo count, combo timeout, banner timers and special-combo timer are integer simulation fields included in `CombatSim.checksum()`. Both LAN peers process the same authoritative input frames, so visual/audio events are triggered from the same state transitions. The 6-byte input and 12-byte authoritative frame packet sizes are unchanged.

## Audio assets

Round starts prefer local Myinstants MP3 files in `assets/audio/myinstants/round_1.mp3`, `round_2.mp3` and `round_3.mp3`. The clips are selected once at the start of each round; because each Myinstants cue includes the fight/gong ending, the standalone FIGHT cue is suppressed for that round. If a file is absent, the project uses its bundled OGG round announcement and separate FIGHT fallback. Download links, filenames, import steps, uploader attribution and a rights notice are in `assets/audio/myinstants/README.md`.

Combo and special-combo voiceovers have been removed. Combo banners remain on-screen and the other combat sounds (ambience, hit, parry and dash) remain unchanged. The Myinstants MP3 binaries are not included in this archive; they must be downloaded from the linked pages and copied into the named folder before export. Myinstants uploader attribution does not itself grant rights to use franchise audio in a public release.
