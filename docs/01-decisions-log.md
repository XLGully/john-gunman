# Decisions and corrections log

Every time the director corrected a proposal, the correction is recorded here so it never regresses. Newest at the bottom. "Was" is what was proposed; "Now" is canon.

| # | Area | Was | Now (canon) |
|---|------|-----|-------------|
| 1 | Mode | PvP considered | 4-player co-op PvE only |
| 2 | Firing | Aiming optional | Hipfire only, always |
| 3 | Ammo | Ammo management | Unlimited primary ammo; power weapons are the scarce ones |
| 4 | Characters | Quirky gimmick roles (grill dad, influencer, cryo vet and so on) | Vanilla 80s action leads; gimmicks cut as clutter |
| 5 | Character names | Generic | More ridiculous and on-the-nose surnames (Chad, Brick, Brock style), kept vanilla |
| 6 | Handshake | Cut in a trim pass | Kept; the director wants it |
| 7 | Heat | Overheat, redline damage, active vent | Removed. Focus on aura, combos, medals |
| 8 | Banking | Unbanked aura cashed out via one-liner, handshake or lapse | Removed. No banking |
| 9 | Lost aura | Dropped as a visible pile on the floor | Evaporates; later superseded by no-banking (only the combo resets) |
| 10 | Style actions | One-liner as a cash-out | Cigar, joint, one-liner, handshake, don't-look all spike the combo multiplier, which generates aura |
| 11 | Aura ownership | Shared team meter | Personal meter per player, activated tactically |
| 12 | Aura spending | Partial spend / tap vs full dump | Full-meter cinematic blowout only. No pausing. It is a big movie moment |
| 13 | Aura extension | "Double Feature" upgrade: kills extend aura | Built in: every kill extends aura (~0.3 s, cap ~25 s). Upgrade replaced by Director's Cut |
| 14 | Running | Allowed | Discouraged with an aura penalty; advancing and reviving exempt |
| 15 | Lizards | Henchmen are lizard people | Henchmen are humans; only the main bad guys (leadership) are lizards |
| 16 | Big Lez | Laid-back stoner | Aggressive Australian conspiracy ranter, keeps the joint |
| 17 | Narrative depth | Big Lez backstory, mega-dino finale details | Parked; focus on core gameplay |
| 18 | Enemy tiers | Three (henchmen, captain, tanky boss) | Two for MVP (henchmen, captains); boss parked as finale-only later |
| 19 | Enemy toughness | Tankier enemies | No bullet sponges; lots of lead via enemy volume |
| 20 | Level openness | Open Bespin-style arena as MVP level | Not too open (too easy). Medium tunnels, long sightlines, snaking chokepoints |
| 21 | Spawning | Continuous | Trigger points per area, wave-style, lulls for handshakes and one-liners, plays like a movie fight scene |
| 22 | Setting | Space-station villain lair | CERN: fight down the LHC pipeline into a Bond-lair cave with a deep-state top-secret project |
| 23 | Primary weapon for MVP | Minigun with spin-up | M60 first |
| 24 | Henchman VO | Panicky scrappy goons | Imperial-officer contempt ("rebel scum" energy). Parked for more workshopping |
| 25 | Map drafts | Simple tube layouts | Too simple: richer interconnected rooms. Must include Death Star style corridors and a bridge over a large hole in a more open room |
| 26 | Art exploration | HUD colour palettes only | Too narrow. Wants 80s retro and real rendering styles (cartoon, cel-shaded and so on) |
| 27 | Title | Aura-based names (Aura Farmers) | Taken on Steam; aura stays a mechanic, title is a pun (AMMO-RICA front-runner) |
| 28 | Power weapons | Rocket launcher, laser, grenade launcher | Added Commando-style quad rockets, Spartan-style charge laser, drum grenade launcher, akimbo AA-12/USAS-12, explosive-tipped bow |
| 29 | Medals | Halo-style small set | Big multikill ladder 10/20/50/100/250/500/1000 plus cheesy self-aware names |
| 30 | Death comedy | Generic | Comical ragdolls, shake-and-dance under fire, Wilhelm-style screams, Scarface overkill |
| 31 | Scoring | Base ladder ×1/2/3/5/10 × decaying style mult (repeat falloff), kill counter, style readout, multikill medals 10/20/50/100 | ONE multiplier "xN": a medal every 5-kill streak (+1 each, unbounded), style actions +1 only inside a signposted timing window (2.5 s prompt after a medal, or one-liner right after a kill), cap ×20, lapse/down resets to ×1. Score per kill = base × mult. HUD: one bottom-left cluster (prompt, xN, timer line, aura bar) |
| 32 | Voice / medals | Ambient hype narrator (wave starts, idle chatter, style and explosion lines); per-kill one-liner window; short cigar | Only medals speak: streak medals every 5 kills up to 50 and multiplier milestones x5/x10/x15/x20, Wakaliwood "deadly commando" style. "SUPA ACTION!" (5 streak) kept at the director's explicit request, an exception to hard rule 25; all other lines original. One-liner window opens only after a multi-kill (6 kills in 2 s). Cigar is a 2.5 s smoke break that holds the combo 8 s (bridges wave lulls), 15 s cooldown |
| 33 | Movement / stunts | Free combat roll on SPACE (brief invulnerability); rope swings and knee slides with fixed length | Combat roll removed. SPACE grabs rails/ropes and hops off. Stunt traversal: rail grind (+2 mult), rope swing (+3, grip lasts traversal.swing_hold_s), knee slide (+1). Augments Iron Grip (+1.5 s rope hold per rank, rank 3 = infinite hold) and Kneepads (+0.4 s slide per rank) cap at rank 3 |
| 34 | Enemy look + finale boss | Yellow-jumpsuit henchmen, red-beret captains; no boss in MVP (Heavy parked, finale-only later) | Director approved villain board pass 01 (2026-12-15): black-uniform henchmen (side cap / steel helmet / ushanka + greatcoat, red shoulder boards, AK), olive captains (red-band peaked cap, gold boards, blue breeches, pistol, still drop steroids), colour by rank, Soviet look. Finale boss reopened: The Collider ends with the General (teal-and-gold dress uniform, medals) hit by the collider beam, ripping his jacket off and fighting as a 1.4x giga-ripped grey-green mutant. Built in `art/villains/`, `enemies/general_boss.gd` |
| 35 | Augments / steroids | One-shot cards, 2 picks per run; body stage fell back as soon as the meter drained | The notebook augment list is in as 3-rank cards (`upgrades.json`): Heavy Barrel (now slows movement), Ricochet, Hair Trigger, Director's Cut, Tight Grouping, Headliner, Slide Show, Rail Baron, High Flyer, Second Wind, Thick Skin, Extra Strength, Main Character, Personal Space, Untouchable, plus Iron Grip and Kneepads. One offered card is always a rank-up of an owned card (pick count: see #36). Not built: akimbo, laser combos. Every steroid dose is a full body stage, held until the meter falls `juice.stage_hold` below it; the whole body scales up to +25% (`juice.body_growth`) |
| 36 | Picks / powerup feel / deaths | 3 picks per section break; recoil and shake built up under Pure Aura; every ragdoll launched hard, 1 in 10 mega, screams on random deaths | ONE pick per section break, each offered card can be rerolled once. Recoil settles in real time during aura and is halved, aura shake x0.4, fire-rate cards add no extra climb, Tight Grouping recoil +15%. Ragdoll speed varies and leans gentle; rarely (`yeet_chance`, henchmen 3%, captains 10%) one is fired across the map, and only he screams |
| 37 | Kills | Generic ragdoll launches, synthesised fall scream, no headshots | Headshots hurt more and double the kill score. Deaths are 80s movie stunts picked by situation: front flip over a nearby ledge, face-plant mid-charge still firing, somersault from explosions, pirouette, backflip, and the "riddled" death (leans back, drops to his knees, shoulders rocking, topples). Rare yeets stay and are the only ones who scream, apart from pit falls |
| 38 | Enemy spawning | Henchmen appeared beside painted doorways | They walk out of a real door that slides open, in every level (`enemies/spawn_door.gd`). Mid-air spawns drop from ceiling hatches. Levels are now built from the snap-together kit (`docs/13-level-kit.md`) |
| 39 | Pure Aura length | 10 s base | 5 s base. Kills still add 0.3 s each, cap 25 s |
| 40 | Third-person camera | Boom started at the shoulder, inside nearby walls, and saw through them | A ball sweep from the head keeps it inside the room; squeezed at a wall it moves in and up, and the hero hides if it is almost in his head |
| 41 | Knee slide | One knee down, any direction | Both knees down. Forwards or up to 60 degrees off, never backwards; spinning round ends it |
| 42 | Hero name | Col. Buck Steelman (working) | John Gunman |
| 43 | Co-op | Parked until networking starts | 4-player ONLINE co-op is the goal (local splitscreen possible). New code must not assume one player; see `godot/NETWORKING_TODO.md`. Networking itself is not started |
| 44 | Gun hold | Held out in front, stock spearing his upper arm | Held close at the hip, stock passing between ribs and arm. `tests/gun_clip.gd` measures it in every pose |
| 45 | One-liners | E tapped out a one-liner for a multiplier bonus | Removed. One quip plays when Pure Aura starts and one when it ends, nowhere else. E just lights the cigar |
| 46 | M60 ammo (reopens #3) | Unlimited, no reload, 600 rpm | 480 rpm to start. 250-round belts with endless spares. Timed reload on R: hit the zone and the belt is in at once, dead centre also fires faster for a while, a miss jams. Aura never runs the belt down. Still no heat |
| 47 | Steroids | Syringe pickups from captains, meter drained | A mass scale from 1 to 100 (Critical Mass), filled by kills, captains, medals and chained stunts. Never drains; going down costs 10. No pickups |
| 48 | Combat flow | Stunts gave a bonus only while they lasted | FLOW: chain grinds, swings and slides to add to the multiplier, keep the combo alive, and charge aura and mass. SPACE jumps straight from one rail or rope to the next |
| 49 | Aura look | Gold bubble around him | Light in the grooves between his muscles, with a halo and golden rays behind him |
| 50 | Belts and reload | 250-round belts; a perfect reload sped the gun up | 80-round belts, Extended Mag card (3 ranks) takes them to 300. A good reload is only a faster reload, never more fire rate |
| 51 | Upgrades between levels | Every level started from nothing | Cards carry over from each level you finish, with one more pick at the end of the level. Leaving early keeps only what you came in with. Lasts until the game closes or "start fresh" on the level menu |
| 52 | HUD studies | Three candidate layouts | Explore Arcade with health, steroids and aura stacked left, multiplier right. Compare ten styles before implementing. |
| 53 | Named streaks | Conflicting milestone lists | Start at 5, 10, 20, 35, 50. Higher milestones and all names remain editable. Scoring still advances every five kills. |
| 54 | HUD style (picks from #52) | Ten Arcade II studies, one scoring corner bottom-left (#31) | WHITE LABEL (style 5): open type, rounded bars, no boxes. Health, steroids, aura and medals stacked left, multiplier and ammo right. Medal and multiplier names are drafts |
| 55 | Fall damage | Falls were free | Drops over about 4 m hurt, up to a full health bar at about 18 m. A knee slide timed on landing cancels all of it; mashing does not. Grabbing a rail or rope on the way down also saves you |
| 56 | HUD (replaces #54) | White Label | HUD Studio v6, TITANIUM theme: steel bars, steroid syringe, burning multiplier, gun art with a row of rounds, Audiowide type. Overshield extends the health bar. Steroid stages read NATURAL, PUMPED, YOKED, JUICED, CRITICAL MASS |
| 57 | Witnessed | Aura gain ×1.5 / ×2 while teammates had you on screen, plus the Witness Protection card | Removed, mechanic and card: overly ambitious. Nothing rewards being watched; aura charge is the same however many teammates are near |
| 58 | HUD movement text (trims #56) | A line under the crosshair: SLIDE +N MULT, [SPACE] GRIND / SWING, KEEP IT FLOWING, and the FLOW chain pop | Removed, all of it. FLOW itself still works |
| 59 | Augment cards | See-through boxes with text only | Solid cards coloured by type: aura gold, weapon commando camo, movement (and body) red, multiplier blue. A pictogram on every card, reroll is an icon. Animated deal, hover and click in the card's colour |
| 60 | Card ranks | Every rank looked the same | Rank 2 is shiny, rank 3 is holographic like a trading card. Card layout is still to be picked from 10 options. Ultra-rare augments are parked |
| 61 | Level-end augment (changes #51) | The extra pick popped up 3 s after the last fight | It sits in a black-and-gold corporation container just past the final door: walk in, the doors swing open, pick. Picks between sections are unchanged. Company name on it (Obergeld Holdings AG) is a draft |
| 62 | Steroid crates (reopens #47) | No steroid pickups | Small green crates inside levels, two per level. Walking into one gives +8 mass, once per player |
| 63 | Enemy gunfire | Instant red laser lines, silent | Real bullets: visible rounds that take time to arrive and hurt when they land, with muzzle pops, sparks and rifle sound. Always mixed under the player's gun |
| 64 | Voice lines (changes #32, #45) | Medal callouts and aura quips spoken by default | Off by default, with a switch in Settings (F3 also works). The text still shows |
| 65 | Steroid crate look | Bright green plastic case | Worn olive military ammo crate, after the director's reference: hinged lid, yellow band with hazard corners, stencils, syringe plate |
| 66 | Melee (reopens the parked one) | Out of MVP | In. F throws (3, the Counter-Strike knife key, works too): a left hook (in first person, a jab with the gun). Steroids multiply its damage, up to a captain in one hit at Critical Mass. Melee kills score double. The handshake moved from 3 to H. The sound is a placeholder until the director supplies one |
| 67 | Perfect reload (changes #50) | Only a faster reload | Also +1 to the multiplier, for as long as the combo lasts, if at least half the belt was used. Still never more fire rate |
| 68 | Top killstreak medal | 100, The Hundred Club | Last Action Hero, at 150. Nothing named goes above it |
| 69 | Co-op revive (backlog, not built) | Hold to revive | When co-op is built: the revive is an animation, a mid-air clasped-forearm handshake that hauls him back up, in the spirit of the one in Predator. Our own choreography |
| 70 | Title (closes #27) | Undecided, AMMO-RICA front-runner | **John Gunman**. Also the hero's name (#42). Folder and repo names stay |
| 71 | HUD and menus (replaces #56) | HUD Studio v6 Titanium; plain steel menus | ORBIT (QD-Orbit-HUD-v2): the aura is a ring around the multiplier, health top-centre, steroids top-left, hostiles top-right. Kept from Titanium: the flames, and the full-aura pulse, glow and sparks. The overshield is added onto the health in the same bar. Menus match it. Card art waits for the director's designs |
| 72 | Pure Aura ammo | M60 and launcher spent nothing, but an empty belt or a drum mid-reload could still lock a gun | Infinite ammo on every weapon, ready the moment aura starts, for that player only. A glowing gold infinity sign replaces the counts |
| 73 | Crosshair (trims #71) | Orbit's circle with four ticks | No circle: just the four ticks |
| 74 | Gun effects and sound (backlog, not built) | Current muzzle flash, bullet visuals and gun sounds | To be replaced on every gun: muzzle flash, bullet animations, sounds. Do not start until the director says so |
| 75 | Aura on screen | PURE AURA banner across the crosshair, confetti on every kill | Banner and aura kill count sit above the crosshair. No confetti anywhere |
| 76 | Player health | 301 | 300 |
| 77 | Boss health bar | Top-centre, on top of the player's own health | Bottom-centre (`ui/boss_bar.gd`), in the HUD's style; several bosses stack |
| 78 | Level numbers | Three schemes at once: list position, a number in the title, letters A to C ("5   1: CERN entrance") | One two-digit number per level, the same in the file name, the level list and the docs. 01 to 11 kit levels, 12 CERN run, 13 The Ring, 14 The Plaza, 15 The Collider, new levels from 16 |
| 79 | M60 rate and damage (changes #46) | 480 rpm flat, 34 damage (one round per henchman) | 250 rpm base, 5 damage. The first 10 rounds of a burst go at the base rate, then it slowly climbs; letting go starts it over. The top (475 rpm at round 60) is a draft. Still no heat |
| 80 | Sprinting while shooting | Sprint worked with the trigger down | No sprinting while shooting. Running during a reload is fine |
| 81 | Tagline | None | "Big guns, big men, big fun", under the title on the main menu |
| 82 | HUD and medals | Quiet HUD patch hid combat feedback | Restore HUD feedback. Show medal names next to the left medal row for two seconds by default. Control individual elements and augment details in Studio HQ. |
| 83 | Audio | Fixed clips and overlapping effects | Recordings take priority. Caption Aura lines near the bottom and dip effects by 12 dB during speech. Studio HQ controls the mix, voice triggers and replacements. |
| 84 | Working build | Several independent copies | Launch the current checkout through Open Studio HQ.cmd. Compare content IDs before merging. The pinned reference is for comparison only. |

| 85 | Controller | Keyboard and mouse only | Support a standard gamepad alongside keyboard and mouse. Standard and Southpaw stick layouts, vertical inversion, look speed and deadzone are configurable in Studio HQ and Settings. Test at 1280 x 800 for Steam Deck. |

## How to use this log

Before proposing anything, check this table. If a new idea contradicts a "Now" entry, it is wrong unless the director reopens it. When the director corrects something new, add a row.
