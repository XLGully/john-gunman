# Audio

Classic action-movie palette, played completely straight. Sound sells two pillars: holding the trigger must feel enormous, and deaths must be funny. Canon is `00-canon.md` §6 and §12. No audio numbers are in `tuning.json` yet; values marked *proposed* should move into a future `audio` block there.

## Sound palette

| Family | What | Notes |
|---|---|---|
| M60 | Heavy, chunky belt-fed report, mechanical belt rattle under it | Fires on the first frame (no spin-up). Loop with per-shot transient layer so the rhythm is felt at 600 rpm. Tail switches by space (corridor, hall, cavern) |
| Brass | Casings tinkling, bouncing, rolling | One casing per round (`m60.casing_eject_every` = 1); surface-specific (concrete, grate, metal); voice cap *proposed* 12 |
| Ricochets | Whines and pings | Randomised from a pool, rate-limited (*proposed* max 4 per second per listener), favoured on metal surfaces; Ricochet Rounds get a distinct brighter whine |
| Impacts | Surface-specific hits | Concrete puffs, metal clanks, glass, grate, flesh thwack (comic, not gory), console sparks |
| Explosions | Big bassy booms | Low-end sub layer + debris tail; chain explosions stagger to `props.chain_delay_s` (0.15 s) so each one reads |
| Screams | **Original** Wilhelm-style scream library | Recorded for this game; the actual Wilhelm recording is never used. Pitch-randomised (*proposed* ±15%), rate-limited (*proposed* max 3 per second, never the same take twice in a row), long fading screams for falls into the void |
| Henchman foley | Helmet pops, rifles clattering, jumpsuit rustle, trip-and-flip thud, console slump sparks | Shake-and-dance gets a judder loop under the gunfire |
| Captain | Whistle/shout when rallying, distinct death sting | Henchmen falter audibly when he dies (confused murmurs) |
| Style actions | Zippo flick and long exhale (cigar/joint), forearm-clasp slap + slow-mo whoosh + shockwave (handshake), slow-mo stinger (don't-look) | Each has a signature sound so teammates hear style actions they did not see |
| PA | Villain on facility PA, lightly distorted, reverb of the space | Chimes before each line; ducks everything except gunfire |
| UI | Combo tick, multiplier step-up, aura READY, medal toasts, SEEN IT | Short, chunky, analogue-synth; never longer than 0.3 s except READY |

## Music behaviour

- Style: brassy spy / surf / 80s guitar.
- **Layered, driven by wave intensity** (`wave_intensity_changed`, levels 1-5): 1 bass + drums, 2 + rhythm guitar, 3 + brass stabs, 4 + lead, 5 + full band and choir hits.
- **Lulls**: drop to a sparse lull layer (bass, rimshot, lounge organ) within 1 bar; one-liners and handshakes land in the gap.
- **Telegraph**: klaxon on the downbeat; the next layer enters on the trigger.
- **Pure Aura**: the score switches to a **heavy guitar version** of the current cue, entering on the slow-mo intro (`aura.slowmo_intro_s` = 1.5 s, the guitar "kicks in"); ends with a **hard musical sting** on the aura end shockwave. Synced auras add a second guitar harmony.
- Multiple players in aura at different times: the heavy version stays up while any player is active; the sting plays per player at their end.

## Mix rules

1. **Gunfire is king.** The local player's M60 always sits at the top of the mix; other players' guns slightly lower and spatialised.
2. **Ducking**, priority from highest:
   1. Hero one-liners and the villain PA (duck music −6 dB, other SFX −4 dB, *proposed*).
   2. Big deaths (captain kills, 100+ medal moments, falls into the void): brief duck of other audio (*proposed* −4 dB for 0.4 s).
   3. Aura activation: duck everything but the guitar entry for the intro.
3. **Corridor slapback reverb.** Short slapback delay (*proposed* 60-90 ms, 1-2 repeats) on corridor and beam-pipe buses; longer hall reverb in the bridge room; huge cavern reverb in the finale. Implemented with `Area3D` reverb bus overrides per room plus an `AudioEffectDelay` on the corridor bus.
4. **Rate limiting** everywhere that crowds multiply: screams, ricochets, brass, impacts. Voice-steal oldest first.
5. **Readability cues are never masked**: captain spawn shout, revive request, aura READY, downed call-out each get a reserved voice and a frequency slot.
6. **Bus layout**: Master → Music, SFX (Weapons, Impacts, Explosions, Enemies), Voice (Heroes, PA), UI. Each room assigns a reverb send.

## Voice

Hero one-liners and the villain PA are in `08-narrative-and-voice.md`. Henchman and officer VO is parked (draft only). The Veteran speaks rarest and lands hardest; Big Lez is the only one who shouts.
