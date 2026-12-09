# The program

The rules the app follows, and how it reads them.

**Credit:** this is **[A Linear Progression Based PPL Program for Beginners](https://www.reddit.com/r/Fitness/comments/37ylk5/a_linear_progression_based_ppl_program_for/)** by **u/Metallicadpa** (account since deleted), posted on r/Fitness. The program is theirs; this app only tracks it. Where [u/Metallicadpa's post][post] is ambiguous, the reading used here is marked **[interpretation]**. Choices it leaves open were made by one rule:

> **Golden rule:** when a choice affects training, pick what's best for fitness outcomes (strength, muscle, recovery) over convenience or tidiness.

Sections are referred to in code comments as "PROGRAM n". Screen and design decisions are in [DESIGN.md](DESIGN.md).

---

## 1. Rotation

- Six workouts in a fixed order: **Pull A → Push A → Legs A → Pull B → Push B → Legs B**, then repeat.
- The app always serves the **next workout in the sequence**, not a workout tied to a weekday. Rest days are simply days without a workout. This supports 5 or 6 lifting days a week with no rule changes.
- [u/Metallicadpa's post][post] recommends PPLRPPL or PPLPPLR. The app doesn't enforce rest days.
- Legs A and Legs B are identical. The A/B labels keep the cycle at six.

## 2. Workouts

**Pull A / Pull B**
| # | Exercise | Sets × reps | Type |
|---|---|---|---|
| 1 | Deadlift (A) / Barbell row (B) | A: 1 × 5+ · B: 4 × 5, 1 × 5+ | Main |
| 2 | Lat pulldown *or* pull-up *or* chin-up | 3 × 8–12 | Accessory |
| 3 | Seated cable row *or* chest-supported row | 3 × 8–12 | Accessory |
| 4 | Face pull | 5 × 15–20 | Accessory |
| 5 | Hammer curl | 4 × 8–12 | Accessory |
| 6 | Dumbbell curl | 4 × 8–12 | Accessory |

**Push A / Push B**
| # | Exercise | Sets × reps | Type |
|---|---|---|---|
| 1 | Bench press (A) / Overhead press (B) | 4 × 5, 1 × 5+ | Main |
| 2 | Overhead press (A) / Bench press (B), the opposite press | 3 × 8–12 | Accessory |
| 3 | Incline dumbbell press | 3 × 8–12 | Accessory |
| 4a | Triceps pushdown | 3 × 8–12 | Superset with 4b |
| 4b | Lateral raise | 3 × 15–20 | Superset with 4a |
| 5a | Overhead triceps extension | 3 × 8–12 | Superset with 5b |
| 5b | Lateral raise | 3 × 15–20 | Superset with 5a |

**Legs A / Legs B**
| # | Exercise | Sets × reps | Type |
|---|---|---|---|
| 1 | Squat | 2 × 5, 1 × 5+ | Main |
| 2 | Romanian deadlift | 3 × 8–12 | Accessory |
| 3 | Leg press | 3 × 8–12 | Accessory |
| 4 | Leg curl | 3 × 8–12 | Accessory |
| 5 | Calf raise | 5 × 8–12 | Accessory |

**Abs** (optional; [u/Metallicadpa's post][post] says "a few sets on deadlift and squat days"): **3 × 10–15**, added at the end of **Pull A, Legs A and Legs B** when Ab work is on in Settings (default on).
- Default: **decline crunch** (bodyweight plus a plate).
- Alternatives: cable crunch, hanging leg raise, ab wheel rollout.
- It progresses like any accessory (top of the range on every set, then add weight).
- Timed planks aren't supported.

## 3. Main lifts

- **Tracked independently:** squat, deadlift, bench press, overhead press, barbell row. Each has its own working weight, strike count and history.
- The **secondary press** on push days (3 × 8–12) is a separate accessory with its own weight. It is not tied to the main lift's working weight.
- **Increments per successful session:**
  - Bench, overhead press, row, squat: **+5 lb**
  - Deadlift: **+10 lb**
- **Success:** every prescribed set reaches 5 reps. The AMRAP (5+) set counts as a success at 5 or more.
- **AMRAP:** as many reps as possible **with good form**, not to failure. The wording reinforces that: the live indicator reads "Clean reps only · 7 beats your best".

## 4. Failure and deload

- **Genuine failure:** any working set of a main lift under 5 reps.
- When saving a failed session, the app asks: **"Count this miss?"**
  - **Count it** (genuine strength failure): the strike count goes up by 1 and the weight stays the same next session.
  - **Bad day** (poor sleep, food or recovery): no strike, and the weight stays the same next session.
- **Three counted misses in a row** on the same lift: the next session's working weight is **current × 0.9, rounded down to the nearest 5 lb**, and strikes reset to 0.
- A successful session resets strikes to 0.

## 5. Accessories (double progression)

- Each accessory has a rep range (e.g. 8–12, or 15–20) and its own working weight.
- After a session:
  - **Every set at the top of the range** → next session's weight goes up by one increment. [u/Metallicadpa's post][post] says "3 sets of 12". **[interpretation]** For 4- and 5-set exercises this means the top of the range on **all** sets, so load only goes up once all the prescribed volume is solid.
  - **Any set below the bottom of the range** → next session's weight goes down by one increment.
  - Otherwise, the weight stays the same.
- **Increment:** 5 lb (2.5 kg) for every accessory.
- **Pre-fill:** weight = current working weight. Reps = what was done on the same set last time, or the bottom of the range after a weight change.
- **Lateral raises** appear in two supersets on push day. **[interpretation]** They're tracked as **two separate entries** ("Lateral raise (with pushdowns)" and "Lateral raise (with overhead extensions)"), each with its own weight and progression. The second block is done fatigued, so judging all 6 sets together would stall progress.
- **Vertical pull** (lat pulldown, pull-up or chin-up): lat pulldown by default; make another one your usual through swaps (section 13). Each option keeps its own history.
- **Bodyweight options** (pull-ups, chin-ups) are tracked as reps at bodyweight plus optional added weight. Progression: add reps up to the top of the range, then add weight.

## 6. Dropping weight partway through (decided 2026-11-12, golden rule)

- **Accessories:** lowering the weight to stay in the rep range with good form is correct training. Next time starts at the lowest weight used and goes back up by the normal rule. Review says "Down to 20 lb · you dropped weight mid-exercise".
- **Main lifts:** the working weight is the first set's weight. Any later set at a lower weight counts as a miss at that weight (with the usual "Count it / Bad day" prompt), not a reset to the lower weight.

## 7. Supersets

- In a superset pair (A then B), there is **no rest after A** and the rest timer starts after B.
- The workout screen goes straight from A to B, then into rest.
- **Cues:** on Today, superset pairs are grouped under a "Superset · back to back, no rest between" label. The rest screen before a superset says "Superset next · set up both" with both weights. During it, a line reads "Superset · next: lateral raise, no rest" or "then rest".

## 8. Warm-ups (main lifts only)

- Shown as guidance, not logged sets. From [u/Metallicadpa's example][post] (200 lb → bar × 10, 95 × 10, 135 × 5, 185 × 3):
  - Bar (45) × 10
  - 47.5% × 10
  - 67.5% × 5
  - 92.5% × 3

  These percentages reproduce that example exactly.
- Round to the nearest 5 lb and drop any ramp set at or below the bar. **[interpretation]** For deadlifts, the first warm-up is 135 (bar with standard plates) rather than the bare bar.

## 9. Starting weights

- For each main lift, a guided flow following [u/Metallicadpa's post][post]: start with the bar, add weight in sets of 5, and tap **"Bar slowed down"**. The starting weight is that weight minus 5 lb.
- The flow can be skipped by entering known weights directly.
- **Where it appears:** Today shows "Set starting weights (n of 5)" until all five are set. Tapping Start workout when today's main lift has no weight opens the flow for that lift, and the workout starts once it's saved. Also in Settings.
- **Accessories:** a weight is entered on first use. The prompt suggests something doable for about 10 reps (or about 17 on a 15–20 exercise).

## 10. Rest defaults

[u/Metallicadpa's post][post] says 3–5 min for the main lift and 1–3 min for everything else, and not to worry much about it. Defaults below, each **changeable in Settings** by exercise type:

| Exercise type | Default rest |
|---|---|
| Main lift | 4:00 |
| Compound accessory (presses, rows, pulldowns, RDL, leg press) | 2:00 |
| Isolation (curls, triceps, laterals, face pulls, leg curls, calves) | 1:30 |
| Between superset halves | none |

## 11. Ending a workout early

**[interpretation]**, chosen by the golden rule. The program depends on hitting each muscle group about twice a week. Repeating an unfinished workout would push back every other day type and lower their frequency.

- **The workout counts, and the rotation advances** to the next workout.
- **Logged exercises** progress normally.
- **Skipped exercises** keep their current weight. A skip is never treated as a miss: no strike and no weight drop.
- **A skipped main lift** also keeps its weight and strikes. With A/B alternation, its next turn is about a week away. That's slower for that one lift, but better than delaying the whole rotation.
- **If workouts often end early,** say 3 of the last 6, the summary points it out ("Sessions are running long. Consider shorter accessory rests."). This is a hint only.

## 12. Changing the order (decided 2026-11-14)

- **For when a machine is taken:** tap the workout title ("Legs A · 3 of 6 ⌄") to open the full workout, then drag ≡ to change what comes next.
- **The full workout** lists every exercise: done ones with their weight and reps and a ✓, the current one marked "Now", the rest with scheme and weight, and skipped ones dimmed at the bottom.
- **Fixed rows:** the main lift (it stays first, when you're fresh), finished exercises and skipped ones have no handle. Nothing can be dropped above them.
- **Supersets move as a pair.**
- **Mid-exercise moves are fine:** the remaining sets come later at the same weight, and a pause doesn't count as dropping weight.
- **During rest** the timer keeps running and "Up next" follows the new order.
- **The order is saved** with the workout in progress. Progression doesn't look at order, so fewer reps from doing an exercise later and more tired can still hold or lower its weight.
- **No automatic rotation** of accessory order between sessions (decided 2026-11-24). Like-for-like fatigue keeps rep progress meaningful.
- **Skip stays in •••.** The full workout only shows and reorders.

## 13. Swaps and variations

- **Main lifts can't be swapped.** [u/Metallicadpa's post][post]: everything is interchangeable "except the main lifts".
- **Each accessory slot has alternatives** from [u/Metallicadpa's substitution list][post] plus a few common ones, e.g.:
  - Seated cable row → chest-supported, dumbbell or T-bar row.
  - Face pull → rear delt fly or band pull-apart. (The original post suggests doing both when replacing face pulls.)
  - Curls → incline dumbbell, EZ-bar, cable or preacher curl.
  - Leg press → front squat or hack squat.
  - Leg curl → seated leg curl, glute-ham raise or Nordic curl.
  - Calf raise → seated or dumbbell calf raise.
- **Variations:** you can add your own to any accessory slot (e.g. "Decline curl"). It's its own exercise.
- **Every option keeps its own weight, last reps and progress** (golden rule: strength differs between variations). It shares the slot's sets, reps and rest.
- **Swapping is for today only** (simplicity, decided 2026-11-11). Most swaps are about what's free at the gym, so there's no "today or default?" question.
  - **During a workout:** tap the exercise name (shown with ⌄) before its first set. A short list shows your usual first, then recently used options, each with your last weight. Tap one to use it, with **Undo** under the name afterward.
  - **On Today:** use ••• on a row, or swipe left as a shortcut, to swap for the next workout. Undo is in the same menu.
- **Making it your usual:**
  - **Suggested:** after the same swap 3 times in a row for that workout, Review says "You've done decline curls the last 3 times", with **Make it my usual** / **Not now**. Not now asks again only after 3 more.
  - **Directly:** "Make it my usual" in an option's ••• in the swap list.
- **Progression credits whichever option was logged.** Changing your usual never changes the old exercise's weight or history.
- **Exercise guides (ⓘ):**
  - Built-in muscles, cues and common mistakes, plus an editable "Your notes" box for every exercise.
  - Your own variations show only the muscles worked (from the exercise they vary) plus your notes. Borrowed cues could be wrong for a different movement.
  - Built-in alternatives include Arnold press, seated dumbbell press and dumbbell bench for the secondary presses.
  - No video links (decided 2026-11-11).

## 14. Units

- **lb or kg** in Settings, using [u/Metallicadpa's][post] numbers:
  - **Main lifts:** +5 lb / +2.5 kg per session, deadlift +10 lb / +5 kg.
  - **Accessories:** 5 lb / 2.5 kg steps.
  - **Bar and warm-ups:** bar 45 lb / 20 kg, deadlift warm-up from 135 lb / 60 kg, rounding to 5 lb / 2.5 kg.
- **Switching** (changed 2026-11-29): working weights round to the new unit's plate step, and a workout in progress converts. Saved workouts and weigh-ins are never rewritten: each records the unit it was entered in and is converted only for display, so switching back and forth can't drift them. Before this, switching rewrote history at 0.1 precision; records saved then were tagged with the unit in use at the first launch after the change, and any earlier rounding can't be undone.

## 15. Goal (decided 2026-11-14)

- **Lean bulk** (default), **Maintain** or **Cut**, in Settings and on the starting-weights screen.
- **Target pace per week, as a share of bodyweight:**
  - Lean bulk: +0.25–0.5%
  - Maintain: ±0.25%
  - Cut: −0.5–1%
- Drives the Body chart's target band and the pace text under "4-week trend". Recaps don't use it. It never changes the lifting.
- **The target band starts the day the goal is chosen,** from that day's 7-day average, so switching from bulk to cut isn't judged against months of bulking. It runs at least two weeks ahead so a new goal shows its direction right away. The legend says "Target since Nov 14" once the goal has been changed; the Settings footer explains this.

[post]: https://www.reddit.com/r/Fitness/comments/37ylk5/a_linear_progression_based_ppl_program_for/
