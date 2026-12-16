# Narrative and voice

Narrative depth is parked (decisions log #17): everything here serves the core loop. Tone: straight-faced absurd. Every character believes every word.

## Setting

**CERN.** The squad fights down the Large Hadron Collider beam-pipe tunnel and its service tunnels, descending, into a **Bond-villain-lair cave** hiding a deep-state top-secret project. The LHC magnets are cryogenically cooled (flavour: frost on the blue magnet housings, cryo coolant tanks as explosive props).

## Premise: the redacted briefing

The squad is **not cleared for its own mission.** The briefing on the lift speaker is mostly black bars. They find out what is going on in real time, door by door.

Briefing (original, plays in Section 1-A):
> "Team. Your objective is [REDACTED]. Hostiles are [REDACTED]. Extraction is [REDACTED]. Rules of engagement: [REDACTED]. Good luck. This message will be [REDACTED]."

The Commando: "Understood."

## Classification signage ladder

`SECRET//NOFORN` → `TOP SECRET//SCI//ORCON` → `TS//SI-GAMMA//HCS//BIGOT LIST ONLY` → `SPECIAL ACCESS REQUIRED - UNACKNOWLEDGED SAP` → a blast door whose marking is fully redacted. Placement per section is in `04-level-design.md`. The signs are both the joke and the wayfinding.

## The squad

Rag-tag black-ops unit with buddy-film camaraderie. Vanilla 80s action leads: built like triangles, yoked, huge jawlines, sincere. Gimmick roles were cut. All four are original designs; archetype labels describe an era, not a person.

Working names come from canon (Brock Hardcastle, Rex Ironside, Jack Blastwell), except the hero: **John Gunman** (locked, #42). The mapping below is a working assumption.

| Role | Working name | Personality | Voice |
|---|---|---|---|
| The Commando (leader, player hero) | John Gunman | Cigar, flat literal one-liners, total calm | Low, slow, dry |
| The Veteran (jungle-vet) | Jack Blastwell | Says the least; owns the bow (later) | Rare, quiet; his lines land hardest |
| The Operator | Rex Ironside | Sharp, cocky, the handshake guy | Quick, grinning |
| The Heavy | Brock "Big Lez" Hardcastle | **Aggressive** Australian conspiracy ranter with a permanent joint. Not laid back. Loud, red-faced, vindicated: he has been screaming about the lizard-people elite for years and is finally right | Original ranting-conspiracy voice; the only one who shouts. Never an impersonation of a real person |

Note: "Big Lez" is the canon working nickname. It echoes an existing animated character's name, so treat it as a placeholder and pick an original nickname before anything public (see `10-open-questions.md`).

## The villain

Smug, on the facility PA, taunting. Working label: **the Administrator** (placeholder, assumption). Speaks like a polite facilities manager who is also delighted you are about to die. Part of the **leadership, who are lizard people**; that is revealed at the finale. **Henchmen are ordinary humans** who mostly do not know who they work for.

Sample PA lines (original):
- "Attention staff. Unauthorised personnel have entered Sector Four. Please kill them, then wash your hands."
- "Gentlemen, I see you found the barrels. Those were not in the budget."
- "Lovely handshake. Hold it. I am having it framed for your memorial."
- (Lost It All) "A hundred in a row, and then the floor. Beautiful. Play it again."
- (Lull) "Take your time. Overtime pay for my staff is very reasonable."
- (Reveal, finale) "You still think this was about particles. How warm-blooded of you."

Thesis exchange (canon): *"Sir, we're an anti-terrorist unit. We weren't trained in hand-to-hand combat with a dinosaur." / "Then improvise, soldier."*

## One-liner library

Deadpan 80s, total sincerity. Big Lez is the only one who shouts. **Original lines only, never film quotes.** Rotate a deep bench; never repeat a line within a section; the Veteran fires least often (proposed 10% of quip slots) so he lands hardest.

Triggers: `big_kill` (quip window), `captain_kill`, `prop_chain`, `aura_start`, `aura_end`, `sync_aura`, `handshake`, `cigar`, `dont_look`, `revive`, `teammate_downed`, `medal_100`, `lull`, `signage`, `section_clear`.

| # | Character | Trigger | Line |
|---|---|---|---|
| 1 | Commando | big_kill | "Access denied." (canon) |
| 2 | Commando | big_kill | "Reduced headcount." (canon) |
| 3 | Commando | captain_kill | "That's classified now." (canon) |
| 4 | Operator | big_kill | "Clocking out." (canon) |
| 5 | Commando | aura_start | "Overtime starts now." (canon) |
| 6 | Big Lez | signage | "I TOLD YA. TOLD. YA." (canon) |
| 7 | Commando | captain_kill | "Your position has been eliminated." |
| 8 | Commando | prop_chain | "Health and safety violation." |
| 9 | Commando | lull | "Hm. Quiet shift." |
| 10 | Commando | revive | "On your feet. Paperwork later." |
| 11 | Operator | big_kill | "Exit interview's over." |
| 12 | Operator | handshake | "Firm. Like a man should." |
| 13 | Operator | dont_look | "Didn't need to see it." |
| 14 | Operator | medal_100 | "Somebody call HR. All of it." |
| 15 | Operator | sync_aura | "Together. Like we rehearsed it. We never rehearsed it." |
| 16 | Veteran | big_kill | "Filed." |
| 17 | Veteran | captain_kill | "Promotion denied." |
| 18 | Veteran | aura_end | "...Enough." |
| 19 | Veteran | lull | "They'll send more. They always send more." |
| 20 | Big Lez | big_kill | "WHO'S PAYIN' YA, EH? WHO'S PAYIN' YA?!" |
| 21 | Big Lez | prop_chain | "THAT'S WHAT THEY DON'T WANT YA TO SEE, MATE!" |
| 22 | Big Lez | aura_start | "OPEN YOUR EYES, YA SHEEP! OPEN 'EM!" |
| 23 | Big Lez | cigar | "Hold on. HOLD ON. I'm thinkin'." |
| 24 | Big Lez | signage | "BIGOT LIST? I'M ON EVERY LIST, MATE! EVERY ONE!" |
| 25 | Big Lez | teammate_downed | "GET UP! THAT'S WHAT THE LIZARDS WANT!" |
| 26 | Big Lez | lull | "Twenty years I've been sayin' it. TWENTY. Nobody at the pub listened." |
| 27 | Commando | section_clear | "Next floor." |
| 28 | Operator | cigar | "Smoke break's a right, not a privilege." |
| 29 | Veteran | dont_look | (says nothing; a lighter clicks) |
| 30 | Commando | signage | "Above our clearance. Proceed." |

## Henchman and officer VO brief (PARKED, DRAFT)

**Status: parked, needs workshopping (decisions log #24). Nothing below is final.**

Direction: Imperial-officer contempt energy, in the spirit of classic sci-fi trooper barks, but every line ours. Venomous, hammy, absurdly personal hatred for "intruders" who are "not cleared to be here". Bureaucratic outrage as a battle cry. They are human staff who take access control far too seriously. Played against the heroes' deadpan. Captains bark orders with the most venom; fodder repeat it badly.

Draft barks (original):
1. "Intruders! You are NOT cleared to be here!"
2. "Show me your badge! No badge? FIRE!"
3. "Uncleared filth in the beam pipe!"
4. "Sign the visitor log, you overgrown vermin!"
5. "This is a restricted area, you muscular trespassers!"
6. "They're tracking mud on the magnets! KILL THEM!"
7. "Nobody walks through my checkpoint without an escort!"
8. "You'll be reported. Then you'll be shot. In that order!"
9. "Hold the line! The line is a fire door!"
10. "Your clearance has been revoked. Permanently!"
11. "I'll have your names! I'll have your NAMES!"
12. "Visitors are to remain in the lobby at all times!"
13. (Captain) "Form up, you idiots! Show these intruders some procedure!"
14. (Captain) "Whoever drops the big one gets a parking space!"
15. (Panic during aura) "That's not in the safety manual! THAT'S NOT IN THE MANUAL!"
