/// One exercise slot in a workout template. A slot has a default exercise,
/// alternatives from the post's substitution list, and any variations the
/// user has added; `exercise` is the one currently chosen (PROGRAM 13).
public struct Slot: Hashable, Sendable {
    /// Stable identity, e.g. "pull.row". Swaps and variations key off this.
    public let key: String
    /// The chosen exercise for this slot.
    public let exercise: Exercise
    /// Default first, then built-in alternatives, then the user's variations.
    public let options: [Exercise]
    public let sets: [SetPrescription]
    /// Slots sharing a group number are a superset, done back to back (PROGRAM 7).
    public let supersetGroup: Int?

    public init(
        _ exercise: Exercise, _ sets: [SetPrescription], superset: Int? = nil,
        key: String = "", options: [Exercise]? = nil
    ) {
        self.key = key
        self.exercise = exercise
        self.options = options ?? [exercise]
        self.sets = sets
        self.supersetGroup = superset
    }

    public var defaultExercise: Exercise { options.first ?? exercise }

    /// Main lifts can't be swapped (the post: everything is interchangeable
    /// except the main lifts).
    public var isSwappable: Bool { exercise.kind == .accessory }

    /// The same slot with a different exercise chosen.
    public func with(_ exercise: Exercise) -> Slot {
        Slot(exercise, sets, superset: supersetGroup, key: key, options: options)
    }

    /// Human-readable scheme, e.g. "4 × 5, 1 × 5+" or "3 × 8–12".
    public var scheme: String {
        var groups: [(count: Int, label: String)] = []
        for set in sets {
            let label: String
            switch set.reps {
            case .exactly(let n): label = set.isAMRAP ? "\(n)+" : "\(n)"
            case .range(let r): label = "\(r.lowerBound)–\(r.upperBound)"
            }
            if let last = groups.last, last.label == label {
                groups[groups.count - 1].count += 1
            } else {
                groups.append((1, label))
            }
        }
        return groups.map { "\($0.count) × \($0.label)" }.joined(separator: ", ")
    }

    /// The accessory rep range (e.g. 8...12), taken from the first set.
    public var repRange: ClosedRange<Int> {
        let target = sets.first?.reps ?? .exactly(5)
        return target.minimum...target.maximum
    }
}

public struct WorkoutTemplate: Hashable, Sendable {
    public let id: WorkoutID
    public let slots: [Slot]
}

/// Which vertical pull to use on pull days. Changed by making one your usual (PROGRAM 5, 13).
public enum VerticalPull: String, Codable, Sendable, CaseIterable {
    case latPulldown, pullUp, chinUp

    public var exercise: Exercise {
        switch self {
        case .latPulldown: Catalog.latPulldown
        case .pullUp: Catalog.pullUp
        case .chinUp: Catalog.chinUp
        }
    }
}

/// Every exercise and workout in the program (PROGRAM 2).
public enum Catalog {
    // MARK: Main lifts (PROGRAM 3)

    public static let squat = Exercise(
        id: "squat", name: "Squat", kind: .main, equipment: .barbell,
        increment: 5, restCategory: .main)
    public static let deadlift = Exercise(
        id: "deadlift", name: "Deadlift", kind: .main, equipment: .barbell,
        increment: 10, restCategory: .main)
    public static let bench = Exercise(
        id: "bench", name: "Bench press", kind: .main, equipment: .barbell,
        increment: 5, restCategory: .main)
    public static let overheadPress = Exercise(
        id: "ohp", name: "Overhead press", kind: .main, equipment: .barbell,
        increment: 5, restCategory: .main)
    public static let barbellRow = Exercise(
        id: "barbell_row", name: "Barbell row", kind: .main, equipment: .barbell,
        increment: 5, restCategory: .main)

    // MARK: Pull accessories

