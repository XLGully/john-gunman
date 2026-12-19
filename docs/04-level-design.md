# Level design: MVP run

Three short sections, an upgrade pick between each, about 15-20 minutes for a 4-player squad. Built from the canon grey-box: entry → tight corridor → two-tier release room with a maintenance flank loop overhead → blast-door corridor → vertical corridor down → bridge-over-void room → curved pipe → finale cavern.

## Rules every room follows

- **Medium corridors.** Not cramped, not too open (open makes it too easy). Corridors 4-6 m wide; rooms no wider than about 40 m of usable floor. Long sightlines (25-50 m) plus a few snaking chokepoints.
- **Lots of bullets.** Long lanes for M60 fire, enemies stacked in depth, destructible temporary cover (crates, barricades, desks) that the squad shreds.
- **Every chokepoint has an explosive.** Red barrels, gas cylinders, cryo coolant tanks, transformer boxes (`props.*`: 40 hp, 4 m, 200 damage, 0.15 s chain).
- **Enemies come from ahead, flanks and above.** Every wave uses at least two directions; most use three.
- **Smoke builds up** through a heavy wave (intensity 4-5) and clears in the lull.
- **Movie-fight pacing**: approach → telegraphed trigger → escalating fight → a real lull (`waves.lull_s` 6.0 s minimum; authored lulls below are longer) → advance.
- **Triggers**: clear-plus-advance by default (`CA`); position triggers (`POS`) for scripted ambushes.
- Live cap `waves.max_alive` = 40; spawn cadence `waves.spawn_interval_s` = 0.35 s. Wave sizes below are for 4 players (scale per `03-systems-spec.md` §8).
- Players cannot fall into the void (player-only edge collision, assumption); henchmen can and should.

## Map legend

```
#  + - |   walls            .  floor            ^  upper walkway / catwalk / gantry
P  player start             C  cover (destructible unless noted)
X  explosive prop           G  weapon locker (drum grenade launcher)
V  air vent (ceiling drop)  H  maintenance hatch (conga line)
R  rappel point             L  ladder / fire pole (F)
D  side door                K  locker spawn (henchman bursts out)
Q  crate spawn              N  corner guy (pre-placed, already standing there)
T# trigger volume           B# blast door
~  void edge                =  bridge / walkway over void
s  destructible support     BP breach pod
```

## Classification signage ladder

| Where | Door marking | Joke / wayfinding role |
|---|---|---|
| Section 1 entry lift | `SECRET//NOFORN` | Feels serious. It is the lowest rung |
| Section 1 exit, blast door B1 | `TOP SECRET//SCI//ORCON` | First escalation; the squad is now above its clearance |
| Section 2 throughout (vertical corridor, beam pipe bulkhead, bridge far gantry) | `TS//SI-GAMMA//HCS//BIGOT LIST ONLY` | Marks the path; henchmen on PA: "you are not on the list" |
| Section 3 SAP corridor | `SPECIAL ACCESS REQUIRED - UNACKNOWLEDGED SAP` | The program officially does not exist |
| Section 3 blast door B2 | Fully redacted black bars, no text | The goal; the finale is behind it |

Each sign uses the same plate design with more lines and tape as it climbs, so the ladder reads at a glance. `Events.signage_seen(p, level)` fires the first time each is in view (PA or squad reaction).

---

## Section 1: Service tunnel (teaches the loop)

Goal: hold the trigger, see the combo climb, learn props, do a first cigar and a first handshake in the lull. Two exploding-prop clusters minimum. Three waves.

