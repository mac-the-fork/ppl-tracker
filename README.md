# PPL Tracker

An iPhone app for running the r/Fitness **[Linear Progression Based PPL Program for Beginners](https://www.reddit.com/r/Fitness/comments/37ylk5/a_linear_progression_based_ppl_program_for/)**, written by u/Metallicadpa (account since deleted). The program is theirs; this app only tracks it.

It knows your next workout and the weight for every set, and it moves the weight up or down by the program's rules. You pick up your phone, lift, tap, and rest.

## What it does

- **Follows the rotation:** Pull A → Push A → Legs A → Pull B → Push B → Legs B, whatever days you lift.
- **Progression:** main lifts go up each successful session, with deloads after three counted misses. Accessories use double progression.
- **Logging:** sets are filled in ahead of time, so logging one takes a tap. AMRAP sets show your best at that weight.
- **Rest timer:** cues play over your music, and a notification covers the timer when the phone is locked.
- **During a workout:** supersets, warm-up ramps, swaps and your own variations. You can change the order when a machine is taken.
- **Progress:** lift charts with every session's sets, estimated maxes and a bodyweight trend against a lean bulk, maintain or cut goal.
- **Recaps:** a look back every four rotations.
- **Export:** your history as CSV files, for a spreadsheet or another app.
- **lb or kg.**
- **Private:** everything stays on the phone. No account, no server, no tracking.

## Documentation

- [docs/PROGRAM.md](docs/PROGRAM.md): the program's rules and how the app interprets them.
- [docs/DESIGN.md](docs/DESIGN.md): screens, design decisions and the evidence behind them.

When a choice affects training, the app picks what's best for strength, muscle and recovery over convenience. Both documents call this the golden rule.

## Building

Needs Xcode 16 or later and iOS 17 or later.

1. Open `PPLTracker.xcodeproj`.
2. To run on a device, set your own team under Signing & Capabilities, and change the bundle identifier (`com.macthefork.ppltracker`) to one of your own. The simulator needs neither.
3. Run the **PPLTracker** scheme.

The program rules live in `PPLCore`, a Swift package with its own tests:

```bash
cd PPLCore && swift test
```

## Layout

| Path | What's there |
|---|---|
| `PPLCore/` | The engine: catalog, progression, rotation, workout in progress, history, recaps. No UI. |
| `PPLTracker/` | The SwiftUI app: screens, SwiftData storage, notifications, rest-timer audio. |
| `docs/` | Program rules, design notes, and the privacy policy and support pages. |

## Feedback and forks

Tried it? Let me know what you think: [open an issue](../../issues) with feedback, bugs or ideas.

If you have your own ideas and want to build on this, fork it and go nuts. A different program, a different design, your own features: it's MIT licensed, so it's yours to change. The program rules live in `PPLCore`, so that's the place to start if you want to train differently.

## Disclaimer

This app is a training log, not medical or coaching advice. Check with a professional before starting a new program, and stop if something hurts.

## License

[MIT](LICENSE).
