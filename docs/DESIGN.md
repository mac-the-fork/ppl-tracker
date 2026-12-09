# Design

How the app is built around [u/Metallicadpa's PPL program][post]: goals, screens, decisions and the evidence behind them. The program's own rules are in [PROGRAM.md](PROGRAM.md). Sections are referred to in code comments as "DESIGN n".

Decisions carry the date they were made.

---

## 1. Goals

1. **Follow the program without thinking about it.** The app knows the next workout, the target weight for every set, and when weight goes up or down.
2. **Log fast between sets.** Pre-filled sets, one tap to confirm, rest timer starts automatically.
3. **Coach the timing.** Rest timers with audio cues that play over music in headphones.
4. **Show progress outside workouts.** Lift trends, rep bests, bodyweight trend.
5. **A nudge to train.** A reminder in the afternoon on days without a workout yet.

**Golden rule:** when a design choice affects training, pick what's best for fitness outcomes (strength, muscle, recovery) over convenience or tidiness.

---

## 2. Platform and tech

| Area | Choice |
|---|---|
| Device | iPhone, designed on a 13 mini (5.4", 375 × 812 pt). One-handed use and large tap targets. |
| OS target | iOS 17+ |
| UI | SwiftUI |
| Engine | `PPLCore`, a Swift package with the program rules, tested with `swift test` |
| Storage | SwiftData, on device. No backend, no account. |
| Health | Not used. Bodyweight is entered by hand. |
| Notifications | Local notifications only (UserNotifications) |
| Audio | AVAudioSession, mixing with and ducking other audio for rest cues |
| Units | lb or kg (PROGRAM 14) |
| Distribution | App Store. |

---

## 3. Scope

### Included
- Program engine with [u/Metallicadpa's][post] rules (PROGRAM.md)
- Rotation-based Today screen, with a tappable rotation track
- Focused workout logging, with reordering and swaps
- Rest timer: audio over music, with a notification as fallback
- Starting-weight setup for the main lifts
- Progress: lift charts and bodyweight
- Weigh-in entry
- Afternoon workout reminder
- Exercise guides (cues, common mistakes, your notes)
- Optional ab work on deadlift and squat days
- Recaps every four rotations
- History export as CSV

### Not included
- Food logging or barcode scanning
- Apple Watch
- Android

---

## 4. Screens

**Visual style: "Paper and ink"** (chosen 2026-11-10):
- Cream paper background, with hairline-outlined cards instead of filled ones.
- Ink-colored type and primary buttons.
- Rust used only for good news (weight going up, bests).
- Fonts: New York (serif) for headings and numbers, SF for everything else.
- Follows the phone's light or dark setting, with a warm dark palette.
- Defined in `PPLTracker/Theme.swift`.

Kept from early prototypes:
- "Beats your best" on the AMRAP set
- "Weight goes up today"
- The rotation track
- The main lift hero card
- The **focused** logging layout

### 4.1 Tabs
**Today · Progress · Recaps.** Settings sit behind a gear icon. Recaps holds a look back every four rotations (section 4.11).

### 4.2 Today
- Date
- **Rotation track:** six cells, Pull Push Legs Pull Push Legs, with today highlighted and done/next states
  - **Tappable** (decided 2026-11-29): done and later cells open the workout in one card layout matching Today (main lift card, then an accessory card with superset bars), read-only. **Done** ("Done · date", "ended early" when it was) shows the latest saved workout of that type: each lift's weight with that day's reps ("10, 9 · then 95 lb × 8" if the weight dropped), "Best at this weight" for a main-lift rep best, where the weight went next time ("then up to 160 lb"), and the note. **Coming up** ("Coming up · current weights") shows each lift's scheme and current weight with the usual exercises, "Weight goes up" where it applies, and the footer "Weights may go up before you get there." The next cell isn't tappable, since Today already shows it.
- Workout name (e.g. Pull A)
- **Main lift hero card:** lift name, today's weight, scheme, change from last time, small trend line, best reps at this weight
- **Accessory list:** name, scheme, today's weight, and "Weight goes up today" (or "Weight goes down today") where it applies
- **Start workout**

### 4.3 Workout: focused layout
Shows only what's needed at the bar:
- Exercise name, plus ⓘ for the exercise guide and your notes (PROGRAM 13)
- **Normal sets:** large weight and reps, set-progress dots, steppers for weight (one plate step) and reps (±1), **Log set**
- **AMRAP set:** large rep counter with − and +, and one line, e.g. "Clean reps only · 7 beats your best at 235 lb"
- **Skip exercise**
- **Main lifts, before the first set:** the warm-up ramp
- **After a failed main-lift session:** the "Count this miss? / Bad day" prompt
- **Note:** a free-text field on the workout, for how it felt or anything else

### 4.4 Rest
- Large countdown with a progress bar, plus −15 s, +15 s and Skip
- The weight and reps just logged, with one line of context (e.g. "1 short of a best", "top of the range")
- **Up next:** the next set, or for a new exercise, its name, scheme and "Load X lb"
- **Tap Up next (ⓘ)** to open that exercise's guide and your notes, the same sheet as on the workout screen (decided 2026-11-24). It opens at half height so the countdown stays visible, and stays open when rest ends. In a superset, each exercise opens its own guide. No tips or stats on the rest screen itself: too cluttered.
- **When rest ends,** the app returns to the workout screen on its own

### 4.5 Fixing a typo (decided 2026-11-14)
- **One editor everywhere:** weight, reps, Save and Delete this set.
- **Rest screen:** "Logged 72.5 kg × 5 · Edit" edits the set just logged. The corrected weight carries forward to the next set. Delete steps the workout back so that set comes up again.
- **Review:** "Your sets" lists each logged exercise. Tap a set to edit or delete it before saving. Miss prompts and "Next time" update from the corrected log.
- Saved workouts and weigh-ins can't be edited.

### 4.6 Workout summary
- Rotation track updated
- Sets logged, each editable (section 4.5)
- **Bests today**
- **Going up next time** (main lift and accessories)
- Strike status for any missed lift
- The next workout

### 4.7 Unfinished workouts
- The workout in progress is saved after every action (logged set, skip, rest change, End) as a single snapshot, so it survives iOS closing the app in the background.
- The snapshot is deleted when the workout is saved or discarded. There's only ever one.
- **On launch, last activity within 6 hours:** the app goes straight back into the workout, rest timer included.
- **Older:** the app asks "You have an unfinished Pull A from Tuesday", with **Review and save**, **Discard** or **Decide later**. Start workout asks the same question rather than overwriting it.
- A late-saved workout keeps its original date and real duration.

### 4.8 Launch splash
- **On launch**, a framed quote card fades after 3 seconds or on tap.
- **The quote matches the next workout**: one per workout, no person twice.
  - Pull A: Ronnie Coleman
  - Push A: Arnold Schwarzenegger
  - Legs A: Mark Rippetoe
  - Pull B: Henry Rollins
  - Push B: Archimedes
  - Legs B: Muhammad Ali
- **Properly attributed quotes only.** Sources checked 2026-12-01:
  - **Coleman:** worded as quoted in [u/Metallicadpa's post][post].
  - **Schwarzenegger:** from *Pumping Iron*. The app's version is lightly cleaned up from the original, kept that way on purpose (decided 2026-12-01).
- **Full names, no subtitles** (decided 2026-12-05; subtitles like "Seven-time Mr. Olympia" were added 2026-11-24 and dropped). Edited in `PPLTracker/Splash.swift`.

### 4.9 Progress
- **Lifts:** the five main lifts, each with a sparkline, current working weight and gain since start
- **Lift detail:**
  - Stat tiles for working weight and estimated max
  - Toggle between working weight and estimated max
  - Chart with a crosshair and tooltip, rep-best markers and deload markers
  - History: every session, newest first, with the weight and each set's reps ("Dec 8 · 255 lb · 5, 5, 7"). Rep bests are marked with a dot and deloads are labelled.
- **Estimated max** uses the Epley formula on the AMRAP set: `weight × (1 + reps / 30)`
- **Body:** daily weigh-ins as dots, the 7-day average as a line, and the target pace as a dashed line. Stat tiles for the 7-day average and the 4-week trend.
  - **4-week trend** (decided 2026-11-24): a line fitted to the last 28 days of weigh-ins, shown per week against the goal's pace. Needs 12 weigh-ins over 21 days, counted from the day the goal was chosen. Replaced a comparison of two 7-day averages: in a simulation of a lean bulk on pace (0.6% daily noise, an assumption), that showed a loss about 18% of the time; this shows one about 1%.

### 4.10 Settings
- Units: lb or kg (PROGRAM 14)
- Goal: lean bulk, maintain or cut (PROGRAM 15)
- Workout reminder: on/off and time
- Rest times by exercise type (PROGRAM 10)
- Ab work on/off
- Your variations, with swipe to delete (history is kept)
- Your data: **Export history** opens the share sheet with two CSV files (see below)
- Starting weights
- Working weights can also be corrected by hand from Today.

**Export** (decided 2026-12-08): for keeping history outside the app, a spreadsheet, or taking it to another app. Nothing leaves the phone unless you send it.
- `PPL workouts <date>.csv`: one row per logged set, oldest first. Columns: Date, Workout, Exercise, Set, Weight, Unit, Reps, Ended early, Note. Skipped exercises have no rows.
- `PPL weigh-ins <date>.csv`: Date, Weight, Unit.
- Every record keeps the unit it was entered in, never converted or rounded, so a file can mix lb and kg if you switched.
- Standard CSV in UTF-8 with a byte-order mark, so it opens cleanly in Excel, Numbers and Google Sheets. Dates are `yyyy-MM-dd HH:mm` in local time.
- Export only. There is no import.

### 4.11 Recaps (decided 2026-11-24)
A motivating look back at strength, every four rotations (24 workouts). It reports and celebrates; it never gives nutrition or training advice, and nothing in the program depends on it.
- **Why four rotations:** in a simulation with 4% session noise (Grgic et al. 2020) and 2% true gain per rotation, the five main lifts together showed a real change 67% of the time after two rotations, 91% after three and 99% after four. One lift alone: 62% at four. The gain rate is an assumption, so treat it as a guide.
- **Follows the program, not the calendar.** A slow rotation only delays it. There's no minimum number of days: that was for a bodyweight section, which was dropped.
- **Three parts:**
  - **You lifted:** weight × reps over every logged set, with small bars beside it for the latest six recaps. Bars start at zero and have no labels, percentages or up/down wording. None on the first recap.
  - **Since last recap:** each main lift's working weight at the end of the last recap and of this one ("Since you started" on the first). "Deload" explains a lower weight; "Skipped" if it wasn't done.
  - **Top set:** the 5+ set with the most reps past 5, among new bests (estimated max), so an easy set after a deload can't win. Ties go to the more recent. Only when every set of the lift was logged, and not the first time a lift is done. With no new best it shows the most reps past 5 without calling it one; with none past 5 the card is hidden. It's only ever a look back, never a target, so it doesn't encourage grinding.
- **Dumbbells** are entered as the weight of one, and count twice in the total, except the dumbbell overhead extension (one dumbbell, both hands). Variations follow the exercise they vary. The first-weight hint says "Enter the weight of one dumbbell". Bodyweight exercises count added weight only. Progression isn't affected.
- **The tab:** named Recaps, titled "Rotation Recaps". "Recap 3" over a four-part bar, one part per rotation, with "10 workouts until next recap", then past recaps ("Recap 2", "Recap 1"), newest first, with the latest marked "New" until opened. Opened, the heading is "Rotation Recap 2" with the rotations and dates under it. Worked out from history, so past recaps appear straight away.
- **Considered and dropped:** calorie nudges, streaks, scores, nicknames, comparing lifts by percentage, plate milestones, a grid of completed lifts, and "old heavy is now a warm-up".

### 4.12 First run
- **Welcome** (decided 2026-12-08), once, on a fresh install only: "PPL", a line on what the program is, "Based on the PPL program by u/Metallicadpa.", and **lb or kg** (preselected from the phone's region), so starting weights are entered in the right unit. No tour: everything else is learned by using the app. The launch quote is skipped that first time.
- **Start** opens the starting-weights screen: goal, then the five main lifts (PROGRAM 9). Until all five are set, Today also shows "Set starting weights (n of 5)".
- Notification permission is asked when first needed: turning on the reminder, or the first rest timer.

---

## 5. Notifications

| Notification | Default | Behavior |
|---|---|---|
| **Workout reminder** | On, 4:00 pm | Content: the next workout and its main lift, e.g. "Pull A today: deadlift 235 lb". Scheduled ahead for the coming days. Starting a workout cancels that day's reminder. Action button: **Rest day today**, which silences it until tomorrow. |
| **Rest timer end** | On | Fires when the app is in the background or the phone is locked. The audio cue covers the foreground. |

### Rest timer audio
- **App in the foreground:** play a short cue at 0:15 left and at 0:00. Use an audio session that mixes with and briefly ducks music, so it's audible through headphones.
- **App in the background or phone locked:** rely on the scheduled local notification. It uses the default sound, which doesn't duck music and is silenced by the side switch or a Focus mode.
- The timer is based on an end timestamp, not a running counter, so it stays correct after backgrounding.

---

## 6. Data model

The rules live in `PPLCore` as plain Codable values; the app stores them with SwiftData (`PPLTracker/Persistence.swift`).

| Record | Fields | Notes |
|---|---|---|
| `ProgramRecord` | `stateData`, `settingsData` | One row. `ProgramState` (next workout, each exercise's working weight, strikes, last reps, usual choices) and `ProgramSettings` (units, goal, rest, ab work, your variations and notes) stored as JSON. |
| `SessionRecord` | `date`, `workoutRaw`, `logData`, `note`, `endedEarly`, `unitRaw` | One saved workout. `logData` is a `SessionLog` as JSON: each exercise logged, its sets, and which misses were counted. |
| `BodyweightEntry` | `date`, `weight`, `source`, `unitRaw` | One weigh-in. `weight` was stored as `pounds` before kilograms existed. |

- **Units:** saved workouts and weigh-ins keep the unit they were entered in and are converted when read, so switching never rewrites them (PROGRAM 14).
- **The workout in progress** is a single snapshot file, `active-workout.json`, not a SwiftData record (section 4.7).
- **Today-only swaps** chosen on Today are kept in UserDefaults until the workout is saved or discarded.
- **Progression** is worked out by `PPLCore` when a workout is saved and written to `ProgramState`. Charts and recaps read saved workouts.
- **Export** reads saved workouts and weigh-ins without changing them (section 4.10).
- **Exercise IDs are stable,** so renaming an exercise never breaks its history.

---

## 7. Evidence notes

- **[Grgic et al. 2020 (Sports Medicine – Open)](https://pubmed.ncbi.nlm.nih.gov/32681399/):** test-retest reliability of one-rep-max tests. 32 studies, 1,595 participants; median ICC 0.97 (0.64–0.99), median variation (CV) 4.2% (0.5–12.1%). Why one session can't show whether a lift is really moving, and the basis for the 4% lift noise in the recap timing estimate. It covers max tests, and the app estimates max from reps, so the app's numbers may be noisier. *Taken from the abstract; full text not read.*
- **Goal pace:** lean bulk about +0.25–0.5% of bodyweight a week, the basis for the goal's target band (PROGRAM 15). *The app gives no calorie or nutrition advice (decided 2026-11-24), since weight and lifting alone can't support it.*

[post]: https://www.reddit.com/r/Fitness/comments/37ylk5/a_linear_progression_based_ppl_program_for/
