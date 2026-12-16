# UI and HUD

Current design exploration (#52 and #53) is in [Arcade Lab](Arcade-Lab.html). The older layout below documents the prototype. Limited-ammo reload timing is a visual study only.

Rule zero: the director hates clutter. The screen belongs to bullets, brass and henchmen. Every element earns its place, sits in the one scoring corner, and fades when idle. Font: chunky retro (final face depends on art direction; the Design Lab's 49 palette/type directions are the candidate pool).

## Recommended layout: hybrid

**Diegetic glow + compact corner readout.**
- **Diegetic glow**: each hero carries an aura glow that grows with charge (proposed electric cyan; no enemy uses it). Teammates read each other's readiness at a glance, which feeds Witnessed (you look at teammates) and synced aura (you see who is about to pop).
- **Corner readout**: ONE cluster bottom-left (#31). Bottom to top: aura bar, the big `xN` multiplier directly above it, a thin combo timer line under the `xN`, medal and style pops beside it, the timing-window prompt above. No kill counter, no base/style split.

```
+--------------------------------------------------------------------+
| [teammates: name, health pip, aura glow pip, DOWNED]               |
|                                                                    |
|                         +  (small hipfire spread circle)           |
|                                                                    |
| [1] SAY SOMETHING  [2] LIGHT A CIGAR                               |
| [=======window======]                                              |
| x7          MEDAL 35 STREAK / CIGAR +1                              |
| ---- timer ----                                [power weapon: 4|12]|
| AURA 62%   (full: "Q - PURE AURA", pulsing glow)                   |
| [##########--------]                                               |
+--------------------------------------------------------------------+
```

## Elements and states

### Multiplier `xN`

| State | Shows | Behaviour |
|---|---|---|
| Empty | `x1` dimmed | |
| Live | `xN` | Punch-scale on every bump (medal or style) |
| Timer | Thin line under `xN`, drains over `combo.timer_s` (+ Slow Burn) | Refills on kill or landed style action |
| Frozen (aura) | Line stays full | |
| Reset | Back to `x1` | Lapse or downed |

### Medals and timing window

- **Medal pop** beside `xN` at every `combo.medal_every_kills` (5) streak: "MEDAL 10 STREAK  Warm-Up" (names optional, `medals.named_streaks`). 100+ pops larger.
- **Timing-window prompt** above `xN`, pulsing, with a shrinking bar over `style.window_s` (2.5 s): after a medal "[1] SAY SOMETHING [2] LIGHT A CIGAR [3] SHAKE HANDS" (3 only with a partner in range); right after a kill (once per medal stretch) "[1] SAY SOMETHING".
- **Hit**: cyan pop "CIGAR +1" and the `xN` punches. **Miss** (outside a window): grey "no bonus, wait for the prompt".

### Personal aura meter

| State | Corner readout | Diegetic glow |
|---|---|---|
| Charging | Bar fills smoothly ("streams") as kills land; floating +AURA numbers pop from kills in the chunky retro font | Faint rim glow scaling with fill |
| Draining (running/cowering) | Bar edge flickers red, −AURA ticks | Glow sputters |
| READY | Bar full, glows and pulses; "Q - PURE AURA"; one-time sting | Strong steady glow plus a heat-shimmer silhouette; visible to all teammates |
| Overfill (Overflow) | Bar extends past the frame to 150% in a second colour | Glow brighter |
| Activating | HUD hides for the 1.5 s intro (letterbox bars slide in) | Sunglasses slide on |
| Active | Duration bar replaces the meter and shows remaining time; "+0.3" ticks per kill; cap marker shown | Full blaze |
| Sync | "SYNC xN" badge on all members | Linked glow lines between synced players |
| Ending | Bar collapses into the shockwave; letterbox out | Glow bursts and resets |

### One-liner pop

- When said: subtitle line under the speaker (bottom-centre for yourself), one line at a time, 2 s.
- **Lost It All** (downed on a 100+ streak) is a medal pop, plus the villain's PA gloat.

### Upgrade pick screen

- Between sections, per player: three cards side by side, each with name, one-line text from `upgrades.json`, pool tag (WEAPON / AURA) and stack count if already owned ("x2").
- Teammates' picks shown as small icons along the top as they lock in.
- Timer (proposed 20 s), auto-picks the first card on timeout.
- Card style follows the 80s VHS-box or trading-card look of whatever art direction wins.

### Captain marker

- Small red chevron above each captain's head, visible through cover within 40 m (proposed), fades at close range when the captain is in plain sight.
- Rally radius not drawn (clutter); falter state shows a "?" over affected henchmen for its duration.

### Downed state

| Who | Shows |
|---|---|
| Downed player | Screen desaturates, bleed-out ring (`player.downed_bleedout_s` 30 s), "HOLD ON" and teammate distance arrows; combo cluster shows "COMBO LOST" once |
| Teammates | World marker over the downed hero with bleed-out ring, distance, and revive key when within range; revive progress ring (`player.revive_time_s` 3.0 s) |
| Not Today | On trigger: "NOT TODAY" stamp and shockwave, meter empties |

### Other

- **Hipfire spread circle**: small, shows `m60.hipfire_spread_deg`; no ADS reticle exists.
- **Power weapon**: bottom-right, drum count and spare drums (`6 | 24`); infinity sign during aura.
- **Teammate strip** (top-left): name, health pip, aura glow pip, DOWNED tag.
- **Signage**: no HUD element; signs are world geometry. First sighting may trigger a squad line.
- **Hidden in lulls**: combo cluster fades after it resets; only the aura bar and teammate strip remain.