```
SECTION 1  SERVICE TUNNEL                                          flow -->

 1-A LIFT       1-B SERVICE CORRIDOR (4 x 30 m)
 +-------+     +-----------------------------------------+
 | P   P |     |  V           V              V           |
 |       |=T1==|      C    X X      C             X   C   +---+
 | P   P |     |  N                     D                    |
 +-------+     +--------------------------+--------------+   |
  SECRET//NOFORN                                       T2 |   |
                                                          |   |
 1-C TWO-TIER RELEASE ROOM (22 x 25 m; maintenance loop 3 m up)
     +----------------------------------------------------+---+
     | ^^^^^^^^^^^^^^^^ maintenance loop ^^^^^^^^^^^^^^^^^^^ |
     | ^ H     R             R              R         H    ^ |
     | ^    +----------+                +----------+       ^ |
     | L    | C   X  Q |      C   G     | Q   X  C |       L |
     | ^    +----------+                +----------+       ^ |
     | ^        C       X       K K        X       C       ^ |
     | ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ |
     +---------------------------+--T3--+--------------------+
                                 |      |
 1-D BLAST-DOOR CORRIDOR (Death Star style, 5 x 45 m)
     +-----------------------------------------------------------+
     | D     D     D     D     D     D     D     D               |
     |  X        C          T4           C          X X          B1
     | D     D     D     D     D     D     D     D               |
     +-----------------------------------------------------------+
                                     TOP SECRET//SCI//ORCON  (B1)
```

### Rooms

| Room | Size and shape | Beat | Cover and props | Spawn points |
|---|---|---|---|---|
| 1-A Lift | 8 x 8 m service lift | Arrival. Redacted briefing plays on the lift speaker (see `08`). Doors open on `T1` | None | None |
| 1-B Service corridor | 4 m wide, 30 m straight with a dogleg at the end | First fight. Long sightline teaches hold-and-walk | Pipe stacks, 3 crates; barrel pair mid-corridor (chain lesson), single barrel at the dogleg | `1b_vent_a/b/c` (ceiling), `1b_door_a` (side door), `1b_corner` (N) |
| 1-C Two-tier release room | 22 x 25 m, lower floor plus a maintenance loop walkway 3 m up around the perimeter, 2 ladders | First real crowd; enemies above on the loop, flank loop lets players push up and around | Two container blocks, scattered desks; 5 props incl. 2 inside the container blocks; weapon locker `G` on the floor centre | `1c_hatch_a/b` (loop level), `1c_rappel_a/b/c` (ceiling to floor), `1c_ladder_a/b`, `1c_locker_a/b` (K), `1c_crate_a/b` (Q) |
| 1-D Blast-door corridor | 5 m wide, 45 m, Death Star style: grey panels, lit strips, recessed doors every 5 m both sides | Ambush at the halfway point; doors on both sides make it flank-heavy | Two cover pillars; barrel near entry, barrel pair at the blast door | `1d_door_01..16` (side doors), `1d_vent_a/b` |

### Wave choreography

| Wave | Area | Trigger | Spawns (in order) | Composition | Intensity | Lull after |
|---|---|---|---|---|---|---|
| 1-1 | 1-B | `T1` CA (lift doors open) | `1b_corner` already present; `1b_vent_a/b/c` drops; `1b_door_a` at +8 s | 18 henchmen | 1 | 10 s; PA taunt; tutorial hint "Lull: light up" |
| 1-2 | 1-C | `T2` CA (enter room) | Floor `1c_locker`, `1c_crate` first; `1c_rappel_a/b/c` at +6 s; loop `1c_hatch_a/b` conga lines at +12 s; captain via `1c_ladder_a` at +18 s | 44 henchmen, 1 captain | 3 | 12 s; hint "Handshake: stand next to a teammate" |
| 1-3 | 1-D | `T4` POS (halfway, ambush) | Doors open in pairs from both ends inward, 3 per second; `1d_vent_a/b` behind the squad at +10 s; 2 captains from far doors at +15 s | 58 henchmen, 2 captains | 4 | 15 s before B1 opens; upgrade pick on B1 |

Section total: 120 henchmen, 3 captains.

---

## Section 2: Beam pipe and bridge over the void

