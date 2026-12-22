# Optional Myinstants weapon-clash sound

The game prefers a locally installed Myinstants sword-clash sound when it is present. The selected listing is **“swords clash 1”**, uploaded by **b04-aquino_paul_andrei_l.** The listing showed 75 favorites and approximately 1,600 views when checked on 2026-12-22.

- Myinstants page: https://www.myinstants.com/en/instant/swords-clash-1-11605/
- Download MP3 link exposed by the page: https://www.myinstants.com/media/sounds/swords-clash-1.mp3
- Required local filename: `weapon_clash.mp3`
- Required folder: `res://assets/audio/myinstants/`

## Install the optional clip

1. Open the Myinstants page above.
2. Use the page's **Download MP3** control.
3. Save the file as `weapon_clash.mp3` in this folder.
4. Reopen/reload the project in Godot so the MP3 is imported.
5. Export the APK again.

At runtime, Shadow Duel prefers `weapon_clash.mp3`. If it is not present or cannot be loaded, the game uses `res://assets/audio/weapon_clash_fallback.ogg`, an original short metallic-clash effect generated for this project. The previous `parry.ogg` clash sound has been removed from the project.

## Rights and redistribution

Myinstants' listing has a Download MP3 control, but the site's Terms of Use grant access to the site for personal, noncommercial use and restrict copying/redistribution unless otherwise indicated. A user-uploaded listing is not proof that the uploader owns all rights or that the clip is licensed for inclusion in a distributed game. Do not redistribute an APK containing this MP3 unless you have the necessary permission from the relevant rights holder(s). For public or commercial releases, use the bundled original fallback or another sound with an explicit redistribution-friendly licence.

Sources:
- Listing: https://www.myinstants.com/en/instant/swords-clash-1-11605/
- Terms: https://www.myinstants.com/en/terms_of_use.html
