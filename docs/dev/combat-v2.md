# Combat v2: the squad from behind, a gun in your hands

Built 2026-12-28. The owner: "i want the final fighting overhaul we were talking about. lets revisit the
rigging, find a way to make it faster, and make the fighting like NIKKE". It replaces the front view of
`combat-v1.md` (Souls, Charm, the ultimate close-up, Encore, Spotlight and Mark all stay). Earlier the owner
said what draws them there: the back view, hands-on shooting and cinematic ultimates, without it feeling
like a rip-off. So the camera and the feel are of that kind; the guns, the words and the look are ours.

## What the player does

| Input | What happens |
|---|---|
| Nothing | The squad fights by itself, seen whole. Auto battles are bit for bit what they were |
| Finger down on the field | Takes the lead heroine's gun; the camera pushes in on her; she fires while it is held |
| Drag | Moves the sight (a drag moves it by 1.55 times the finger) |
| Let go | She ducks behind her cover (half damage) and reloads; 1.8 s untouched = auto again |
| Tap a heroine, or her card while it isn't full | Takes her gun, with the Spotlight |
| Tap a full card (a second finger works while firing) | Her ultimate |
| Tap a foe | Marks her for the team |

- **Weak point:** the diamond on each foe's chest: more damage per hit. A foe about to cast shows a closing
  ring there: a second of hits on it is a **BREAK**: her ultimate is lost and she is stunned for 2 s.
- **Full Chorus:** the third ultimate of a chain cast by hand (Encore): the squad's light turns gold, ATK
  +25% for 8 s. BREAK and Full Chorus are our names; don't use the genre leader's terms in the game.
- **Guns by role:** striker rifle (30 rounds), guardian scatter (8), assassin rail (6), caster mortar (5,
  splash), support needler (50). Numbers: `gunner` and `chorus` in `data/battle.json`; exact rules in
  `unity-port.md` 7.3b.

## Floating guns

Nobody holds a gun: Halo guns (pearl, gold, a halo at the muzzle, wings), Horn guns (gunmetal, horns) and
Fallen guns (violet, half a halo, one horn, one wing) hover at each heroine's shoulder. It suits angels and
demons, and it is why one light rig is enough: no hands, no grips, no weapon art per heroine.
15 guns and 3 covers: `tools/blender/guns.py`, `tools/blender/finish_guns.py` -> `assets/art/ui/guns/`.

## The fast rig (one for everybody)

`python tools/art_back_rig.py` reads ten landmarks (crown, chin, shoulder, waist, hip, knee, soles, the
spine, her width, her hair colour) off every look's picture: **all 200 looks in about 10 seconds**, no
hand-made masks, no repainting -> `data/back_rigs.json`. One shader (`src/art/back_figure.gdshader`, driven
by `src/art/back_figure.gd`) poses any of them: breath, sway, lean to the aim, duck, recoil, trailing hair
and cloth, rim light and muzzle light. New art needs one run of the script; `tests/unit/test_back_view.gd`
fails when a look is missing.

Until a heroine has a painted back view, her front painting stands in: mirrored, in shadow against the
field's light, with the back of her hair drawn by the shader in her own colour.

**Painted back views (not made yet; the owner's GPU, about 2 min each, about 80 min for all 40: ask first):**

```bash
python tools/comfy/back.py prompts                    # read them; renders nothing
python tools/comfy/back.py render --count 1           # stop and resume any time
python tools/comfy/back.py install --first            # or <id>:<seed> picks; also re-reads the landmarks
tools/gd --headless --path . --import
```

Try two or three heroines first (`--heroes uriela,noctaire,mordessa`) and show the owner. The job has only
been dry-run: its prompts and settings have not met the GPU.

**The layered rigs are off** (`HeroArt.layered_looks`): the owner found them bad on 2026-11-08. Nothing was
deleted; `true` brings the seven back. They never show in a battle (their cut parts drift apart in a swing).

## Is playing worth it, and is idling still fine?

`tools/gd --headless --path . -s tests/tools/hand_bot.gd -- seeds=8 [stage=24]` finds the lowest level that
wins half the fights: on auto, by a player who shoots the nearest foe, by one who aims well, and so on.
2026-12-28, 8 seeds:

| Stage | Auto | Nearest foe | Aims and breaks | All by hand |
|---|---|---|---|---|
| 1-7 | 24 | 18 | 24 | 24 |
| 2-5 | 60 | 56 | 51 | 50 |
| 3-5 | 79 | 72 | 67 | 66 |
| 4-7 | 109 | 100 | 90 | 90 |

A hand never needs a higher level than auto, and is worth up to about 17% of the levels (25% on 1-7). Auto
is unchanged, so the pacing and the stage calibration still hold.

## Code

| File | What |
|---|---|
| `src/ui/battle/gunline.gd` | The camera, the sight, the input and the figures' places |
| `src/ui/battle/gun_rig.gd`, `fire_layer.gd`, `sight.gd` | A floating gun; tracers, shells, sparks; the sight and the BREAK rings |
| `src/ui/screens/battle_screen.gd` | Events to picture and sound, the header and the cards |
| `src/core/battle_sim.gd` | `take_gun`, `set_trigger`, `set_aim`, BREAK, Full Chorus |

Debug shots: battle `{"hand_demo": true}` (a gun plays itself), `{"break_demo": true}`,
`{"chorus_demo": true}`; `{"mode": "champion"}` swears to Heaven first on the throwaway save.
