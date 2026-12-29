# Rev Counter

An iOS game that is nothing but a rev counter, wired to a simulated engine, an 8-speed
automatic and a car you never see. Two cars: a classic V8, and a 2014 Maserati Ghibli S Q4
with its twin-turbo V6 and all-wheel drive. A third mode puts the Ghibli's whole instrument
cluster on the screen, with working lights, signals, warnings, drive modes and centre display.
A fourth is the Ghibli's dashboard with its touchscreen, two knobs and climate panel, all of which work.

<img src="Docs/screenshot.jpg" width="300" alt="The rev counter with speed readout, temperature gauge, start button, N/D selector and pedals">
<img src="Docs/screenshot-ghibli.jpg" width="300" alt="The same dashboard in Ghibli mode, with a blue dial and metal pedals">

<img src="Docs/screenshot-full-screen.jpg" width="610" alt="Ghibli Full Screen: speedometer, centre display with a check engine warning, rev counter and the controls below">

<img src="Docs/screenshot-touchscreen.jpg" width="610" alt="Ghibli Touchscreen: the dashboard with clock, vents, touchscreen, knobs and climate panel">

## Playing

- **The menu at the top** changes modes. The one you leave is switched off and parked.
- **Start/Stop** cranks or kills the engine. It only starts in N.
- **Throttle and brake** are analog: the higher your finger on the pedal, the harder it is pressed. Both work at once.
- **The Ghibli's seatbelt light** blinks and chimes from the moment the engine starts. Tap the light to silence it.
- **N / D** selects neutral or drive. In D the car creeps, so keep a finger on the brake.
- While the engine is cold it idles fast, and a soft limiter holds it to 3000 rpm, rising to the red line (6000, or 6500 in the Ghibli) when warm.

### Ghibli Full Screen

Held sideways. Hold the brake and press **Start/Stop**; without the brake it only switches the ignition on.

- **Light switch**: off, AUTO, position lights, low beam. AUTO follows the time of day, or the day or night you pick in the display. High beam and fog lights have their own buttons.
- **Tap any warning light** to trigger that fault, with its chime and message in the display. Tap again to repair it. Some faults affect the car.
- **Turn signals, hazards, horn, parking brake, cruise control** all work.
- **P R N D M**: hold the brake to leave P. In M, or for a moment in D, the **- / +** paddles shift.
- **SPORT** opens the exhaust and sharpens throttle and shifts, **I.C.E.** softens everything, and neither lit is Comfort.
- **The display** is worked with the round pad or by swiping: speed, performance, vehicle, trips, economy, messages and settings. Tap its upper corners to change what they show.
- Odometer, fuel, trips and settings are remembered.

### Ghibli Touchscreen

Held sideways. The three buttons on the right look at the whole dashboard, the screen or the climate panel; swiping the dashboard does the same.

- **Left knob**: turn for volume, push for on and off. **Right knob**: turn to tune or scroll, push to enter. Turn them round the rim, or drag from the middle.
- **Radio** with presets (hold to store), direct tuning, **player** with USB, SD card, disc and Bluetooth, **controls** for seats and wheel, **climate** front and rear, **navigation** with spoken guidance, **phone** and **settings**.
- **Below the screen**: temperature, hazard lights, climate keys, SD flap and disc slot. Tap the last two to put something in.
- Set a destination and the car drives there by itself.
- English and German work; the unit's other four languages are listed but greyed out.
- The phone is only simulated: it never uses the real one, its contacts or its network.

## Building

Open `RevCounter.xcodeproj` in Xcode 27, pick your team under Signing & Capabilities and run.
Requires iOS 18 or later. There are no dependencies.

## How it works

| Part | File |
| --- | --- |
| What makes each car different: engine, turbos, gearing, chassis | `RevCounter/Simulation/CarSpec.swift` |
| Engine: manifold filling, friction, idle control, limiters, warm-up | `RevCounter/Simulation/Engine.swift` |
| Gearbox control: shift map, clutch hand-over, lock-up | `RevCounter/Simulation/Transmission.swift` |
| Torque converter, clutches, tyres, brakes, car | `RevCounter/Simulation/Drivetrain.swift` |
| Engine sound, synthesized live one combustion at a time | `RevCounter/Audio/EngineSynth.swift` |
| What gives each engine its own voice | `RevCounter/Audio/EngineVoice.swift` |
| Full Ghibli cluster: ignition, lights, signals, faults, trip computer, display menus | `RevCounter/Simulation/Cluster.swift` |
| Chimes, relay tick, horn | `RevCounter/Audio/Chime.swift`, `ClusterSounds.swift` |
| The full cluster on screen | `RevCounter/Views/ClusterScreen.swift`, `ClusterView.swift`, `CentreScreen.swift` |
| Touchscreen: pages, radio, player, climate, phone, settings | `RevCounter/Simulation/HeadUnit.swift`, `HeadUnitTypes.swift` |
| Its navigation and streets | `RevCounter/Simulation/Navigation.swift`, `StreetMap.swift` |
| Music written by the app itself, and the loudspeakers | `RevCounter/Audio/Composer.swift`, `HeadUnitAudio.swift` |
| The dashboard, and the pages on its screen | `RevCounter/Views/HeadUnitScreen.swift`, `Touch*.swift`, `NavPages.swift`, `MapCanvas.swift`, `TileIcon.swift` |
| The instruments | `RevCounter/Views/RevCounterView.swift`, `GhibliDialView.swift` |

The simulation runs at 2000 steps per second.

The Ghibli is tuned to published figures (410 PS, 550 N·m, 0-100 km/h in 4.8 s, 284 km/h).
Gear ratios, final drive and firing order are estimates, and its sound is modelled, not
sampled or matched to a recording.

The touchscreen's layout and wording follow the pictures in Maserati's own Touch Control booklets.
Pages the booklets don't show, such as the dial pad, are drawn in the same style. All music, artists
and contacts are made up, and the map of Modena uses real street names but is only a sketch.

This is a fan project with no connection to Maserati.

## Tools

These run on a Mac, without a simulator:

```sh
Tools/run-sim-tests.sh                     # scripted test drives with pass/fail checks
Tools/run-cluster-tests.sh                 # the full cluster's electronics
Tools/run-head-unit-tests.sh               # the touchscreen, including 160,000 random presses
Tools/render-sound.sh out.wav out.png      # test drive as audio plus spectrogram
Tools/render-dial.sh out.png 1024 3000     # the dial at a given size and rpm
Tools/render-cluster.sh out.png 1300 night lights drive   # the full cluster
Tools/render-head-unit.sh out.png 3 en radio climate map  # pages of the touchscreen
# add ghibliSQ4 to render-sound.sh, or ghibli to render-dial.sh, for the other car
```

## License

Free to use, change and share under the [MIT License](LICENSE).
