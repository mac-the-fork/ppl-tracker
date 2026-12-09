import SwiftUI
import PPLCore

/// In-app form guides: muscles worked, cues and common mistakes for every
/// built-in exercise, plus the user's own notes. No video links (decided 2026-11-11).
struct ExerciseGuide {
    let muscles: String
    let cues: [String]
    let mistakes: [String]

    static func `for`(_ id: ExerciseID) -> ExerciseGuide? { all[id.rawValue] }

    private static let all: [String: ExerciseGuide] = {
        let g: [String: ExerciseGuide] = [
            // Main lifts
            "squat": .init(muscles: "Quads, glutes, adductors, lower back",
                cues: ["Bar on your upper back, grip just outside shoulders", "Big breath and brace before each rep",
                       "Sit down between your heels, knees tracking over toes", "Hit at least parallel, then drive up with chest and hips together"],
                mistakes: ["Knees caving in on the way up", "Hips shooting up first so it turns into a good morning"]),
            "deadlift": .init(muscles: "Glutes, hamstrings, back, grip",
                cues: ["Bar over mid-foot, shins close", "Grip just outside your legs, pull the slack out of the bar",
                       "Brace, then push the floor away", "Keep the bar dragging up your legs, lock out by standing tall"],
                mistakes: ["Rounding your lower back off the floor", "Leaning back or shrugging at the top"]),
            "bench": .init(muscles: "Chest, front delts, triceps",
                cues: ["Eyes under the bar, shoulder blades pinched and down", "Feet planted, slight arch",
                       "Lower to mid-chest with elbows about 45° from your body", "Press up and slightly back over your shoulders"],
                mistakes: ["Flaring elbows to 90°", "Bouncing the bar off your chest"]),
            "ohp": .init(muscles: "Shoulders, triceps, upper chest",
                cues: ["Bar on your front delts, grip just outside shoulders", "Squeeze glutes and brace so you don't lean back",
                       "Move your head back, press straight up, then head through", "Lock out with the bar over mid-foot"],
                mistakes: ["Leaning back into a standing incline press", "Pressing the bar forward around your face"]),
            "barbell_row": .init(muscles: "Upper back, lats, rear delts, biceps",
                cues: ["Hinge to about 45° with a flat back", "Pull the bar to your lower ribs",
                       "Drive elbows back, squeeze shoulder blades", "Lower under control without standing up"],
                mistakes: ["Torso rising with every rep", "Yanking with momentum"]),
            // Pull accessories
            "lat_pulldown": .init(muscles: "Lats, upper back, biceps",
                cues: ["Thighs locked under the pad", "Chest up, slight lean back", "Drive elbows down toward your hips", "Control the bar on the way up to a full stretch"],
                mistakes: ["Pulling behind your neck", "Leaning way back and rowing it"]),
            "pull_up": .init(muscles: "Lats, upper back, biceps",
                cues: ["Overhand grip just wider than shoulders", "Start from a dead hang", "Lead with your chest, elbows to your sides", "Chin over the bar, lower all the way"],
                mistakes: ["Half reps", "Kipping or swinging"]),
            "chin_up": .init(muscles: "Lats, biceps, upper back",
                cues: ["Underhand grip about shoulder width", "Start from a dead hang", "Pull your chest toward the bar", "Lower slowly to full extension"],
                mistakes: ["Stopping short at the bottom", "Craning your neck to reach the bar"]),
            "seated_cable_row": .init(muscles: "Mid back, lats, rear delts",
                cues: ["Sit tall with a slight knee bend", "Pull the handle to your belly button", "Squeeze shoulder blades together", "Let your shoulders stretch forward on the return"],
                mistakes: ["Rocking your torso", "Shrugging toward your ears"]),
            "chest_supported_row": .init(muscles: "Mid back, lats, rear delts",
                cues: ["Chest stays on the pad", "Pull elbows back past your torso", "Pause and squeeze at the top", "Full stretch at the bottom"],
                mistakes: ["Lifting your chest off the pad", "Cutting the range short"]),
            "db_row": .init(muscles: "Lats, mid back, rear delts",
                cues: ["Hand and knee on the bench, back flat", "Pull the dumbbell toward your hip", "Keep your elbow close", "Lower to a full stretch"],
                mistakes: ["Twisting your torso to lift it", "Pulling to your chest instead of your hip"]),
            "tbar_row": .init(muscles: "Mid back, lats, rear delts",
                cues: ["Hinge with a flat back", "Pull the handles to your lower chest", "Squeeze shoulder blades", "Control the way down"],
                mistakes: ["Standing more upright each rep", "Rounding your back"]),
            "face_pull": .init(muscles: "Rear delts, upper back, rotator cuff",
                cues: ["Rope at forehead height", "Pull toward your eyes, elbows high", "Rotate so hands finish beside your ears", "Slow on the return"],
                mistakes: ["Going too heavy and leaning back", "Pulling to your chest like a row"]),
            "rear_delt_fly": .init(muscles: "Rear delts, upper back",
                cues: ["Hinge forward or lie chest-down on an incline", "Slight bend in your elbows", "Sweep arms out wide, thumbs slightly down", "Light weight, slow negatives"],
                mistakes: ["Turning it into a row", "Swinging the weights up"]),
            "band_pull_apart": .init(muscles: "Rear delts, upper back",
                cues: ["Arms straight out at shoulder height", "Pull the band apart to your chest", "Squeeze shoulder blades at the end", "Control the return"],
                mistakes: ["Bending your elbows", "Shrugging"]),
            "hammer_curl": .init(muscles: "Brachialis, brachioradialis, biceps",
                cues: ["Palms face each other", "Elbows pinned at your sides", "Curl without moving your upper arm", "Lower slowly"],
                mistakes: ["Swinging your body", "Elbows drifting forward"]),
            "cross_body_hammer_curl": .init(muscles: "Brachialis, brachioradialis",
                cues: ["Neutral grip", "Curl across your body toward the opposite shoulder", "Elbow stays at your side", "Lower under control"],
                mistakes: ["Rotating your torso to help", "Rushing the negative"]),
            "db_curl": .init(muscles: "Biceps",
                cues: ["Palms forward, or turn them up as you curl", "Elbows still at your sides", "Squeeze at the top", "Full stretch at the bottom"],
                mistakes: ["Swinging", "Half reps at the bottom"]),
            "incline_db_curl": .init(muscles: "Biceps (long head, stretched)",
                cues: ["Bench at 45–60°, arms hanging straight down", "Keep your upper arm still behind your body", "Curl without letting elbows drift forward", "Lower to a full stretch"],
                mistakes: ["Shoulders rolling forward", "Going too heavy and cutting the stretch"]),
            "ez_bar_curl": .init(muscles: "Biceps, brachialis",
                cues: ["Grip the angled part of the bar", "Elbows at your sides", "Curl up, squeeze", "Lower fully"],
                mistakes: ["Leaning back to start the rep", "Elbows flaring"]),
            "cable_curl": .init(muscles: "Biceps",
                cues: ["Stand close to the pulley", "Elbows fixed", "Curl and squeeze", "Resist on the way down"],
                mistakes: ["Stepping back so the cable pulls you", "Rocking"]),
            "preacher_curl": .init(muscles: "Biceps (short head)",
                cues: ["Armpits snug on top of the pad", "Curl to just short of vertical", "Lower slowly to nearly straight", "Don't fully relax at the bottom"],
                mistakes: ["Dropping fast into the bottom", "Lifting your elbows off the pad"]),
            // Push accessories
            "ohp_secondary": .init(muscles: "Shoulders, triceps, upper chest",
                cues: ["Same form as your main overhead press", "Lighter, for 8–12 smooth reps", "Brace and squeeze glutes", "Head through at the top"],
                mistakes: ["Leaning back as reps get hard"]),
            "bench_secondary": .init(muscles: "Chest, front delts, triceps",
                cues: ["Same form as your main bench", "Lighter, for 8–12 controlled reps", "Shoulder blades pinched", "Touch, don't bounce"],
                mistakes: ["Losing your setup as you tire"]),
            "arnold_press": .init(muscles: "Shoulders (front and side), triceps",
                cues: ["Seated, back supported, dumbbells at shoulder height with palms facing you", "Press up while rotating so palms face forward at the top",
                       "Reverse the rotation on the way down", "Smooth and controlled, no bouncing out of the bottom"],
                mistakes: ["Arching your lower back off the pad", "Rushing the rotation so it turns into a jerk"]),
            "seated_db_press": .init(muscles: "Shoulders, triceps",
                cues: ["Seated, back supported, dumbbells at shoulder height", "Palms forward or slightly turned in", "Press up and slightly in, without clanking", "Lower to about ear level"],
                mistakes: ["Arching off the pad", "Cutting the range short at the bottom"]),
            "db_bench": .init(muscles: "Chest, front delts, triceps",
                cues: ["Shoulder blades pinched, feet planted", "Lower to the sides of your chest, elbows about 45°", "Press up and slightly in", "Get a full stretch at the bottom"],
                mistakes: ["Elbows flaring to 90°", "Dropping the dumbbells too fast at the bottom"]),
            "incline_db_press": .init(muscles: "Upper chest, front delts, triceps",
                cues: ["Bench at about 30°", "Shoulder blades back and down", "Lower to the sides of your upper chest", "Press up and slightly in"],
                mistakes: ["Bench too steep, turning it into a shoulder press", "Clanking the dumbbells at the top"]),
            "landmine_press": .init(muscles: "Upper chest, front delts, triceps",
                cues: ["Hold the bar end at shoulder height", "Brace and stay tall", "Press up and forward along the arc", "Control the way down"],
                mistakes: ["Arching your back", "Pressing straight up against the arc"]),
            "incline_bb_press": .init(muscles: "Upper chest, front delts, triceps",
                cues: ["Bench at about 30°", "Lower to your upper chest", "Elbows about 45°", "Press back over your shoulders"],
                mistakes: ["Lowering too low on the chest", "Bench too steep"]),
            "triceps_pushdown": .init(muscles: "Triceps",
                cues: ["Elbows pinned at your sides", "Push down until your arms are straight", "Squeeze at the bottom", "Control back up to about 90°"],
                mistakes: ["Elbows drifting forward", "Leaning over and using bodyweight"]),
            "rope_pushdown": .init(muscles: "Triceps",
                cues: ["Elbows at your sides", "Push down and split the rope at the bottom", "Squeeze", "Slow return"],
                mistakes: ["Letting elbows flare", "Short range"]),
            "skullcrusher": .init(muscles: "Triceps (long head)",
                cues: ["Lying on a bench, arms angled slightly back", "Lower the bar toward your forehead or behind your head", "Elbows point up, not out", "Extend without moving your upper arm"],
                mistakes: ["Elbows flaring", "Turning it into a press"]),
            "oh_triceps_ext": .init(muscles: "Triceps (long head, stretched)",
                cues: ["Face away from the cable, rope behind your head", "Elbows pointing forward, close to your head", "Extend fully overhead", "Get a deep stretch on the way back"],
                mistakes: ["Elbows flaring wide", "Arching your lower back"]),
            "db_oh_triceps_ext": .init(muscles: "Triceps (long head, stretched)",
                cues: ["Hold one dumbbell overhead with both hands", "Lower behind your head with elbows forward", "Deep stretch at the bottom", "Extend to lockout"],
                mistakes: ["Elbows flaring", "Short range"]),
            "lateral_raise_a": lateral, "lateral_raise_b": lateral,
            "cable_lateral_raise_a": cableLateral, "cable_lateral_raise_b": cableLateral,
            // Legs
            "rdl": .init(muscles: "Hamstrings, glutes, lower back",
                cues: ["Soft knees, push your hips back", "Bar slides down your thighs", "Go until you feel a strong hamstring stretch", "Squeeze glutes to stand up"],
                mistakes: ["Rounding your back to go lower", "Squatting it down"]),
            "db_rdl": .init(muscles: "Hamstrings, glutes",
                cues: ["Dumbbells close to your legs", "Hips back, flat back", "Deep hamstring stretch", "Drive hips forward to stand"],
                mistakes: ["Dumbbells drifting forward", "Rounding"]),
            "leg_press": .init(muscles: "Quads, glutes",
                cues: ["Feet shoulder width, mid-platform", "Lower until knees are near your chest", "Keep your lower back on the pad", "Press through your whole foot"],
                mistakes: ["Lower back peeling off at the bottom", "Locking knees hard at the top"]),
            "front_squat": .init(muscles: "Quads, upper back, core",
                cues: ["Bar on front delts, elbows high", "Stay upright", "Sit straight down", "Drive up, leading with elbows"],
                mistakes: ["Elbows dropping so the bar rolls forward", "Leaning forward"]),
            "hack_squat": .init(muscles: "Quads, glutes",
                cues: ["Shoulders under the pads, back flat", "Feet mid-platform", "Lower deep", "Drive up through your mid-foot"],
                mistakes: ["Half reps", "Heels lifting"]),
            "leg_curl": .init(muscles: "Hamstrings",
                cues: ["Pad just above your heels", "Hips down on the bench", "Curl fully, squeeze", "Lower slowly"],
                mistakes: ["Hips lifting to help", "Dropping the weight"]),
            "seated_leg_curl": .init(muscles: "Hamstrings (stretched)",
                cues: ["Thigh pad snug", "Lean slightly forward for more stretch", "Curl fully", "Control the return"],
                mistakes: ["Short range at the top", "Rushing"]),
            "glute_ham_raise": .init(muscles: "Hamstrings, glutes",
                cues: ["Feet locked, knees just behind the pad", "Lower with a straight line from knees to head", "Pull yourself up with your hamstrings", "Use your hands to assist if needed"],
                mistakes: ["Bending at the hips", "Dropping uncontrolled"]),
            "nordic_curl": .init(muscles: "Hamstrings (eccentric)",
                cues: ["Ankles anchored, kneel upright", "Lower slowly, body straight", "Catch yourself with your hands", "Push back up and repeat"],
                mistakes: ["Breaking at the hips", "Falling fast"]),
            "calf_raise": .init(muscles: "Calves (gastrocnemius)",
                cues: ["Balls of your feet on the edge, knees straight", "Lower to a deep stretch and pause", "Rise as high as you can", "Squeeze at the top"],
                mistakes: ["Bouncing", "Bending knees to help"]),
            "db_calf_raise": .init(muscles: "Calves (gastrocnemius)",
                cues: ["A dumbbell in each hand at your sides", "Balls of your feet on a step if you have one, knees straight", "Lower to a deep stretch and pause", "Rise as high as you can and squeeze"],
                mistakes: ["Bouncing", "Swinging the dumbbells"]),
            "seated_calf_raise": .init(muscles: "Calves (soleus)",
                cues: ["Pad on your lower thighs", "Deep stretch at the bottom with a pause", "Rise fully", "Slow and controlled"],
                mistakes: ["Bouncing out of the bottom", "Short range"]),
            // Abs
            "decline_crunch": .init(muscles: "Abs",
                cues: ["Feet hooked, hold a plate on your chest for weight", "Curl your ribs toward your hips", "Go to just past vertical, not all the way up", "Lower slowly"],
                mistakes: ["Yanking with your neck", "Sitting all the way up so hip flexors take over"]),
            "cable_crunch": .init(muscles: "Abs",
                cues: ["Kneel, rope beside your head", "Hips stay still", "Crunch your ribs down toward your hips", "Control back up"],
                mistakes: ["Sitting back on your heels to pull the weight", "Pulling with your arms"]),
            "hanging_leg_raise": .init(muscles: "Abs, hip flexors",
                cues: ["Dead hang, shoulders active", "Tilt your pelvis and raise your legs", "Curl hips up toward your chest", "Lower without swinging"],
                mistakes: ["Swinging", "Lifting legs without tilting your pelvis"]),
            "ab_wheel": .init(muscles: "Abs, lats, core",
                cues: ["Start on your knees", "Brace with ribs down", "Roll out as far as you can with a flat back", "Pull back with your abs"],
                mistakes: ["Lower back sagging", "Rolling past where you can hold position"]),
        ]
        return g
    }()

