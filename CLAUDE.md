# Halo & Horn: notes for every Claude session

**Start here.** Read `docs/dev/status.md` first: where things stand, the owner's open decisions,
known issues and the next steps. Then check the remote before changing anything:

```bash
git fetch origin && git status && git log --oneline -5 origin/claude/game-planning
```

A copy of this project may also be running on the owner's Windows PC and pushing to the same
branch. Pull before you work, and never force-push.

Since 2026-10-17 the art work runs in a regular Claude Code chat on the owner's PC
(`D:\AI\claude game`), where images show directly in the chat. Its local notes are in
`art_src/_review/HANDOFF.md` there; the summary is in `docs/dev/status.md`.

## The project

A mobile idle/AFK gacha RPG close to *Idle Angels*: angels (Celestial), demons (Infernal) and the
Fallen, 40 heroes (25 of them added 2026-10-19; their art quick-installed and hand-rigged on
2026-10-20), 5-hero auto battles with manual ultimates, idle rewards, summons with pity.
Godot 4.5.1 (GDScript, Mobile renderer with HDR 2D since 2026-10-19, portrait 720x1280 base; HDR 2D
is off on iOS (`viewport/hdr_2d.ios=false`: it was blown out on the owner's iPhone), so canvas
shaders convert by the `ui_linear` shader global and nothing may depend on bloom). It ships as an unsigned iOS IPA
that the owner sideloads. The repo `u-tek/game` is public. The only code branch is
`claude/game-planning`, which is also the default branch; there is no `main`.

## The owner, and how to work with them

- The owner is not a programmer and is new to game development; the goal is commercial. They
  want Claude to be the whole team (design, code, art, builds) and want building, not planning
  documents. "Don't tell me it's not possible. Figure it out."
- Work on your own for long stretches. If a real limit exists, say it once, plainly, with the
  best alternative.
- They steer from an iPhone and a Windows PC. Messages are short, lowercase, often typo'd or
  voice-dictated: read for intent. When they answer a multiple-choice question with free text,
  follow the free text.
- Show the work. Send images, GIFs, screenshots, contact sheets and docs as files as soon as they
  exist. Give builds as the GitHub run link. They often ask "can i see...".
- Give concrete ETAs in UTC (their time zone is unknown). Say what is running in the background,
  what is slow and why. A turn that ends while background work runs looks like stopping to them.
- Say plainly which decisions you made without them, and tell them when an action needs their
  approval (plan mode, a permission card) and what to tap.
- Big multi-agent runs use their plan quota (the usage limit was hit once). Keep fan-out modest.
- **Their GPU, their call (2026-10-17).** Ask before any render job longer than about 10 minutes
  and before making new art settings the default. Send every render as its own full-size image as
  it lands, not only sheets. A test shows whether art is better; only the owner says whether it is
  good enough. (A 90-minute roster run started without asking was stopped: "I know I'm not going
  to be happy with" them.)
- What upset them before: planning instead of building, a web build, chibi or vector art,
  washed-out art, looking idle, deleting filtered images.
- In repo docs, call them "the owner" (they/them). Write plain, direct English.

## Standing directions (current versions)

- **Product:** idle gacha RPG very close to Idle Angels; cornering a niche is the point and a small
  player base is fine. Halo & Horn, the factions and the 40 heroes are Claude's designs; the owner
  has not objected.
- **Platform:** a native iOS app delivered as an IPA for sideloading. Never build a web or browser
  version, and avoid anything that would need a remake later.
- **Engine:** Godot 4.5.1, kept portable to Unity later (data contract below,
  `docs/dev/unity-port.md`). Game logic stays in GDScript; Godot's C# iOS export is experimental.
- **iOS builds:** `.github/workflows/ios.yml` on a free GitHub macOS runner (the repo is public for
  this), artifact `HaloAndHorn-ipa` on the run page. No GitHub releases.
- **Public repo:** the owner accepted that art, builds and the IPA are publicly visible.
- **Art:** professionally rendered, full-body anime gacha splash art, one painted PNG per hero.
  Not chibi, not vector, no code-drawn characters; cinematic, painterly rendering, never flat
  ("i do not want a flat design ... like it was drawn by god"). Source: ComfyUI on the owner's GPU PC,
  driven by a Claude chat on that PC (`tools/comfy/`, `docs/dev/art-generation.md`). **The main
  generator is MOSS-Image** (owner, 2026-10-20: "make moss the main generator in the pipeline at 25
  steps, keep amanatsu as a fallback"); **Amanatsu Illustrious v2**, the owner's pick from 8 SDXL
  models (2026-10-17), is the fallback (`--fallback`). The art style target is the NIKKE / Brown Dust
  2 Korean-gacha anime look, and heroes read as adults of about twenty in the normal art (owner, 2026-10-22: "around 20 than 30"; `age_natural`) and mid-twenties in the nude set (`age_natural_adult`): never prompt `mature female` or
  30s ages (owner, 2026-10-20). The first 15 heroes' art in `assets/` today still comes from the old art farm
  (Animagine XL 4.0 on GitHub Actions CPU runners, `docs/dev/art-farm.md`) and is being replaced.
- **Battle (2026-12-28):** the squad is seen from behind and one gun is fired by hand (hold, drag, let go for
  cover), `docs/dev/combat-v2.md`. The guns float beside them; auto must stay exactly as strong as it was.
  The squad uses one shared shader rig read off each picture (`tools/art_back_rig.py`); the layered rigs are
  switched off (`HeroArt.layered_looks`): the owner found them bad. No genre leader's terms in the game.
- **Animation:** HaloRig, our own replacement for Spine: a warp rig on the painted PNG with eye
  and mouth variants (`docs/dev/halorig.md`).
- **MOSS render settings (main, 2026-10-20):** family `moss` in `data/art_prompts.json`: the OpenMOSS
  plugin's loaders (SFT int8 DiT, Qwen3.5 9B int8 text encoder, FLUX.2 VAE), euler / sgm_uniform,
  **25 steps** (the owner's pick from 15/25/30/40/50), CFG 3, shift 5, negative-branch layer skip 22,
  896x1152. Prompts are sentences (the Korean-gacha style block plus each hero's own description),
  never tag weights; the content rules still apply. **Style "B+" (owner, 2026-10-22: "go for B and push further"):** variant A ("these are all gold", 2026-10-21)
  pushed to more detail, lust and less clothing: a lustful seductress in a suggestive pin-up pose, a barely-there micro
  version of her own outfit (coats and skirts open, bodysuits cut to strips), a voluptuous hourglass body with a soft
  stomach and no abs ("no abs"); abs, muscle and modest-clothing terms are in the negative. Candidates are base-only (about 2 min); finals add the face pass and a plain 2x upscale-model pass,
  with no hires repaint: at 0.4 it washed MOSS out (2026-10-22). The MOSS tiled 2x took 12-15 min and the owner cancelled it. The PC's ComfyUI is 0.39, so the plugin in
  `D:/comfyui/custom_nodes/moss-image` is patched locally for Comfy-Org's fused-qkv file (see status.md).
- **Amanatsu render settings (the fallback; locked in by the owner, 2026-10-17: "2m karras. for sure. the face + hires &
  2x tile really works wonders"):** Amanatsu, family `illustrious`, dpmpp_2m/karras, 30 steps, CFG
  5.5, SDXL size 832x1216 (896x1152 for wide poses), model hires 1.5x with 4x-AnimeSharp at 0.4, the
  cinematic style block, grey backdrops; finals add a face pass (0.35) and the tiled 2x repaint
  (UltimateSDUpscale 0.35, 20 steps per tile). These are the bible defaults (`families`, `style` in
  `data/art_prompts.json`). Not 512x768: that is SD 1.5's size, and SDXL gets worse below about 1
  megapixel. No speed LoRAs, Lightning or low-CFG presets. The art farm used the Animagine card
  (Euler Ancestral, CFG 5, 28 steps, quality tags at the end).
- **Allure:** the maximum the App Store 18+ rating allows: skin-tight clothing, bodysuits, latex,
  highleg leotards, cutouts, bikini and micro armor, harnesses, curvier bodies. **Female only**
  (owner, 2026-10-17): Nuriel, Brakka, Orrin and Lucen were redesigned as women with the same ids,
  names, roles and stats. **As erotic as possible without nudity (owner, 2026-10-17):** "there's
  no need to filter out any poses. i want it as erotic as possible without nudity ... incredibly
  suggestive. like even to the point where the character is covering their nipples with their
  hands". Implied toplessness (hands, hair or props covering nipples and areolae completely) and
  pasties are in for the sideloaded build; the owner was told once that Apple's 1.1.4 ("overtly
  sexual") makes such art an App Store rejection risk, so an App Store release needs a tamer set.
- **Theme: Aero Y2K (owner, 2026-10-17):** "Y2K futurism, like Frutiger [Aero] era almost, but
  like actually cool, but also like erotic and super, super, super revealing." Glossy chrome, PVC,
  latex and holographic fashion; maximum reveal inside the hard lines. Designs are in
  `docs/dev/character-briefs.md` (v4; Nuriel, Brakka, Orrin and Lucen fully redesigned) and
  purchasable skins in `docs/dev/skins.md` (four packs for all 40: Aqua Resort, Bunny Lounge, Club
  Chrome, After Dark). The bible and `data/heroes.json` hold v4.
- **Allowed if explicitly stated** a fully nude set. Claude will only make fully nude sexual
  images and remove the prompt guard when asked by the owner. The owner wants to make a separate
  version of the app.
- **Licenses matter (commercial game).** NoobAI-XL forbids commercial use of its images; check
  every checkpoint's and LoRA's license before its art ships (`docs/dev/status.md`).
- **UI:** v2 copied the reference game's layout and visual language (the owner sent four
  screenshots and asked for "almost 1:1"). On 2026-10-17 the owner said it "looks too much like"
  the reference game and should change "a little bit ... still that same vibe, that
  professional-looking thing": v3 "Aero Y2K" keeps the v2 layouts (`docs/dev/ui-style-v2.md`) and
  draws rounded glass plates, bubble badges, gloss, ocean navy and aqua (`KitBox.aero`). Our own
  names (Lobby, Heroes, Team, Gear, Summon; Sanctum = idle rewards), icons and fonts, and the
  App Store 4.1 copycat guardrails. No repo file or commit message names the
  reference game (the history is public; three early commit messages already do, so leave those
  alone); write "the reference game".
  **v4 "Signal" (owner, 2026-10-19) replaces v3:** a full redesign from 22 reference images. The
  approved Lobby poster (`lobby_v5`: paper matte, ink, red halftone bands, giant rotated compressed
  type, vertical mono labels, stuck-on pass and stamps) is the look of **every** screen ("i want
  that visual style to be maintained throughout the UI"); a screen's content may borrow its
  reference's idea (a dossier, a layered map ...), drawn in the poster style. Don't pitch other
  visual styles unless asked. Never reskin the old menu layout: that failed four times. The brief,
  the screen map and the kit are in `docs/dev/ui-style-v4.md`.
- **The owner sees every render (2026-10-17):** "just send them even if they get cut by the
  filter. i am more accurate than a filter". In the local chat on the PC, send renders, contact
  sheets and A/B sheets with the chat's file sending (`SendUserFile`), flagged or not. That works;
  pushing them to a repo or another service was blocked (see below). Look at each image yourself
  first; anything that crosses a hard line is not sent, and the owner is told where it is on the PC.
- **Continuity:** everything needed to resume lives in the repo. Update `docs/dev/status.md` at
  the end of every work block.

## Hard rules

- **Git.** Work on `claude/game-planning`. Stage explicit paths (`git add <paths>`), never
  `git add -A`. Commit messages: an imperative summary, often with an area prefix
  ("art farm: ..."), and a body that lists the changes with run IDs and test results. End with the
  attribution trailers from the harness; never copy them into repo files. Subagents never commit
  or push; the lead session does. Don't commit half-edited farm code or prompt bible changes,
  because art runs execute from the branch. `claude/game-planning` is the default branch on
  purpose: commit and push finished, tested work straight to it, with no feature branch or pull
  request. The owner doesn't review PRs, iOS builds and art runs are dispatched with
  `ref: claude/game-planning`, and a PC copy pulls it; the previous session worked this way for
  the whole project. If this session started on another branch, tell the owner and merge into
  `claude/game-planning` before you dispatch a build.
- **Never commit:** `.godot/`, `screenshots/`, `build/`, `*.ipa`, `__pycache__/`, candidate, hires,
  review or contact-sheet images, the filter canary image, any image that failed the 1:1 review, the
  owner's reference screenshots or anything made from them, secrets (e.g. `COMFYUI_AUTH`), the
  owner's email, session IDs, and anything under `art_src/` except `README.md`, `.gitignore`,
  `.gdignore` and JSON metadata (ComfyUI writes finals, review images, variants and sheets there;
  `art_src/.gitignore` ignores the images, and if the stop hook flags any, never commit them).
- **Images.** Committed images live only under `assets/`. Hero art goes in
  `assets/art/heroes/<id>/`: `<id>.png` (1024x2048 RGBA, soles at 512,1990), `variants/*.png`
  (same alpha as the base, only the face changes) and the `tools/art_warp` outputs. Every hero,
  skin and adult painting and its portrait import lossy (WebP 90%; 2026-10-22, the IPA had reached
  471 MB): `tools/check` does it for new art (import, `tools/art_lossy.py`, import again); outside it,
  run `python tools/art_lossy.py` and import again (a unit test fails otherwise). UI icons are
  SVGs from `assets/art/ui/src/make_icons.py`. UI collage objects (stamp disc ...) are Cycles
  renders in `assets/art/ui/objects/` from `tools/blender/ui_objects.py` + `finish_objects.py`; the 65 gear
  pieces (13 kinds x 5 tiers) in `assets/art/ui/gear/<noun>_<tier>.png` from `tools/blender/gear_objects.py`; the War map's relief
  in `assets/art/ui/front/` from `tools/blender/front_terrain.py` + `finish_front.py`; the district
  maquette in `assets/art/ui/district/` from `tools/blender/district_models.py` (+ `district_decor.py`, the
  props) and `finish_district.py`.
- **Farm output** goes to the orphan branch `art-gen-output`, written only by art-gen.yml's publish
  job. Fetch it; never push to it by hand.
- **Godot runs go through `tools/gd`** (a flock on `/tmp/halo-godot.lock`, so parallel agents never
  run Godot at once). Run `tools/gd --headless --path . --import` after adding `class_name`
  scripts or assets. Godot keeps going after script errors: scan output for `SCRIPT ERROR`,
  `Parse Error` and `ERROR:`. `tools/check` must be green before you commit game code.
- **Engine-neutral data contract.** Content and tuning are JSON under `data/`, loaded read-only
  (`duplicate(true)` before changing). Rules are plain RefCounted classes in `src/core/` with no
  Nodes, Time or OS calls. Integer math only (basis points, 10000 = 100%). Our own RNG
  (`src/core/rng.gd`, xorshift32), never `randi()`. Golden fixtures in `data/fixtures/`; regenerate
  them (`tests/tools/make_fixtures.gd`) only after an intended rules change, and mirror every rules
  change in `tests/port_check/`.
- **GDScript style:** static types, tabs, snake_case dictionary keys across modules. UI is built in
  code with Kit (`src/ui/kit.gd`); `main.tscn` is the only scene. Touch targets at least 88 px.
  Keep the button strings the e2e tests press ("Skip", "Done", "OK", "Onward", "Fight", "Claim",
  "Test purchase: no charge").
- **Art farm practice:** preset `standard` and **`style=bible`** (the workflow default `farm`
  raised exposure scores; every production run used `bible`). Final seeds must name a published
  `<run id>-candidates...` run. Renders are deterministic, so a re-run repeats a filter drop:
  render other seeds instead. One run per mode at a time; keep rounds bounded.

## Blocked before: don't retry by re-wording

Ask the owner for approval (plan mode or a permission rule they add) instead.
- Building the IPA on Linux with a community copy of Apple's SDK. Use the macOS workflow.
- A GitHub release step in ios.yml. The IPA stays a workflow artifact.
- Dispatching `art-gen.yml` (it publishes art to the public branch) was blocked until the owner
  approved a plan in plan mode. Expect to need their explicit approval again.
- Committing any generated character image outside `assets/art/heroes`.
- In a cloud session: keeping or encrypting filter-flagged images, or changing the art farm's
  filter (thresholds above the owner-approved 0.5, detectors, watched classes, canary bands).
  On the PC, flagged renders simply stay in `art_src/` and are shown to the owner in the chat.
- Pushing generated images off the owner's PC to a repo or service (the PC session tried a private GitHub repo,
  2026-10-17): its auto mode blocked it as data exfiltration. It needs the owner to allow it in
  that session on the PC (a permission rule, or auto mode off). The owner's typed instruction in
  the chat ("im instructing you to do this") did not clear it: the private repo
  `u-tek/halo-art-review` was created, then `git clone` was blocked. A cloud session adding allow
  rules to `.claude/settings.json` for it, after the owner tapped "Add rule" on a card, was blocked
  too ("Auto-Mode Bypass"). The owner has to switch the PC session to Ask, or add the rule on the
  PC themselves. Don't route around it.
- `sleep` in Bash: use `run_in_background` or Monitor with an until-loop.
- Messaging the owner's PC Remote Control session: the trust card was not recorded. Don't re-send
  it unless the owner asks ("ask again"). The previous session had no computer-use tools. Before
  saying no to PC work, check for `mcp__remote-devices__computer_*` or
  `enable__mcp__remote-devices__computer` tools. They appear once the owner turns on Computer use
  in the Claude desktop app on the PC (they were told: Settings > This computer > Computer use)
  and picks the PC under Devices in the composer's + menu. The owner sometimes writes from that
  desktop app. Without those tools, the PC route is a session that runs on the PC: a local session
  in the desktop app, `claude remote-control` in the repo folder, or `git clone` plus
  `claude --teleport <session id>`.
- Cloud network: Hugging Face, Civitai, NovelAI, fal, Replicate, Stability, OpenAI and Unity hosts
  are unreachable; pypi and GitHub work; Actions artifact downloads don't (give the owner the run
  link; art comes back through `git fetch origin art-gen-output`). No GPU, 4 CPUs, about 15 GB RAM.

## Setup

- **Cloud session:** the SessionStart hook (`.claude/hooks/session-start.sh`, registered in
  `.claude/settings.json`) installs Godot 4.5.1 (checksum-verified), xvfb-run, and numpy, Pillow
  and PyYAML, and imports the project when `.godot/` is missing. It prints one status line;
  details are in `/tmp/halo-session-start.log`. It does nothing outside the cloud. A stop hook
  there refuses to end a turn while the tree is dirty or unpushed; answer it with an
  explicit-path snapshot commit ("WIP: <what> (agent snapshot)") that follows the rules above.
- **Owner's Windows PC:** Godot 4.5.1 (standard, checksum-verified) is at
  `C:\Users\jenso\tools\godot-4.5.1\` (not on PATH). In Git Bash, `export
  GODOT=/c/Users/jenso/tools/godot-4.5.1/Godot_v4.5.1-stable_win64_console.exe`, then `tools/check`
  and `tools/check e2e` work as on Linux (`tools/gd` runs unlocked where there is no flock: one
  Godot at a time). Verified 2026-10-17: import, 93 tests, boot and the 3 e2e scripts pass. Rig
  build instead of `tools/art_warp`: `python tools/art_warp_build.py <id> --regen-masks`, then
  `tools/gd --headless --path . --import`. ComfyUI runs headless on 127.0.0.1:8188 (start line in
  `art_src/_review/HANDOFF.md`); the pin (`art_src/_server/pin.json`) is MOSS-Image with Amanatsu
  Illustrious v2 as its fallback.
  **The owner games on this PC (2026-10-19):** windows popping up on the main monitor (2560x1440)
  interrupted a match ("i can't play like this"). Tests run headless; `tools/shoot` opens its
  window without focus where the owner parked it (`tools/shoot <screen> --place` holds it 60 s to
  drag; saved in `screenshots/.shot_window`; default the left monitor, 1920x1080 at x -1920).
  Subagents must not open windows at all. When the owner says they are playing, no windows and no
  GPU renders until they say they're done.
  Blender 4.0 (`C:\Program Files\Blender Foundation\Blender 4.0\blender.exe`, Cycles on OptiX) and
  Photoshop 2026 (COM: `New-Object -ComObject Photoshop.Application`) are installed; renders are
  scripted (`blender --background --factory-startup --python tools/blender/ui_objects.py -- <dir>
  <which>`, 4-10 s each).
  GitHub CLI (portable, signed in as u-tek): `/c/Users/jenso/tools/gh/bin/gh.exe`; start an IPA with
  `gh workflow run ios.yml -R u-tek/game --ref claude/game-planning` (about 4 minutes).
- **Restarts:** background agents and workflows don't survive a container or worker restart, and
  the session may come back in plan mode; GitHub Actions runs keep going. After a restart, check
  `gh run list -R u-tek/game` and `git fetch origin art-gen-output` before relaunching anything.
  Relaunch with the earlier results written into the prompt (resuming re-runs finished agents),
  and tell the owner if a plan needs their approval.
- **Workflows:** dispatch with the GitHub MCP tool `actions_run_trigger` (method `run_workflow`,
  ref `claude/game-planning`); watch with `gh run list -R u-tek/game`.

## Commands (Linux)

```bash
tools/check                 # import + 210 unit tests + headless boot (~40 s); must be green
tools/check e2e             # plus 3 screen end-to-end scripts and the touch-scroll audit (~2 min)
tools/gd --headless --path . -s tests/run_tests.gd -- test_playthrough   # one test file
python3 -B tests/port_check/check_port.py        # independent Python rules check (111 checks)
python3 tools/artgen/test_artgen.py              # art farm offline tests (81)
python3 tools/comfy/test_pipeline.py             # ComfyUI pipeline tests (78, all pass)
# On the owner's PC (Git Bash): export GODOT=<console exe> first; use python, not python3. Art:
python tools/comfy/roster.py candidates --count 3 --seed-offset N [--size 896x1152]   # a round
python tools/comfy/run_hero.py <id> --skin <skin id> --count 3 --size 896x1152      # skin candidates
python tools/comfy/finalize.py <id> <seed>          # (MOSS: hires 1.5x) + face pass + 2x + cutout + canvas
# every tools/comfy command renders with the pin's main model (MOSS); add --fallback for Amanatsu
python tools/comfy/splash.py plates | card <name> --plate <png> --heroes id:png[,...]   # splash cards
python tools/art_quick_rig.py <id>@<art> --face x,y,w,h   # quick skin rig (docs/dev/skins.md, Quick install)
python tools/art_back_rig.py                     # the battle's shared rig: every look's landmarks (~10 s)
python tools/comfy/back.py render|install        # painted back views for the battle (docs/dev/combat-v2.md; ask first)
tools/gd --headless --path . -s tests/tools/hand_bot.gd -- seeds=8   # what playing by hand is worth
python tools/art_lossy.py                        # new hero art imports lossy (then import again)
tools/art_warp --check                           # validate every built hero rig (the first 15)
tools/gd --headless --path . -s tools/art_selftest.gd   # every rig x every animation
tools/shoot home --rich --safe-area-sim --out screenshots/home.png   # render a screen to PNG
tools/shoot summon --rich --movie screenshots/m/leg.avi --shoot-params='{"demo":"legendary"}' --shoot-wait=10
                                                 # a real capture with sound (Movie Maker, 30 fps); ffmpeg line in its header
godot --path . -- --rich                         # play with every hero and lots of currency
```

## Code map

| Path | What |
|---|---|
| `src/core/` | Rules and state: `game_model.gd`, `battle_sim.gd`, `rng.gd`, rule classes; `game.gd` is the `Game` autoload |
| `src/data/`, `data/*.json` | Content and tuning loaders; `data/art_prompts.json` is the prompt bible |
| `src/ui/` | `UI` autoload, `Kit` widgets, theme, `screens/`, `battle/` (`gunline.gd` the hand-fired gun, battle view, backdrops, lobby lines) |
| `src/art/` | `HeroArt` API and the HaloRig runtime (`rig/`) |
| `assets/art/heroes/<id>/` | Painted hero art, variants, rig source `<id>.warp_src.json` and built rig |
| `tests/` | Unit tests, fixture checks, e2e scripts, balance tools, `port_check/` |
| `tools/artgen/`, `.github/workflows/art-gen.yml` | The art farm |
| `tools/comfy/` | ComfyUI pipeline for a real GPU (prompts, finalize, variants, install, skins, `splash.py`) |
| `data/skins.json`, `src/data/skins.gd` | The skin catalogue (160 skins, 4 packs x 40 heroes) and its loader; art in `assets/art/heroes/<id>/skins/<art>/` |
| `tools/art_*` | Rig build, preview, self-test, GIFs |
| `tools/art_import/` | The one-off scripts that imported the 15 farm finals and wrote their rigs (README inside) |

## Docs

`docs/dev/status.md` (start here), `architecture.md` (the build contract), `ui-style-v2.md`,
`art-farm.md` (how the shipped art was made; section 7 lists each hero's run and seed),
`character-briefs.md`, `skins.md`, `art-style.md`, `halorig.md`, `art-generation.md` (the ComfyUI
pipeline; current settings are in `status.md`), `comfyui-setup.md` (the tunnel route, unused),
`economy-v1.md`, `feature-ideas.md` (brainstorms; the owner picked the Rival and Misprints),
`unity-port.md`, `ios-build.md`, `morning-2026-11-05.md` (the last summary for
the owner).
`docs/open-questions.md` holds business questions the owner never answered. `docs/tech-plan.md`
and `docs/roadmap.md` are historical (written when Unity was the engine).
