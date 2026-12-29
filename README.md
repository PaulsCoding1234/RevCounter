# Rev Counter

An iOS game that is nothing but a classic rev counter, wired to a simulated V8, an
8-speed automatic and a car you never see.

<img src="Docs/screenshot.jpg" width="300" alt="The rev counter with speed readout, temperature gauge, start button, N/D selector and pedals">

## Playing

- **Start/Stop** cranks or kills the engine. It only starts in N.
- **Throttle and brake** are analog: the higher your finger on the pedal, the harder it is pressed. Both work at once.
- **N / D** selects neutral or drive. In D the car creeps, so keep a finger on the brake.
- While the engine is cold it idles fast, and a soft limiter holds it to 3000 rpm, rising to 6000 when warm.

## Building

Open `RevCounter.xcodeproj` in Xcode 27, pick your team under Signing & Capabilities and run.
Requires iOS 18 or later. There are no dependencies.

## How it works

| Part | File |
| --- | --- |
| Engine: manifold filling, friction, idle control, limiters, warm-up | `RevCounter/Simulation/Engine.swift` |
| Gearbox control: shift map, clutch hand-over, lock-up | `RevCounter/Simulation/Transmission.swift` |
| Torque converter, clutches, tyres, brakes, car | `RevCounter/Simulation/Drivetrain.swift` |
| V8 sound, synthesized live one combustion at a time | `RevCounter/Audio/V8Synth.swift` |
| The instrument | `RevCounter/Views/RevCounterView.swift` |

The simulation runs at 2000 steps per second.

## Tools

These run on a Mac, without a simulator:

```sh
Tools/run-sim-tests.sh                     # scripted test drives with pass/fail checks
Tools/render-sound.sh out.wav out.png      # test drive as audio plus spectrogram
Tools/render-dial.sh out.png 1024 3000     # the dial at a given size and rpm
```

## License

Free to use, change and share under the [MIT License](LICENSE).