    private static let lateral = ExerciseGuide(muscles: "Side delts",
        cues: ["Slight lean forward, soft elbows", "Raise out to the sides to shoulder height", "Lead with your elbows, pinkies slightly up", "Lower slowly"],
        mistakes: ["Swinging the weights up", "Shrugging"])
    private static let cableLateral = ExerciseGuide(muscles: "Side delts",
        cues: ["Cable at hand height, handle crossing in front of you", "Raise out to the side to shoulder height", "Constant tension, slow negative", "Stay still through your torso"],
        mistakes: ["Leaning away to cheat it up", "Shrugging"])
}

/// The ⓘ sheet: built-in guide plus the user's editable notes. The user's variations
/// only borrow the muscles worked from the exercise they vary: cues for a
/// different movement could be wrong (decided 2026-11-11).
struct GuideSheet: View {
    let exercise: Exercise
    /// The slot's default exercise, used when `exercise` has no guide of its own.
    let basedOn: Exercise?
    /// Shown inside another navigation stack (e.g. the swap sheet).
    var embedded = false

    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var notes = ""

    var body: some View {
        if embedded {
            content
        } else {
            NavigationStack {
                content.toolbar {
                    ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
                }
            }
        }
    }

    private var content: some View {
        let own = ExerciseGuide.for(exercise.id)
        let borrowed = own == nil ? basedOn.flatMap { base in ExerciseGuide.for(base.id).map { (base, $0) } } : nil
        return PaperForm {
            if let guide = own {
                Section("Works") { Text(guide.muscles) }
                Section("Cues") { ForEach(guide.cues, id: \.self) { Text($0) } }
                Section("Common mistakes") { ForEach(guide.mistakes, id: \.self) { Text($0) } }
            } else if let (base, guide) = borrowed {
                Section {
                    Text(guide.muscles)
                } header: {
                    Text("Works")
                } footer: {
                    Text("Same muscles as \(base.name.lowercased()). Cues aren't shown for your own variations, so add your own below.")
                }
            }
            if exercise.kind == .main {
                Section("Last set (5+)") {
                    Text("As many reps as you can with good form. Stop when the next rep would break form, not at failure.")
                }
            }
            Section {
                TextField("Seat height, grip, setup, cues that work for you…", text: $notes, axis: .vertical)
                    .lineLimit(3...8)
            } header: {
                Text("Your notes")
            }
        }
        .navigationTitle(exercise.name)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { notes = store.settings.exerciseNotes[exercise.id] ?? "" }
        .onDisappear { store.setNotes(notes, for: exercise.id) }
    }
}