Goal: vertical threats, a chokepoint under a gantry, and the set piece: crossing a bridge over a large hole while rappellers drop and henchmen get launched into the void. Signage: `TS//SI-GAMMA//HCS//BIGOT LIST ONLY`.

```
SECTION 2  BEAM PIPE / BRIDGE OVER THE VOID

 2-A VERTICAL CORRIDOR (8 x 8 m shaft, 3 switchback landings down)
  +-----------+
  | L    R  F |  landing 1 (top)
  |  C     X  |
  +----L------+  landing 2
  | C     V   |
  +-------L---+  landing 3
  |  X  C  T1 |
  +-----+-----+
        |
 2-B BEAM PIPE HALL (7 x 50 m), blue magnet housing along the centre, gantry above
  +-----+----------------------------------------------------+
  |  R       R ^^^^^^^^^^^ gantry ^^^^^^^^^^^ R       R      |
  | [====MAGNET====]   [====MAGNET====]   [====MAGNET====]   +----+
  |  C    X     C   H   C      X      C  H    X    C   T2   bulkhead (3 m)
  +----------------------------------------------------------+----+
                                                                  |
 2-C BRIDGE-OVER-VOID ROOM (42 x 32 m)                            |
  +---------------------------------------------------------------+--+
  | ENTRY LEDGE           R          R           R    FAR GANTRY     |
  |  C  X   C  T3                                     ^^^^^^^^^^^^^^ |
  |        +~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~+ ^ D  C  X  D ^ |
  |        ~                                        ~ ^            ^ |
  |  ==================== MAIN BRIDGE (4 m) =========== L  G       ^ |
  |        ~    s         s     T4    s         s   ~ ^  C     C   ^ |
  |        ~  ===== lower catwalk (2 m, breakable) == ^^^^^^^^^^^^^^ |
  |        +~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~+          T5    |
  |  H                                                    H          |
  +--------------------------------------------------------------+---+
                                                                 |
 2-D CURVED PIPE (5 m wide, 80 m arc, sightline about 25 m)      |
   ( ( (  H   C   X   H   C   X  ) ) )  -> exit lift, upgrade pick
```

### Rooms

| Room | Size and shape | Beat | Cover and props | Spawn points |
|---|---|---|---|---|
| 2-A Vertical corridor | 8 x 8 m shaft, three landings linked by ladders | Descent; enemies only above you, fire poles and rappel | Railings, 2 crates per landing, 1 prop per landing | `2a_rappel_a`, `2a_pole_a` (F), `2a_vent_a`, `2a_ladder_top` |
| 2-B Beam pipe hall | 7 x 50 m, blue magnet housing (indestructible hard cover) in three runs, gantry overhead along one wall | Long lane plus vertical: gantry rappellers. Ends at a 3 m bulkhead chokepoint | Magnets (hard), 6 crates, cryo coolant tanks at each magnet gap (3), 2 hatches in the floor | `2b_rappel_a..d`, `2b_hatch_a/b`, `2b_gantry_door_a`, `2b_bulkhead_door` |
| 2-C Bridge-over-void room | 42 x 32 m, void 30 x 20 m (abandoned detector pit). Main bridge 4 m wide, 26 m long. Lower catwalk 2 m wide below and to one side, breakable via 4 destructible supports `s`. Far gantry: two-tier platform | The set piece. Crossing under fire from the far gantry and ceiling rappels; henchmen on the lower catwalk drop into the void when supports go | Entry ledge crates and barrel, bridge has low railings (henchmen flip over them), 2 props on the far gantry, locker `G` on the far gantry | `2c_rappel_a..e` (ceiling over bridge), `2c_gantry_door_a/b`, `2c_catwalk_hatch_a/b`, `2c_ledge_hatch` (behind the squad) |
| 2-D Curved pipe | 5 m wide, 80 m arc following the ring; the curve limits sightline to about 25 m | Short, tense transit; enemies appear round the bend; lull before the lift | Crates, 2 barrels at bend apexes | `2d_hatch_a..d` (conga lines) |

