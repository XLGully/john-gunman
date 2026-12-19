# Credits

## Third-party assets

- **Player character base mesh**: "Body Sketch 02" by westerly
  (https://sketchfab.com/westerly), https://sketchfab.com/3d-models/body-sketch-02-eb00c5f1bb9a4384886a12a18a1daceb
  Licence: CC BY 4.0, https://creativecommons.org/licenses/by/4.0/
  Changes: remeshed and decimated to about 1,900 triangles, flat shaded, vertex-painted
  (skin, fatigues, belt, boots, hair), red headband added, rigged with a 19-bone skeleton,
  and deformed into 5 "juice" growth stages (bigger shoulders, arms, chest). Built by
  `godot/art/commando/build_rig.py`. Source file kept untracked in `art-source/body_sketch_02/`.

- **Villain base mesh (the General and the mutant boss)**: "Bulky Male Bodybuilder Basemesh" by BIGE
  (https://sketchfab.com/ZBIGE), https://sketchfab.com/3d-models/bulky-male-bodybuilder-basemesh-da0fcff6b54147a4a13105090709a33a
  Licence: CC BY 4.0, https://creativecommons.org/licenses/by/4.0/
  Changes: remeshed and decimated to about 1,900 triangles, flat shaded, reshaped (the
  General deflated into a barrel-chested officer at 1.08x hero height, the mutant inflated
  at 1.4x), vertex-painted uniforms and faces, low-poly peaked caps, shoulder boards,
  epaulettes and buckle added, rigged with the hero's 19-bone skeleton. Built by
  `godot/art/villains/build_villains.py`. Source file kept untracked in
  `art-source/bulky_male_bodybuilder/`.
- **Henchmen and captains** reuse "Body Sketch 02" by westerly (above, CC BY 4.0), deflated to
  an ordinary build, repainted in uniforms, with hats and shoulder boards added by the same
  `build_villains.py`.

- **Death scream**: "Man frightened yelling" by EricSueiro (Freesound), published by freesound_community on Pixabay,
  https://pixabay.com/sound-effects/people-man-frightened-yelling-105006/
  Licence: Pixabay Content License, https://pixabay.com/service/license-summary/
  Used unmodified as `godot/audio/screams/man_frightened_yelling_105006.mp3`.

## Engine

- Made with **Godot Engine** 4.5.1 (https://godotengine.org), MIT licence, https://godotengine.org/license
  Copyright (c) 2014-present Godot Engine contributors. Copyright (c) 2007-2014 Juan Linietsky, Ariel Manzur.

## HUD font

Audiowide, copyright (c) 2012 Brian J. Bonislawsky DBA Astigmatic (AOETI). SIL Open Font License 1.1, full text in `godot/ui/hud_art/Audiowide-OFL.txt`.
