# Head Invader Remix

A Godot 4 remake of [Head Invader](https://github.com/squidish/HeadInvader). It's still one giant head with a grudge against you, but now the head is a **Terry Gilliam-style cut-out puppet**. It has a hinged jaw that flaps when it attacks, googly eyes that track you, and a neon outline. It fights back. The whole thing is drenched in synthwave: a scrolling perspective grid, a striped sun, CRT scanlines, screen shake and hit flashes, plus procedurally synthesised sound effects.

Making your own head is the point. You can drop a picture on the game window and use the built-in designer to rig it in about a minute.

## Running it

1. Install [Godot 4.8](https://godotengine.org/download) (the standard build; you don't need .NET).
2. In Godot's Project Manager, choose **Import** and pick this folder's `project.godot`.
3. Press **F5**.

This project uses the *Compatibility* renderer, so it runs on old laptops and exports to the web.

## Controls

| | Keyboard | Gamepad |
|---|---|---|
| Move | ← → or A D | D-pad / left stick |
| Fire | Space or Z | A |
| Pause | P | Start |
| Back / quit to menu | Esc | B |
| CRT filter on/off | C | |
| Fullscreen | F11 | |

In the menu, press **N** for a new head and **E** to edit or remix the selected head.

## How a fight works

- The head marches, bobs, teleports or dives its way down toward you. If it reaches the dashed red line, you lose. The backdrop turns red as it gets close.
- It attacks with spit, sprays, eye lasers, falling chunks of itself, or mini copies of itself that chase you. You have 3 lives.
- At half health it becomes **enraged**: it turns red, roars, and can switch to a different movement and attack. The music speeds up as it weakens.
- Kill it and it shatters into pieces. Score bonuses for time, lives left and accuracy are added up, and your best score is saved for each head.

## Making heads

There are three ways, from easiest to most control.

### 1. The designer (in game)

Press **N** in the menu, or just **drag a picture onto the game window**. Then:

- **Clean up the picture:**
  - *Remove background* is a magic wand that works from the picture's edges. The slider sets how fussy it is.
  - *Circle crop* is handy for selfies.
  - *Pixelate* gives the chunky look of the built-in heads.
  - *Undo* steps back through these.
- **Rig it:**
  - Drag the yellow **JAW** box over the mouth and chin. The pink dot is the hinge; choose left, centre or right.
  - Drag the eyes into place. Right-click to add or remove an eye (cyclops heads are allowed), and use the mouse wheel on an eye to resize it.
- **Give it a personality:** pick its movement, attack, attack rate and enraged behaviour, plus hit points, speed, size and colours. The preview in the top right shows the puppet live.
- Press **Test fight** to try it right away, and **Save** to keep it. Saved heads go in the user heads folder (the designer tells you where).

### 2. Drop a picture in a `heads` folder

Any PNG, JPG or WebP in a heads folder becomes a head with default settings. The game looks in these folders:

- `heads/` in this project
- the user heads folder (`user://heads`, where the designer saves)
- a `heads/` folder next to the exported game's executable

### 3. Write the JSON by hand

Put a `.json` file with the same name beside the picture. Every field is optional:

```json
{
  "name": "Good Friday Island",
  "tagline": "Has been staring at the sea for 800 years.",
  "image": "good_friday_island.png",
  "hp": 110,
  "speed": 80,
  "height": 280,
  "movement": "sine",
  "attack": "rain",
  "attack_rate": 0.9,
  "jaw": { "left": 0.47, "top": 0.61, "right": 0.97, "bottom": 0.84 },
  "hinge": "left",
  "eyes": [[0.52, 0.28], [0.84, 0.28]],
  "eye_size": 0.075,
  "eye_style": "googly",
  "tint": "#ffffff",
  "outline": "#7dff6a",
  "shot_color": "#b7c4b0",
  "enraged": { "movement": "dive", "attack": "laser", "speed_mult": 1.3, "attack_rate_mult": 1.4 }
}
```

Positions (`jaw`, `eyes`) are fractions of the picture's width and height, from 0 to 1. `eye_size` is a fraction of the width. `height` is the head's on-screen height in pixels.

| Field | Options |
|---|---|
| `movement` | `march` (classic invader), `sine` (bobbing), `teleport`, `orbit`, `dive` (swoops at you), `bounce` (DVD logo) |
| `attack` | `none`, `spit`, `spray` (fan of five), `laser` (eye beams), `minis` (little chasing copies), `rain` (chunks fall from the sky) |
| `eye_style` | `googly`, `pupils` (pupils only, drawn over the picture's own eyes), `none` |
| `hinge` | `left`, `center`, `right` |

## Project layout

```
heads/                 built-in heads (picture + JSON each)
scenes/                main, menu, game and designer scenes (thin; most set-up is in code)
scripts/
  autoload/game.gd     head library, screen switching, scores, input map
  autoload/sfx.gd      music + a tiny synth that generates every sound effect
  game/head_def.gd     the head data format (JSON <-> HeadDef)
  game/head.gd         the cut-out puppet: jaw, eyes, hit flash, enrage
  game/head_moves.gd   movement patterns
  game/head_attacks.gd attacks
  game/player.gd, mini_head.gd, shatter.gd
  screens/             menu, fight and designer screens
  ui/                  theme, rig editor canvas, image tools
shaders/               synthwave backdrop, CRT filter, head and mouth shaders
tests/smoke_test.*     a bot that plays every head and exercises the designer
```

### Adding a new behaviour

- **Movement:** add a `_yourmove(h, dt)` function to `scripts/game/head_moves.gd`, register it in `STEPS`, and add the name to `HeadDef.MOVEMENTS` (and `MOVEMENT_INFO`).
- **Attack:** the same in `head_attacks.gd`, using `ATTACKS`, `COOLDOWNS` and `HeadDef.ATTACKS` / `ATTACK_INFO`.

It then appears in the designer's dropdowns automatically.

### Changing the sound effects

Every sound is a recipe in `Sfx._build_sounds()`: a start and end pitch, a waveform, noise, vibrato and decay. Tweak the numbers to taste. There are no sound files involved.

## Testing

A bot plays each built-in head, then uses the designer to make, save, fight and delete a new head:

```bash
godot --headless --path . --fixed-fps 60 res://tests/smoke_test.tscn
```

It exits with code 0 if nothing failed. To save screenshots as well (this needs a real renderer, so leave out `--headless`), add `-- --shots=/some/folder`.

## Exporting

`export_presets.cfg` has presets for Windows, Linux, macOS and Web. Install the export templates (**Editor → Manage Export Templates**), then use **Project → Export**. The presets include `heads/*.json` so the built-in heads keep their settings. In the web build, pictures can't be loaded from disk yet, but everything else works.

## Credits

- Original game and heads: squidish
- Music: "City Lights Rushing By", from StockTune (carried over from the original game)
- Fonts: [Audiowide](https://fonts.google.com/specimen/Audiowide) and [VT323](https://fonts.google.com/specimen/VT323), both under the SIL Open Font License 1.1
