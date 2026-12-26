# Figures and movements of the Heat app

All tools are free: Blender 4.5+ and, for the body only, the MPFB extension (MakeHuman).

| Step | Command | Result |
|---|---|---|
| 1. Anatomy | `blender -b <Z-Anatomy file> --python anatomy.py`, then `anatomy_finish.py` on `out/anatomy.blend` | `out/anatomy.blend`: muscles in groups, bones, a movable skeleton |
| 2. Model for the app | `blender -b out/anatomy.blend --python export_figure.py` | `iOS/Heat/Figure/figure.bin` |
| 3. Movements | `./move.sh [-p] moves/<file>.py [id ...]` | `iOS/Heat/Figure/<id>.motion`, and with `-p` a check picture |
| 4. List pictures | `./thumbs.sh [id ...]` | `iOS/Heat/Figure/<id>.jpg` |
| 5. Check | `./check_files.sh` | the files in the app are exactly the movements and mistakes in `moves/` |
| Body tab | `./body_check.sh -m 1 0,90 male,178,80,15` | `iOS/Heat/Figure/body.bin` and `out/check/body.png` |
| The user's body in the animations | `SKIN_ONLY=1 blender -b --python body_figure.py` | `iOS/Heat/Figure/bodyskin.bin`; check it with `BODY=male,178,75,15 figure-shot …` |

- `movekit.py` is the movement library: body, things (bars, benches, machines) and the checks. `moves/README.md` tells how to write a movement.
- `rigkit.py` moves the skeleton. `out/rig.blend` is `out/anatomy.blend` with no meshes (it loads faster).
- `sheet.sh` puts many check pictures on one sheet. `new_stills.sh` renders a still picture in Blender (`squat.py` is its example).
- `out/` is not in Git.

## Licences

- Muscles and bones: Z-Anatomy, CC BY-SA 4.0, based on BodyParts3D, © The Database Center for Life Science, CC Attribution 4.0 International. `figure.bin`
  is a changed model and has the licence CC BY-SA 4.0. The app shows the credit lines (Week, Settings, Credits and licences).
- Body figure: MakeHuman, CC0. The muscle relief in `body.bin` is measured from the Z-Anatomy model, CC BY-SA 4.0.
