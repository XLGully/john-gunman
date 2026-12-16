# Art direction

**Status: NOT locked.** The director wants **80s retro** and **real rendering styles** (cartoon, cel-shaded and so on), not just UI palettes (removed: palette-only exploration). This doc summarises what was explored and recommends a shortlist for a decision. Nothing here is final until the director picks.

Explorations so far: a Design Lab (49 HUD palette and type directions) and a live Rendering Lab (19 real-time rendering styles, each with a Godot recipe). Concept renders exist for cel-shaded 3D, 80s Saturday-morning cartoon cel, airbrushed action poster and 16-bit pixel art.

## The 19 rendering styles

Recipes assume Godot 4.3+ Forward+. "Post" means a full-screen `CanvasLayer` + `ColorRect` shader or a `Compositor` effect reading the screen texture.

| # | Style | Look in one line | Godot recipe |
|---|---|---|---|
| 1 | 80s action film | Warm filmic grade, sweaty highlights, haze shafts | PBR materials, `Environment` ACES tonemap + glow + volumetric fog, post LUT (teal shadows, amber highlights), film grain and a gentle anamorphic streak in post |
| 2 | Airbrush poster | Soft gradient shading, chrome rim light, painted-sky backdrops | Spatial shader: smooth 2-tone ramp in `light()` + Fresnel rim in `fragment()`; post soft-blur on low-frequency layer and paper noise |
| 3 | Pulp painting | Brushy, saturated, paperback-cover drama | Post Kuwahara filter (4-sector) on the screen texture + canvas texture overlay; strong key light |
| 4 | Toy commercial | Plastic sheen, bright primaries, everything looks like a boxed action figure | Low roughness, high specular clearcoat materials, saturated albedo, shallow DoF (`CameraAttributesPractical`), bright soft-box lighting |
| 5 | Cel-shaded 3D | Hard 2-3 band shading with ink outlines | Spatial shader with stepped `diffuse_light` ramp; inverted-hull outline as `next_pass` material (`cull_front`, vertex push along normal); optional depth/normal edge post |
| 6 | 80s Saturday cartoon | Flat colour fills, thick outlines, painted backgrounds | Unshaded flat albedo + single shadow band, thick inverted-hull outlines, limited palette quantise in post, background props textured as painted cards |
| 7 | Comic halftone | Ben-Day dots in the shadows, bold inks | Cel ramp; shadow band replaced by screen-space dot pattern in `light()` using `FRAGCOORD`; post Sobel ink lines |
| 8 | Rotoscope sketch | Wobbling pencil lines over muted fills | Post Sobel edges on depth + normal buffers, edge UVs jittered by noise at 12 fps (step `TIME`), paper texture multiply |
| 9 | Noir ink | Black and white, hard shadows, single accent colour | Post luminance threshold to 2-3 levels, accent mask from a material ID in a custom buffer (e.g. red captains survive the desaturate) |
| 10 | PS1 low-poly | Wobbly vertices, warped textures, dithered colour | Vertex snap to a low-res grid in `vertex()`, affine UV (multiply/divide by w), nearest filtering, no mipmaps, render into a 320x240 `SubViewport` scaled with nearest |
| 11 | N64 smear | Blurry bilinear textures, fog-heavy distance | Low-res 3-point filtered textures, heavy linear `Environment` fog, 320x240 `SubViewport` with linear upscale, slight vertex snap |
| 12 | 16-bit pixel 3D | 3D scene that reads like sprite art | Render to a low-res `SubViewport` (e.g. 480x270), nearest upscale, palette quantise + ordered dither in post, pixel-snapped camera to kill shimmer |
| 13 | C64 dither | Chunky 16-colour palette, coarse dither | Low-res `SubViewport` (320x200 logical, wide pixels), post: map to a fixed 16-colour palette with 4x4 Bayer dither |
| 14 | Handheld 4-shade | Four shades of green-grey | Post luminance → 4-step ramp lookup, low-res `SubViewport`, slight LCD grid and ghosting (blend with previous frame) |
| 15 | VHS tape | Chroma bleed, tracking wobble, tape noise | Post: offset R and B channels, horizontal sine wobble on UV.y bands, noise lines, softened luma, timestamp overlay |
| 16 | Arcade CRT | Scanlines, bloom, curved glass | Post: barrel distortion, scanline mask, aperture-grille RGB mask, phosphor glow via `Environment` glow, vignette |
| 17 | Neon vector | Black world, glowing wireframe edges | Unshaded black materials + wireframe/edge shader (barycentric edges in `fragment()`), emissive colours, strong glow, trails via feedback buffer |
| 18 | Synthwave grade | Magenta/cyan grade, sunset gradient, grid glow | LUT grade to magenta/cyan, emissive grid textures on floors, glow + chromatic aberration in post |
| 19 | Thermal optics | Heat-camera palette: hot bodies, cold walls | Per-material "heat" value in a custom buffer (or albedo alpha), post maps it through an ironbow gradient; noise and a reticle overlay |

