# Minigun game (working title undecided)

4-player co-op PvE horde shooter in Godot 4. A squad of sincere 80s action heroes hip-fires an M60 down CERN's LHC tunnels at comical human henchmen, chaining kills into combos that charge a personal aura meter, spent as one full-power cinematic blowout. Straight-faced absurd.

This folder is the whole project: design docs, the Godot project, and the tuning data that connects them. Title shortlist and every other locked decision live in `docs/00-canon.md`.

## Folder map

```
minigun-game/
├── README.md                  you are here
├── CLAUDE.md                  project memory for Claude Code (hard rules, engine rules)
├── docs/
│   ├── 00-canon.md            single source of truth; wins every conflict
│   ├── 01-decisions-log.md    every director correction; add a row for each new one
│   ├── 02-gdd.md              game design document
│   ├── 03-systems-spec.md     engineer-ready spec: state machines, formulas, tunables, events
│   ├── 04-level-design.md     MVP 3-section run, room by room, maps and wave tables
│   ├── 05-art-direction.md    NOT locked: 19 rendering styles, shortlist of 3, character rules
│   ├── 06-audio.md            sound palette and mix rules
│   ├── 07-ui-hud.md           every HUD element and state
│   ├── 08-narrative-and-voice.md  setting, squad, villain, one-liner library, draft henchman VO
│   ├── 09-roadmap.md          milestones M0-M6 and the first-week plan
│   ├── 10-open-questions.md   undecided items with options and recommendations
│   ├── 11-references.md       reference games, films and maps, and what to take from each
│   └── 12-parked-ideas.md     not canon; available later
├── godot/                     Godot 4 project (owned by the engineering worker)
│   └── data/
│       ├── tuning.json        every gameplay number; read by the Tuning autoload
│       └── upgrades.json      the 16 upgrade cards
└── studio-hq/                 admin panel that edits/exports tuning.json (owned by another worker; may not exist yet)
```

Precedence when documents disagree: `00-canon.md` → `01-decisions-log.md` → `godot/data/*.json` (numbers) → everything else.

## Start tomorrow in Claude Code

### 1. Open the Godot project

1. Install **Godot 4.3 or newer** (standard build; .NET is not needed, the project is GDScript).
2. Launch Godot → Project Manager → **Import** → select `minigun-game/godot/project.godot` → Import & Edit.
   - If `project.godot` does not exist yet, choose **New Project**, point it at the existing `minigun-game/godot/` folder (keep `data/` as is), renderer **Forward+**.
3. Check Project → Project Settings → Autoload lists `Tuning`, `Events`, `RunState`. If not, Claude Code's first job is to add them.
4. Press F5. Until M0 lands there may be nothing to play; that is expected.

### 2. Open Claude Code

```bash
cd minigun-game
claude
```

Claude Code loads `CLAUDE.md` automatically. That file carries the hard rules, so you do not need to repeat them.

### 3. First prompt (paste as is)

```
Read CLAUDE.md, docs/00-canon.md, docs/01-decisions-log.md, docs/03-systems-spec.md and docs/09-roadmap.md, then godot/data/tuning.json and upgrades.json.

We are starting milestone M0 ("M60 feels great against dummies in a grey-box tunnel"). Do this:
1. Inspect godot/ and tell me in five lines or fewer what already exists.
2. Make sure the autoloads Tuning (loads res://data/tuning.json, dotted key access, no hardcoded gameplay numbers anywhere else), Events (signal bus, signal names from docs/03-systems-spec.md) and RunState exist and are typed GDScript.
3. Build the M0 slice: a 40 m grey-box service tunnel, a player controller with a swappable first/third-person camera rig, the M60 (hipfire only, 600 rpm, spread, recoil kick, brass ejection, unlimited ammo, no spin-up), and 20 static target dummies that die in one hit and ragdoll.
4. Run the project headless to check it parses, fix any errors, then give me a short list of what to playtest and which tuning keys to try first.
Do not add any heat, ammo, banking or ADS mechanics. Stop after M0 and wait for my feel review.
```

### 4. Daily loop

- Tune numbers in `godot/data/tuning.json` (or Studio HQ once it exists), never in code.
- When you correct a design idea, tell Claude Code; it adds a row to `docs/01-decisions-log.md` so the correction sticks.
- Follow the build order in `docs/09-roadmap.md`. If M0 does not feel great, stop and fix it before anything else.

## Live tools

See `LINKS.md` for Studio HQ, the Rendering Lab and the Design Lab.

## Prototype status

The Godot 4 grey-box (`godot/`) is verified headless on Godot 4.3 and 4.5: clean import, zero script errors, `tests/smoke_test.gd` passes 62 checks, and an autopilot bot (`-- --autopilot`) plays the full 3-section run. See `godot/README.md` for controls and known gaps. Extra numbers the prototype needed are in `godot/data/tuning_ext.json`.