    public static let latPulldown = accessory("lat_pulldown", "Lat pulldown", .cable, .compound)
    public static let pullUp = accessory("pull_up", "Pull-up", .bodyweight, .compound)
    public static let chinUp = accessory("chin_up", "Chin-up", .bodyweight, .compound)
    public static let seatedCableRow = accessory("seated_cable_row", "Seated cable row", .cable, .compound)
    public static let facePull = accessory("face_pull", "Face pull", .cable, .isolation)
    public static let hammerCurl = accessory("hammer_curl", "Hammer curl", .dumbbell, .isolation)
    public static let dumbbellCurl = accessory("db_curl", "Dumbbell curl", .dumbbell, .isolation)

    // MARK: Push accessories

    /// The secondary press is tracked separately from the main lift (PROGRAM 3).
    public static let overheadPressSecondary = accessory(
        "ohp_secondary", "Overhead press", .barbell, .compound)
    public static let benchSecondary = accessory(
        "bench_secondary", "Bench press", .barbell, .compound)
    public static let inclineDumbbellPress = accessory(
        "incline_db_press", "Incline dumbbell press", .dumbbell, .compound)
    public static let tricepsPushdown = accessory(
        "triceps_pushdown", "Triceps pushdown", .cable, .isolation)
    public static let overheadTricepsExtension = accessory(
        "oh_triceps_ext", "Overhead triceps extension", .cable, .isolation)
    /// Lateral raises appear in two supersets and are tracked as two entries (PROGRAM 5).
    public static let lateralRaiseA = accessory(
        "lateral_raise_a", "Lateral raise (with pushdowns)", .dumbbell, .isolation)
    public static let lateralRaiseB = accessory(
        "lateral_raise_b", "Lateral raise (with overhead extensions)", .dumbbell, .isolation)

    // MARK: Leg accessories

    public static let romanianDeadlift = accessory("rdl", "Romanian deadlift", .barbell, .compound)
    public static let legPress = accessory("leg_press", "Leg press", .machine, .compound)
    public static let legCurl = accessory("leg_curl", "Leg curl", .machine, .isolation)
    public static let calfRaise = accessory("calf_raise", "Calf raise", .machine, .isolation)

    // MARK: Alternatives (PROGRAM 13)

    public static let chestSupportedRow = accessory("chest_supported_row", "Chest-supported row", .machine, .compound)
    public static let dumbbellRow = accessory("db_row", "Dumbbell row", .dumbbell, .compound)
    public static let tBarRow = accessory("tbar_row", "T-bar row", .barbell, .compound)
    public static let rearDeltFly = accessory("rear_delt_fly", "Rear delt fly", .dumbbell, .isolation)
    public static let bandPullApart = accessory("band_pull_apart", "Band pull-apart", .bodyweight, .isolation)
    public static let crossBodyHammerCurl = accessory("cross_body_hammer_curl", "Cross-body hammer curl", .dumbbell, .isolation)
    public static let inclineDumbbellCurl = accessory("incline_db_curl", "Incline dumbbell curl", .dumbbell, .isolation)
    public static let ezBarCurl = accessory("ez_bar_curl", "EZ-bar curl", .barbell, .isolation)
    public static let cableCurl = accessory("cable_curl", "Cable curl", .cable, .isolation)
    public static let preacherCurl = accessory("preacher_curl", "Preacher curl", .machine, .isolation)
    public static let landminePress = accessory("landmine_press", "Landmine press", .barbell, .compound)
    public static let inclineBarbellPress = accessory("incline_bb_press", "Incline barbell press", .barbell, .compound)
    public static let ropePushdown = accessory("rope_pushdown", "Rope pushdown", .cable, .isolation)
    public static let skullcrusher = accessory("skullcrusher", "Skullcrusher", .barbell, .isolation)
    public static let dumbbellOverheadExtension = accessory("db_oh_triceps_ext", "Dumbbell overhead extension", .dumbbell, .isolation)
    public static let cableLateralRaiseA = accessory("cable_lateral_raise_a", "Cable lateral raise (with pushdowns)", .cable, .isolation)
    public static let cableLateralRaiseB = accessory("cable_lateral_raise_b", "Cable lateral raise (with overhead extensions)", .cable, .isolation)
    public static let dumbbellRDL = accessory("db_rdl", "Dumbbell Romanian deadlift", .dumbbell, .compound)
    public static let frontSquat = accessory("front_squat", "Front squat", .barbell, .compound)
    public static let hackSquat = accessory("hack_squat", "Hack squat", .machine, .compound)
    public static let seatedLegCurl = accessory("seated_leg_curl", "Seated leg curl", .machine, .isolation)
    public static let gluteHamRaise = accessory("glute_ham_raise", "Glute-ham raise", .bodyweight, .isolation)
    public static let nordicCurl = accessory("nordic_curl", "Nordic curl", .bodyweight, .isolation)
    public static let seatedCalfRaise = accessory("seated_calf_raise", "Seated calf raise", .machine, .isolation)
    public static let dumbbellCalfRaise = accessory("db_calf_raise", "Dumbbell calf raise", .dumbbell, .isolation)