## Recommended shortlist (pick one)

The deciding constraint: **4 players, 40 enemies alive, smoke, sparks, brass and explosions, all at once.** The style must keep yellow henchmen, red captains and four heroes readable through that chaos, and run at 60 fps with ragdolls.

| Rank | Style | Why it fits | Risks | Readability levers |
|---|---|---|---|---|
| 1 | **Cel-shaded 3D (5)** with an 80s grade | Outlines separate silhouettes from busy backgrounds; flat bands make yellow/red coding pop through smoke; cheap to author (flat albedo, simple materials); the Saturday-cartoon look (6) can be reached by thickening outlines and flattening further | Outline flicker on distant crowds; can read as "kids' game" without the grade | Outline width by distance; rim light on heroes; desaturate environment 20% vs characters |
| 2 | **80s action film (1)** | Best sells the straight-faced sincerity: it looks like a real film the heroes believe they are in. Glow and haze make muzzle flash and brass gorgeous | Realism makes crowds noisy; smoke and fog can bury enemies; heaviest on GPU and art cost | Strong emissive on muzzle flashes; colour-coded uniforms at high saturation against a desaturated set; fog density capped by intensity |
| 3 | **PS1 low-poly (10)** | Fast content production for a small team; nostalgic; low-poly crowds of 40 are cheap; jank amplifies the comedy | Vertex jitter and dither can hurt target reading at range; risks reading as a meme style | Disable affine warp on characters, keep it on the environment; flat unlit uniforms; 360p internal res minimum |

Overlay styles (usable on top of any winner, not as the main look): **Synthwave grade (18)** or **Arcade CRT (16)** for the aura state and menus; **VHS tape (15)** for the redacted briefing and replays; **Thermal optics (19)** as a later power-weapon or aura vision gag.

Recommended next step: grey-box Section 1-C with the shortlist as three swappable `Environment` + material presets, 40 dummies on screen, then the director cuts to one.

## Character design rules

- **Original designs only.** No real actor likenesses, no existing film characters, no recognisable costumes or props lifted from specific films. Archetypes are fine; faces, names and outfits are ours.
- **Heroes: triangles.** Broad shoulders, yoked traps, tiny waists, huge jawlines, often bare-chested or in torn tanks. Silhouette must read from behind at 30 m: each hero has one distinct shape key (cigar and flat-top, bandana and bow, headset and slick hair, joint, sweat-soaked headband and permanently red face). Sincere expressions, never winking.
- **Henchmen: one silhouette, colour-coded by rank** (decisions log #34). Black uniforms with red shoulder boards and an AK, hat variants side cap / steel helmet / ushanka. Captains in olive with a red-band peaked cap, gold boards and a pistol. The General in teal and gold under a medal rack; his mutant form grey-green at 1.4x hero height. Built by `godot/art/villains/build_villains.py`.
- **Captains: red.** Red suit or red beret plus a different silhouette element (peaked cap or beret, sidearm pointed forward, sash). Must be findable in a crowd of 40 yellows inside 0.5 s.
- **Lizard leadership** is only revealed at the top (the villain). Henchmen are ordinary humans and never show lizard features.
- **Colour budget.** Yellow and red are reserved for enemies; hero palettes avoid saturated yellow and red (use olive, khaki, denim, bronze skin, black). Explosive props use a distinct hazard colour (orange-white stripes) so they are not confused with henchmen.
- **Aura glow** on heroes uses a colour no enemy uses (proposed: electric cyan), growing with charge (see `07-ui-hud.md`).