### Wave choreography

| Wave | Area | Trigger | Spawns (in order) | Composition | Intensity | Lull after |
|---|---|---|---|---|---|---|
| 2-1 | 2-A | CA (section start, landing 1) | `2a_rappel_a`, `2a_pole_a` above each landing as the squad descends | 30 henchmen | 2 | 8 s |
| 2-2 | 2-B | `T1` CA (bottom of shaft) | Ahead from `2b_bulkhead_door`; `2b_rappel_a..d` from gantry at +8 s; floor `2b_hatch_a/b` behind at +16 s; 2 captains on the gantry at +20 s | 68 henchmen, 2 captains | 3 | 12 s at the bulkhead |
| 2-3 | 2-C | `T3` CA (entry ledge) then `T4` POS (bridge midpoint) | Far gantry doors fire first; at `T4` all 5 ceiling rappels drop onto the bridge ahead; catwalk hatches fill the lower catwalk | 60 henchmen, 2 captains | 4 | 10 s, on the far gantry |
| 2-4 | 2-C | `T5` POS (far gantry) | Reverse push: `2c_ledge_hatch` behind, rappels back onto the bridge, catwalk refills; 3 captains staggered every 12 s | 88 henchmen, 3 captains | 5 | 15 s |
| 2-5 | 2-D | CA | `2d_hatch_a..d` conga lines round the bend | 26 henchmen | 2 | 20 s, lift, upgrade pick |

Section total: 272 henchmen, 7 captains.

The bridge room is a mid-run beat in this plan. Whether it should become the finale is open (`10-open-questions.md`).

---

## Section 3: Redacted blast door and the cavern edge finale

Goal: the biggest fights; henchmen stacked on catwalks (Bond-lair archive energy); sync auras; the PA reveal. Signage: `SPECIAL ACCESS REQUIRED - UNACKNOWLEDGED SAP`, then the fully redacted door.

```
SECTION 3  REDACTED BLAST DOOR -> CAVERN EDGE

 3-A SAP CORRIDOR (Death Star style, 5 x 60 m, open shaft crossing at 35 m)
  +--------------------------------+       +---------------------+
  | D   D   D   K   K          X   |~~~~~~~|  D    D    C     X  |
 P|      C        C      T1        =========  (2 m, no railings)  +--+
  | D   D   D   K   K          C   |~~~~~~~|  D    D    C         |  |
  +--------------------------------+       +---------------------+  |
                                                                    |
 3-B BLAST-DOOR ANTECHAMBER (20 x 20 m)                             |
        +---------------------------------------------+-------------+
        |  V         V          R          V           |
        |     C   X      C           X        C        |
        |  H              T2 (door console)         H  |
        |       C      C          C       C            |
        +-----------[ B2  ######## REDACTED ######## ]-+
                               |
 3-C FINALE CAVERN (60 x 45 m, 3 tiers)
  +-------------------------------------------------------------+
  | tier 3 catwalk ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ |
  |    R        R          R            R            R           |
  | tier 2 catwalk ^^^^^^^^^^^^ L ^^^^^^^^^^^^^^^^ L ^^^^^^^^^^^ |
  |  BP          X         C           C          X          BP  |
  | tier 1 floor      C        X              X        C         |
  |     G          C          T3             C            K      |
  |  BP     X                                         X      BP  |
  |~~~~~~~~~~~~~~~~~~~~~~ cavern edge (drop) ~~~~~~~~~~~~~~~~~~~~~|
  |                 REVEAL ZONE (overlook)  T4                    |
  +-------------------------------------------------------------+
```

### Rooms

