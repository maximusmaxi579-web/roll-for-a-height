# Main menu

The menu shows when a player joins: the title at top-left, Changelogs and Play at bottom-left, and full-screen backgrounds that switch every 7 seconds. It is already installed in the place. These notes cover rebuilding it from these files and changing it.

## Explorer hierarchy

```
ReplicatedStorage
└── MainMenuConfig            ModuleScript   all settings: texts, timings, scenes, changelogs
ServerScriptService
└── MainMenuShowcaseServer    Script         builds the aura display figures for the backgrounds
StarterGui
└── MainMenu                  ScreenGui      ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 200
    └── MainMenuClient        LocalScript    builds and runs the whole menu
StarterPlayer
└── StarterPlayerScripts
    └── IntroCutscene         LocalScript    (existing; now waits for Play before the first-join intro)
```

At run time the scripts also create:

- `ReplicatedStorage.MainMenuShowcase` (folder of display figures)
- `Workspace.MainMenuStage` (each player's local copy of the figure on screen)
- Three colour effects in `Lighting`: `MainMenuGrade`, `MainMenuBloom` and `MainMenuFocus`

All of these are removed when the player presses Play.

## Files

| Studio | Local file |
|---|---|
| ReplicatedStorage.MainMenuConfig | `src/ReplicatedStorage/MainMenuConfig.luau` |
| ServerScriptService.MainMenuShowcaseServer | `src/ServerScriptService/MainMenuShowcaseServer.server.luau` |
| StarterGui.MainMenu.MainMenuClient | `src/StarterGui/MainMenu/MainMenuClient.client.luau` |
| StarterPlayerScripts.IntroCutscene | `src/StarterPlayer/StarterPlayerScripts/IntroCutscene.client.luau` (4-line `MenuDone` wait near the top) |

## Installing from scratch

1. **Config:** in ReplicatedStorage, insert a **ModuleScript** named `MainMenuConfig` and paste in `MainMenuConfig.luau`.
2. **Server script:** in ServerScriptService, insert a **Script** named `MainMenuShowcaseServer` and paste in its file. It needs the game's existing `HeightAuras` module next to it.
3. **Menu:**
   1. In StarterGui, insert a **ScreenGui** named `MainMenu`.
   2. Set ResetOnSpawn off, IgnoreGuiInset on and DisplayOrder 200.
   3. Inside it, insert a **LocalScript** named `MainMenuClient` and paste in its file.
4. **Intro:** in `IntroCutscene`, add the `MenuDone` wait (see the local file) just above the `overlay` section, so the first-join intro starts after Play.

## Changing it

Everything is in `MainMenuConfig`:

- **Timings:**
  - `SceneDuration` is 7 s.
  - `SceneFadeOut` and `SceneFadeIn` are 0.8 s each.
  - `PlayFadeOut` and `PlayFadeIn` set the Play transition.
  - `CameraDrift` sets the slow camera circling.
- **Scenes** play in order and repeat.
  - **3D showcase:** pick a `Height` (its real aura is used). Then set:
    - `Spot`: where the figure stands. It is dropped onto the ground below this point.
    - `Facing`: which way the figure faces.
    - `Size`: the figure's scale.
    - The camera angle: `CameraYaw`, `CameraPitch` and `CameraDistance`.
    - The colour grade: `Tint`, `Saturation`, `Contrast` and `Brightness`.
  - **Your own artwork:** upload the image (Creator Hub > Images or Decals) and add `{ Image = "rbxassetid://YOUR_ID" }`. A commented-out placeholder line is at the end of the list.
- **Changelogs:** the newest entry goes first.
- **Testing in Studio:** set `SkipInStudio = true` to go straight into the game when testing. The menu still shows in the live game.

## How it behaves

- **Background cycle:** each scene is set up while the screen is black. The screen then fades in over 0.8 s, holds for 7 s, and fades to black over 0.8 s. This repeats with no input needed.
- **What stays visible:** the title and buttons sit above the background fade, so they are always shown.
- **Play:**
  - Stops the cycle and ignores further clicks.
  - Closes the changelog panel and fades the whole screen to black. This fade sits above everything, so a background fade still in progress can't show through.
  - While the screen is black, it removes the figures and colour effects, brings back the game's other UIs, releases the character and restores the normal camera.
  - It then fades into the game. For a first-time player, the intro cutscene starts at that point.
- **During the menu:**
  - The game's other UIs are hidden. Any UI a script tries to show in the meantime appears after Play instead.
  - The character is held in place.
- **Responsive sizing:** the title and buttons scale with the screen size (0.68x to 1.25x). The changelog panel fits phone screens and is at most 500 x 430 px.