    public static let arnoldPress = accessory("arnold_press", "Arnold press", .dumbbell, .compound)
    public static let seatedDumbbellPress = accessory("seated_db_press", "Seated dumbbell press", .dumbbell, .compound)
    public static let dumbbellBench = accessory("db_bench", "Dumbbell bench press", .dumbbell, .compound)

    // MARK: Abs (optional, deadlift and squat days)

    /// Bodyweight plus an optional plate held on the chest.
    public static let declineCrunch = accessory("decline_crunch", "Decline crunch", .bodyweight, .isolation)
    public static let cableCrunch = accessory("cable_crunch", "Cable crunch", .cable, .isolation)
    public static let hangingLegRaise = accessory("hanging_leg_raise", "Hanging leg raise", .bodyweight, .isolation)
    public static let abWheel = accessory("ab_wheel", "Ab wheel rollout", .bodyweight, .isolation)

    // MARK: Slots

    struct SlotDefinition {
        let key: String
        let exercise: Exercise
        let alternatives: [Exercise]
        let sets: [SetPrescription]
        var superset: Int? = nil
    }

    static func definitions(_ id: WorkoutID, abWork: Bool) -> [SlotDefinition] {
        let abs = SlotDefinition(
            key: "abs", exercise: declineCrunch, alternatives: [cableCrunch, hangingLegRaise, abWheel],
            sets: ranged(3, 10...15))
        switch id {
        case .pullA, .pullB:
            let pull = [
                id == .pullA
                    ? SlotDefinition(key: "pull.mainA", exercise: deadlift, alternatives: [], sets: mainSets(straight: 0))
                    : SlotDefinition(key: "pull.mainB", exercise: barbellRow, alternatives: [], sets: mainSets(straight: 4)),
                SlotDefinition(key: "pull.vertical", exercise: latPulldown, alternatives: [pullUp, chinUp], sets: ranged(3, 8...12)),
                SlotDefinition(key: "pull.row", exercise: seatedCableRow, alternatives: [chestSupportedRow, dumbbellRow, tBarRow], sets: ranged(3, 8...12)),
                SlotDefinition(key: "pull.rear", exercise: facePull, alternatives: [rearDeltFly, bandPullApart], sets: ranged(5, 15...20)),
                SlotDefinition(key: "pull.hammer", exercise: hammerCurl, alternatives: [crossBodyHammerCurl], sets: ranged(4, 8...12)),
                SlotDefinition(key: "pull.curl", exercise: dumbbellCurl, alternatives: [inclineDumbbellCurl, ezBarCurl, cableCurl, preacherCurl], sets: ranged(4, 8...12)),
            ]
            return id == .pullA && abWork ? pull + [abs] : pull
        case .pushA, .pushB:
            return [
                id == .pushA
                    ? SlotDefinition(key: "push.mainA", exercise: bench, alternatives: [], sets: mainSets(straight: 4))
                    : SlotDefinition(key: "push.mainB", exercise: overheadPress, alternatives: [], sets: mainSets(straight: 4)),
                id == .pushA
                    ? SlotDefinition(key: "push.secondaryA", exercise: overheadPressSecondary, alternatives: [seatedDumbbellPress, arnoldPress], sets: ranged(3, 8...12))
                    : SlotDefinition(key: "push.secondaryB", exercise: benchSecondary, alternatives: [dumbbellBench], sets: ranged(3, 8...12)),
                SlotDefinition(key: "push.incline", exercise: inclineDumbbellPress, alternatives: [landminePress, inclineBarbellPress], sets: ranged(3, 8...12)),
                SlotDefinition(key: "push.triceps1", exercise: tricepsPushdown, alternatives: [ropePushdown, skullcrusher], sets: ranged(3, 8...12), superset: 1),
                SlotDefinition(key: "push.lateral1", exercise: lateralRaiseA, alternatives: [cableLateralRaiseA], sets: ranged(3, 15...20), superset: 1),
                SlotDefinition(key: "push.triceps2", exercise: overheadTricepsExtension, alternatives: [dumbbellOverheadExtension], sets: ranged(3, 8...12), superset: 2),
                SlotDefinition(key: "push.lateral2", exercise: lateralRaiseB, alternatives: [cableLateralRaiseB], sets: ranged(3, 15...20), superset: 2),
            ]
        case .legsA, .legsB:
            let legs = [
                SlotDefinition(key: "legs.main", exercise: squat, alternatives: [], sets: mainSets(straight: 2)),
                SlotDefinition(key: "legs.hinge", exercise: romanianDeadlift, alternatives: [dumbbellRDL], sets: ranged(3, 8...12)),
                SlotDefinition(key: "legs.press", exercise: legPress, alternatives: [frontSquat, hackSquat], sets: ranged(3, 8...12)),
                SlotDefinition(key: "legs.curl", exercise: legCurl, alternatives: [seatedLegCurl, gluteHamRaise, nordicCurl], sets: ranged(3, 8...12)),
                SlotDefinition(key: "legs.calf", exercise: calfRaise, alternatives: [seatedCalfRaise, dumbbellCalfRaise], sets: ranged(5, 8...12)),
            ]
            return abWork ? legs + [abs] : legs
        }
    }

