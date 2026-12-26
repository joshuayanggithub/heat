# Heat

An iPhone and Apple Watch app for training. It records games with GPS and shows where you played, and it has strength, mobility,
plans and body measurements in the same app. Every exercise has a live 3D figure that shows the muscles at work.

Free, with no account and no server. Your data stays on your phone and in Apple Health.

> All pictures on this page come from a simulator. The games, sessions and body numbers in them are made up.

<p align="center">
  <img src="docs/media/replay.gif" width="230" alt="A soccer game played back on a satellite map">
  <img src="docs/media/exercise.gif" width="230" alt="3D figure doing a back squat, with the working muscles in red">
  <img src="docs/media/mobility.gif" width="230" alt="3D figure doing a long stretch for the hips and the back">
  <img src="docs/media/jump.gif" width="230" alt="3D figure doing a box jump">
</p>

## What it does

### Games: soccer, basketball, pickleball and running

Apple's Workout app saves no GPS path for these court and field sports. Heat records one on the watch, once each second.

<p align="center">
  <img src="docs/media/game-heat.png" width="215" alt="Heatmap of a soccer game">
  <img src="docs/media/game-runs.png" width="215" alt="Runs of a soccer game, coloured by speed">
  <img src="docs/media/game-stats.png" width="215" alt="Distance, top speed and sprints">
  <img src="docs/media/game-basketball.png" width="215" alt="Fast breaks on a basketball court">
</p>

- Heatmap, runs coloured by speed, replay and path on satellite pictures.
- Distance, top speed, sprints, laps, speed zones, effort in each period, and heart rate.
- The field comes from OpenStreetMap, and only when you tap the button. Without it, Heat fits a field to your movement.
- Export: a picture to share, GPX files of your paths, and CSV files.

### Strength

<p align="center">
  <img src="docs/media/strength.png" width="215" alt="Strength tab">
  <img src="docs/media/guide.png" width="215" alt="Page of the back squat with the 3D figure">
  <img src="docs/media/progress.png" width="215" alt="Graphs of the weight over eight weeks">
  <img src="docs/media/plans.png" width="215" alt="List of training plans">
</p>

- 122 exercises with steps, common mistakes and tips. Most mistakes have their own animation.
- Sets, repetitions, effort and a rest clock, in pounds or kilograms, on the phone and on the watch.
- Graphs and records for each exercise, and the sets for each muscle.
- 33 plans: push/pull/legs, 5×5, 5/3/1, soccer plans, and plans based on published interviews with athletes. Each line of an athlete plan
  says if it comes from the source or if Heat chose it. You can also make your own plan.

### Mobility

<p align="center">
  <img src="docs/media/mobility.png" width="215" alt="Mobility tab">
  <img src="docs/media/athletes.png" width="215" alt="Athlete sources with a rating for each source">
  <img src="docs/media/week.png" width="215" alt="Week tab with targets">
  <img src="docs/media/body.png" width="215" alt="Body tab with a 3D figure made from example numbers">
</p>

- 140 stretches and drills for the hip, ankle, knee, shoulder and back, with a guided timer.
- Filters by muscle, body area and type, such as hip internal rotation or band work.
- Band and weight moves keep their load, and Heat says when to go up.

### Week and Body

- **Week:** easy and hard minutes, strength days, mobility days and steps against your targets.
- **Body:** weight, body fat and tape measurements over time, with a 3D figure made from your numbers. It is an estimate.

### On the watch

<p align="center">
  <img src="docs/media/watch-routine.png" width="180" alt="Mobility routine on the watch">
  <img src="docs/media/watch-step.png" width="180" alt="One step of a routine, with repetitions and heart rate">
</p>

Games, strength sessions, guided mobility and the next day of your plan. A tap on the wrist marks each change.

## Build it

You need a Mac with Xcode 27, [XcodeGen](https://github.com/yonaskolb/XcodeGen) and an Apple developer team.

```sh
brew install xcodegen
cp Config/Local.xcconfig.example Config/Local.xcconfig     # write your team ID in this file
xcodegen generate
open Heat.xcodeproj
```

Change `com.joshuayanggithub.heat` in `project.yml`, `watchOS/HeatWatch/Info.plist` and the scripts to a bundle ID of your own.
The app needs iOS 17 and watchOS 10. When Health asks, choose **All Recorded Data and Future Data**.

To see a made-up game in the simulator, start a Debug build with `-demo soccer`, `-demo basketball`, `-demo pickleball` or `-demo run`.

## How it is made

| Folder | Content |
|---|---|
| `Packages/HeatCore` | All the math and rules, with no screen code: GPS clean-up, field fit, heatmap, sprints, plans, progress |
| `iOS/Heat` | The iPhone app (SwiftUI, SceneKit, MapKit, HealthKit) |
| `watchOS/HeatWatch` | The watch app |
| `tools/motion` | Python and Blender scripts that make the 3D figure and each movement |
| `tools/figure-shot` | Draws the same figure on a Mac, without a simulator |
| `tools/research` | Notes and sources for the athlete plans |
| `scripts` | Tests, screenshots and GPS export |

`scripts/core-tests.sh` runs the tests of the math. `scripts/typecheck.sh` checks that both apps compile. `scripts/sim-test.sh` runs the apps
from start to end on a paired iPhone and watch simulator.

## Privacy

- Heat has no server, no account and no tracking. The map pictures come from Apple Maps, as in every map app.
- The field lookup sends one point (the place of that game) to OpenStreetMap servers when you tap the button.
- Heat can send your sessions to a computer of your own. This is off until you give an address, and it never sends GPS or heart rate.

## Limits

- GPS on a wrist is accurate to about 3 to 5 m. On a small court the heat shows zones, not exact spots.
- The Strava connection is not tested with a real account.
- Heat is not medical advice. The knee and rehab parts do not replace a physiotherapist.
- No athlete made or approved the plans that name them. The app lists the source of each one.
- GOATA is a coaching style that no study has tested. The app says so at each move.

## Credits and licences

- **Muscles and bones** (`iOS/Heat/Figure/figure.bin`, and the muscle relief in `body.bin`): [Z-Anatomy](https://www.z-anatomy.com),
  [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/), based on BodyParts3D, © The Database Center for Life Science,
  CC Attribution 4.0 International. Changed for Heat: simplified, put in groups, put on a movable skeleton and coloured. The changed model, and the
  pictures of it in this repository, have the same licence, CC BY-SA 4.0.
- **Body figure:** [MakeHuman](http://www.makehumancommunity.org), CC0.
- **Field outlines:** © [OpenStreetMap](https://www.openstreetmap.org/copyright) contributors, ODbL. Satellite pictures: Apple Maps.
- **FIFA 11+:** the warm-up programme was made by FIFA's medical centre. The text and animations here are made for Heat.
