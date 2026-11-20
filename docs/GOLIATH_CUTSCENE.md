# Goliath roll cutscene: "The Giant's Shadow"

This cutscene plays when someone rolls the **Goliath** height. It runs only on that player's screen, so one player's cutscene or Skip never touches anyone else's camera. It lasts about 14 seconds.

| Time | Shot | What happens |
|---|---|---|
| 0–3 s | The shadow | A low camera sits behind you at the arena entrance. Goliath's shadow stretches past you and the music drops away. One heavy footstep kicks up a thin ring of dust, with a small camera shake. |
| 3–7 s | The reveal | One slow, continuous rise from his sandals, past his shin guards and the rim of his shield, up his bronze scales to his eyes. His head tilts down toward you. The camera stays on his spear side, so the spear stands at the edge of the frame. |
| 7–11 s | The difference | A wide, low shot with you at his feet and him shown from sandals to helmet. His shield stays at his side, so his face is always visible. He speaks four lines (subtitles): *"So. Another one climbs into my shadow."* / *"You came all this way. Look up."* / *"Every roll brought you closer. Every roll brought you here."* / *"Stand tall, little one. Today you become a giant."* |
| After his lines | The spear slam | He lifts his spear and slams it down on the stone. A heavy boom, a burst of dust and a short, firmer shake follow (no shake in reduced motion). |
| End | Title, then back to the game | **GOLIATH** and "1 in 10,000" fade in and slowly settle. Then it fades to black. While the screen is black, your camera, controls, lighting, music and the game's buttons come back. Then it fades in. |

**Cinematic touches:**
- **Lens:** depth of field keeps each shot's subject sharp. The reveal's lens tightens as it climbs, so his face fills the frame at the top.
- **Camera feel:** a very slight handheld sway, and a slow push-in on the wide shot. Both are off in reduced motion.
- **Light:** a golden-hour glow and sun rays, with a warm, high-contrast colour grade.
- **Atmosphere:** dust drifting in the sunlight, and a soft vignette.
- **Framing:** wider letterbox bars.
- **Clear view:** any wall or arch piece that would block the view fades out while it's in the way.

## Where things are

```
ReplicatedStorage
└── CutsceneModels
    ├── GoliathBoss            your Goliath rig (copy of ServerStorage.GoliathKit, without its aura)
    └── GoliathMarkers         (optional, not created) camera markers - see below
StarterGui
└── HeightRollUI
    └── RollClient             (existing) Goliath rolls now call the module below; the old Goliath scene is the fallback
        └── GoliathCutscene    ModuleScript: the whole cutscene, settings at the top
    SettingsUI.SettingsClient  (existing) new "Reduced motion" toggle
```

The local copy of the module is at `src/StarterGui/HeightRollUI/RollClient/GoliathCutscene.luau`.

## Settings

All settings are in the `CONFIG` block at the top of **GoliathCutscene**:

| Setting | What it does |
|---|---|
| `PlayEveryTime` | `true` plays the scene on every Goliath roll. `false` plays it only on the first Goliath roll of a session. |
| `ReducedMotion` | Forces the steady version for everyone. Each player can also turn it on in Settings → Reduced motion. |
| `Times` | How long each part lasts: `Shadow`, `Reveal`, `Wide`, `Hold`, `FadeOut`, `FadeIn`. |
| `Lines` | Goliath's lines in the wide shot, in order. Each entry is the text, its seconds on screen, and an optional voice clip id. The wide shot lasts as long as the lines need. |
| `SizeVsPlayer` | How many times taller than you he is. Leave it `nil` to use the Goliath height's real scale (×6.09). |
| `Sounds.Footstep`, `Rumble`, `Whoosh`, `Slam` | Placeholder sound effects from the game's free sound set. Replace them with your own asset ids. |
| `Sounds.Voice` | A voice line that plays with the subtitle. It's empty for now, so only the subtitle shows. |
| `Animations.Goliath` | Your own animation for him. When it's set, it replaces the code-made poses (head tilt, shield up and lowered). |
| `ShakeStuds` | How strong the footstep shake is. It's kept small, and turned off in reduced motion. |

## Optional camera markers

For art direction, create a Model at `ReplicatedStorage.CutsceneModels.GoliathMarkers` containing:

- **`Origin`**: a part where you stand. Its front face points toward Goliath.
- **Camera parts:** any of `ShadowCam`, `RevealStart`, `RevealEnd` and `WideCam`. Each part's position and facing becomes that shot's camera.

Any shot without a marker is framed automatically from the rig sizes.

## Skip, safety and cleanup

- **Skip:** a large **SKIP** button in the bottom-right works with mouse and touch. On a controller, **B** or **X** skips too, and an "or press B" hint appears.
- **Always cleaned up:** skipping, finishing, dying or respawning mid-scene all run the same cleanup. It restores your camera, controls, lighting, music and the game's buttons, and removes the stage.
- **No duplicates:** the scene can't start twice at the same time, and rolling is already blocked while a roll plays.
- **Damage:** the game has no damage system yet. If you add one, check the cutscene's state there, so nobody takes damage during their intro.
- **Reduced motion:** the long rise becomes two steady shots with a fade between them, and there's no shake. Nothing flashes.

## What was tested in Studio

| Area | Result |
|---|---|
| Full run | All four parts play in order. The shadow shot keeps his face out of frame. The rise ends on his head. The wide shot has his helmet near the top of the screen, his feet near the bottom, and you at his feet. The subtitle appears and the scene ends at about 13 s. |
| Camera during the rise | It never went inside Goliath or his shield (0 of 76 frames). |
| Shield | Raised, it hid all 4 face points from the wide camera. Lowered, his eyes and nose show and only his chin stays behind the rim. |
| Skip | The stage was removed and the camera returned to normal. Movement, lighting and the HUD all came back. |
| Dying mid-scene | The scene ended, and after respawning the camera followed the new character, which could move. |
| Music | It went quiet during the scene and came back to its normal volume. |
| Reduced motion | The camera held perfectly still during the reveal, with exactly two cuts. |
| Errors | None in the console after fixing a joint-name mix-up. |

## Still needs a real playtest

- **How it looks:** Studio's 3D captures were blank, so the shots were checked by measurements, not by eye. Watch it once and adjust `CONFIG` or add markers if needed.
- **Phones:** the wide shot is framed using the screen's actual shape. Try it in Studio's device emulator or on a phone.
- **Controller Skip:** B and X are bound, but the test had no controller.
- **Two players:** everything is local per player, so one player's cutscene or Skip can't affect another. I still couldn't run two clients from here, so try a local 2-player server test.