    /// Every slot definition across all workouts, abs included.
    static var allDefinitions: [SlotDefinition] {
        WorkoutID.allCases.flatMap { definitions($0, abWork: true) }
    }

    /// The default exercise for a slot key, e.g. to base a variation on.
    public static func defaultExercise(forSlot key: String) -> Exercise? {
        allDefinitions.first { $0.key == key }?.exercise
    }

    public static let allExercises: [Exercise] = {
        var seen = Set<ExerciseID>()
        return allDefinitions.flatMap { [$0.exercise] + $0.alternatives }.filter { seen.insert($0.id).inserted }
    }()

    public static func exercise(_ id: ExerciseID) -> Exercise? {
        allExercises.first { $0.id == id }
    }

    // MARK: Workouts

    public static func template(_ id: WorkoutID, settings: ProgramSettings = ProgramSettings()) -> WorkoutTemplate {
        let slots = definitions(id, abWork: settings.abWork).map { def -> Slot in
            let options = [def.exercise] + def.alternatives + settings.variations(forSlot: def.key)
            let chosen = settings.choice(forSlot: def.key).flatMap { id in options.first { $0.id == id } }
            return Slot(chosen ?? def.exercise, def.sets, superset: def.superset, key: def.key, options: options)
        }
        return WorkoutTemplate(id: id, slots: slots)
    }

    // MARK: Helpers

    private static func accessory(
        _ id: ExerciseID, _ name: String, _ equipment: Equipment, _ rest: RestCategory
    ) -> Exercise {
        Exercise(
            id: id, name: name, kind: .accessory, equipment: equipment,
            increment: 5, restCategory: rest)
    }

    /// `straight` sets of 5, then one AMRAP set of 5+.
    private static func mainSets(straight: Int) -> [SetPrescription] {
        Array(repeating: SetPrescription(reps: .exactly(5)), count: straight)
            + [SetPrescription(reps: .exactly(5), isAMRAP: true)]
    }

    private static func ranged(_ count: Int, _ range: ClosedRange<Int>) -> [SetPrescription] {
        Array(repeating: SetPrescription(reps: .range(range)), count: count)
    }
}