| Room | Size and shape | Beat | Cover and props | Spawn points |
|---|---|---|---|---|
| 3-A SAP corridor | 5 m wide, 60 m Death Star style; at 35 m an open shaft crossed by a 2 m walkway with no railings | Pressure from doors both sides, then the walkway: knock henchmen into the shaft | Pillars, lockers, prop pairs at both ends | `3a_door_01..14`, `3a_locker_a..d` (K), `3a_far_door_a/b` |
| 3-B Blast-door antechamber | 20 x 20 m square | Hold-the-room: a player starts the door console at `T2`; B2 takes 45 s to open (assumption) while waves come from air vents, hatches and rappel | Low walls, 4 props in a ring | `3b_vent_a/b/c`, `3b_rappel_a`, `3b_hatch_a/b` |
| 3-C Finale cavern | 60 x 45 m, three tiers (floor, tier 2 catwalk at 4 m, tier 3 at 8 m) on the cavern edge; ladders between tiers | Stacked catwalks full of henchmen; breach pods punch through the rock walls; then the reveal on the PA at the edge | Industrial crates, fuel drums, 6 props on tier 1-2, locker `G` and a row of K lockers | `3c_rappel_a..e` (from tier 3), `3c_catwalk_door_a..d`, `3c_breach_pod_a..d` (BP), `3c_locker_a..c` |

### Wave choreography

| Wave | Area | Trigger | Spawns (in order) | Composition | Intensity | Lull after |
|---|---|---|---|---|---|---|
| 3-1 | 3-A | `T1` CA | Doors open front to back; lockers burst at +10 s; far doors past the shaft at +20 s; 2 captains on the far side | 68 henchmen, 2 captains | 3 | 12 s before the antechamber |
| 3-2 | 3-B | `T2` POS (console activated) | 45 s hold: air vents, rappel, hatches in rotation, 3 captains staggered | 105 henchmen, 3 captains | 4 | 10 s as B2 grinds open; villain monologue starts |
| 3-3 | 3-C | `T3` CA (enter cavern floor) | Catwalk doors fill tier 2 and tier 3 first (stacked), then tier 3 rappels to the floor; lockers at +20 s | 135 henchmen, 4 captains | 4 | 10 s (short: the finale builds) |
| 3-4 | 3-C | CA (3-3 cleared) | All 4 breach pods in sequence (one every 10 s), catwalks refill, 6 captains; ends when the last captain dies and the queue is empty | 210 henchmen, 6 captains | 5 | Reveal at `T4`: PA reveal, run complete |

Section total: 518 henchmen, 15 captains. Run total: 910 henchmen, 25 captains.

### Pacing check against the aura target

At defaults a player fills the meter in about 40 kills of one unbroken chain, and later when the combo breaks. A 4-player squad killing about 935 enemies gives each player roughly 230 kills, of which the aura-time kills do not charge. That lands at about 2-3 activations per player per run, inside the target band (`aura.target_activations_per_run` = 3). Re-check after the first playtest.

## Director sketch: approach to the final boss room (2026-12-14, not built yet)

Reference: `level-refs/boss-approach-sketch.jpg` (a view looking forward and up into the final chamber). Other director sketches from the same day are in `level-refs/sketches.jpg`; mood references are the other `level-refs/ref-*.png`.

- **Spine:** the LHC beam pipe runs straight up the middle of a tall hall and leads the eye (and the route) to the boss room at the top centre.
- **Foreground:** wide gantries cross the hall near the player's start, with a hatched centre section on the pipe line. These are the enemy drop-in decks for the climb.
- **Boss:** stands on a raised diamond/rhombus platform framed by stepped, curved tiers on both sides, like an amphitheatre or control-room stands.
- **Shootable panels** beside the boss "do something when shot" (mechanic TBD: e.g. arc the lightning onto enemies, drop a shield, vent steam).
- **Dressing:** ducts and vents along both top corners, cables and electronics everywhere, and electrical lightning arcing down the left wall.
- **Open questions:** who the boss is (the Heavy is parked, finale-only, hard rule 15), what the panels do, and whether this caps a new level or replaces an existing finale.
