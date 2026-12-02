import Foundation
import Combine

/// One stage in a recipe's timer plan: preheat, a cook stage, a flip, a rest, and so on.
struct PlannedStage: Codable, Hashable, Identifiable {
    var id: Int
    var title: String
    var seconds: Int
    var kind: String
    var note: String
    /// What to do before starting this stage, such as "Put the food in the oven".
    var prompt: String

    var isPreheat: Bool { kind == "preheat" }

    /// "Bake, 25 minutes".
    var spokenTitle: String { "\(title), \(StepTimerParser.spokenRemaining(seconds))" }
}

enum TimerPlan {
    /// Builds the stages a recipe's Start timers button loads, in order.
    static func stages(for entry: Entry) -> [PlannedStage] {
        guard let timing = entry.timing else { return [] }
        return stages(for: timing)
    }

    static func stages(for timing: RecipeTiming) -> [PlannedStage] {
        var result: [PlannedStage] = []
        if let preheat = timing.preheat {
            let place = preheat.appliance.lowercased()
            result.append(PlannedStage(
                id: result.count,
                title: "Preheat the \(place) to \(preheat.temperatureF) degrees F",
                seconds: max(60, preheat.seconds),
                kind: "preheat",
                note: "Turn on the \(place) and set it to \(preheat.temperatureF) degrees F. Many \(place)s also beep or click when they reach the temperature.",
                prompt: "Turn on the \(place) to \(preheat.temperatureF) degrees F."))
        }
        for stage in timing.stages where stage.seconds > 0 {
            let previous = result.last
            result.append(PlannedStage(
                id: result.count,
                title: stage.label,
                seconds: stage.seconds,
                kind: stage.kind,
                note: stage.note,
                prompt: prompt(for: stage, after: previous, preheat: timing.preheat)))
        }
        if timing.restSeconds > 0 {
            result.append(PlannedStage(
                id: result.count,
                title: "Rest",
                seconds: timing.restSeconds,
                kind: "rest",
                note: "Let the food rest or cool before you cut or serve it.",
                prompt: "Take the food off the heat and set it on a heat-safe landing space."))
        }
        return result
    }

    private static func prompt(for stage: TimingStage, after previous: PlannedStage?, preheat: PreheatInfo?) -> String {
        switch stage.kind {
        case "flip": return "Flip or turn the food, then start this timer."
        case "stir": return "Stir, then start this timer."
        case "rest": return "Take the food off the heat, then start this timer."
        case "chill": return "Put the food in the refrigerator, then start this timer."
        case "rise": return "Cover the dough, then start this timer."
        case "soak": return "Start this timer once everything is soaking."
        default:
            if previous?.isPreheat == true, let preheat {
                return "Put the food in the \(preheat.appliance.lowercased()), then start this timer."
            }
            return "Start this timer when the food is cooking."
        }
    }
}

/// A recipe's timers, or one custom timer, running through its stages.
struct KitchenTimerRun: Codable, Identifiable, Hashable {
    enum Phase: String, Codable {
        /// The current stage is counting down.
        case running
        /// The current stage is paused.
        case paused
        /// The previous stage finished. The current stage waits until the cook starts it.
        case waiting
        /// Every stage is done.
        case finished
    }

    var id: UUID
    var title: String
    var entryID: String?
    var stages: [PlannedStage]
    var index: Int
    var phase: Phase
    /// When the running stage ends.
    var endDate: Date?
    /// Seconds left while paused.
    var pausedRemaining: Int?
    /// When the last stage finished, for "finished 2 minutes ago".
    var finishedAt: Date?
    var createdAt: Date

    var current: PlannedStage? { stages.indices.contains(index) ? stages[index] : nil }
    var next: PlannedStage? { stages.indices.contains(index + 1) ? stages[index + 1] : nil }
    var position: String { "Stage \(min(index + 1, stages.count)) of \(stages.count)" }

    func remaining(at now: Date) -> Int {
        switch phase {
        case .running:
            guard let endDate else { return 0 }
            return max(0, Int(ceil(endDate.timeIntervalSince(now))))
        case .paused:
            return pausedRemaining ?? current?.seconds ?? 0
        case .waiting:
            return current?.seconds ?? 0
        case .finished:
            return 0
        }
    }

    /// One line for a list row or an announcement.
    func status(at now: Date) -> String {
        guard let current else { return "\(title). All timers finished." }
        switch phase {
        case .running:
            return "\(title). \(position), \(current.title). \(StepTimerParser.spokenRemaining(remaining(at: now))) left."
        case .paused:
            return "\(title). \(position), \(current.title). Paused with \(StepTimerParser.spokenRemaining(remaining(at: now))) left."
        case .waiting:
            return "\(title). Ready to start \(position.lowercased()), \(current.spokenTitle)."
        case .finished:
            return "\(title). All timers finished."
        }
    }
}

/// Delivers alerts outside the app. The app uses local notifications; tests use a recorder.
protocol TimerAlerting: AnyObject {
    func prepare()
    func schedule(for run: KitchenTimerRun)
    func cancel(runID: UUID)
}

/// Every kitchen timer on this device. Several recipes can run at once.
/// Times are kept as end dates, so the countdown stays right while the iPhone is locked
/// or the app is closed. Runs are saved, so they come back after the app restarts.
final class KitchenTimerCenter: ObservableObject {
    static let storageKey = "accessicook.kitchenTimers"

    /// The app's timers. Created once at launch with the app's settings store.
    static var shared = KitchenTimerCenter(defaults: .standard, armTicker: false)

    @Published private(set) var runs: [KitchenTimerRun] = []
    /// The last time the timers were checked. Views use TimelineView for the live clock,
    /// so this is not published and the app does not redraw every tick.
    private(set) var now = Date()

    var alerting: TimerAlerting?
    /// Spoken through VoiceOver. Tests replace it to record messages.
    var announce: (String) -> Void = { _ in }
    /// Called when a stage ends while the app is open, for a haptic.
    var onStageFinished: () -> Void = {}

    private let defaults: UserDefaults
    private var ticker: Timer?

    init(defaults: UserDefaults = .standard, alerting: TimerAlerting? = nil, armTicker: Bool = true) {
        self.defaults = defaults
        self.alerting = alerting
        if let data = defaults.data(forKey: KitchenTimerCenter.storageKey),
           let saved = try? JSONDecoder().decode([KitchenTimerRun].self, from: data) {
            runs = saved
        }
        if armTicker { startTicker() }
    }

    deinit { ticker?.invalidate() }

    var activeCount: Int { runs.filter { $0.phase != .finished }.count }

    func run(_ id: UUID) -> KitchenTimerRun? { runs.first { $0.id == id } }

    // MARK: Starting

    /// Loads a recipe's stages and starts the first one. Returns nil when the recipe has no timers.
    @discardableResult
    func start(entry: Entry, now: Date = Date()) -> UUID? {
        let stages = TimerPlan.stages(for: entry)
        guard !stages.isEmpty else { return nil }
        return start(title: entry.title, entryID: entry.id, stages: stages, now: now)
    }

    /// A custom timer with one stage, or a preheat stage and then a cook stage.
    @discardableResult
    func startCustom(title: String, seconds: Int, preheatSeconds: Int = 0, now: Date = Date()) -> UUID {
        let name = title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Timer" : title
        var stages: [PlannedStage] = []
        if preheatSeconds > 0 {
            stages.append(PlannedStage(id: 0, title: "Preheat", seconds: preheatSeconds, kind: "preheat",
                                       note: "", prompt: "Turn on the oven or appliance."))
        }
        stages.append(PlannedStage(id: stages.count, title: preheatSeconds > 0 ? "Cook" : name,
                                   seconds: max(1, seconds), kind: "cook", note: "",
                                   prompt: preheatSeconds > 0 ? "Put the food in, then start this timer." : ""))
        return start(title: name, entryID: nil, stages: stages, now: now)
    }

    private func start(title: String, entryID: String?, stages: [PlannedStage], now: Date) -> UUID {
        alerting?.prepare()
        let first = stages[0]
        let run = KitchenTimerRun(id: UUID(), title: title, entryID: entryID, stages: stages, index: 0,
                                  phase: .running, endDate: now.addingTimeInterval(TimeInterval(first.seconds)),
                                  pausedRemaining: nil, finishedAt: nil, createdAt: now)
        runs.append(run)
        self.now = now
        changed(run.id)
        var message = "Timers started for \(title). \(stages.count == 1 ? "1 stage" : "\(stages.count) stages"). "
        message += "Stage 1, \(first.spokenTitle)."
        if let next = run.next {
            message += " Next, \(next.spokenTitle)."
        }
        announce(message)
        return run.id
    }

    // MARK: Controls

    /// Starts the stage that is waiting.
    func startNext(_ id: UUID, now: Date = Date()) {
        update(id) { run in
            guard run.phase == .waiting, let stage = run.current else { return nil }
            run.phase = .running
            run.endDate = now.addingTimeInterval(TimeInterval(stage.seconds))
            run.pausedRemaining = nil
            return "\(run.title). Started \(run.position.lowercased()), \(stage.spokenTitle)."
        }
    }

    func pause(_ id: UUID, now: Date = Date()) {
        update(id) { run in
            guard run.phase == .running else { return nil }
            let left = run.remaining(at: now)
            run.phase = .paused
            run.pausedRemaining = left
            run.endDate = nil
            return "Paused. \(StepTimerParser.spokenRemaining(left)) left."
        }
    }

    func resume(_ id: UUID, now: Date = Date()) {
        update(id) { run in
            guard run.phase == .paused else { return nil }
            let left = run.pausedRemaining ?? run.current?.seconds ?? 0
            run.phase = .running
            run.endDate = now.addingTimeInterval(TimeInterval(left))
            run.pausedRemaining = nil
            return "Resumed. \(StepTimerParser.spokenRemaining(left)) left."
        }
    }

    /// Adds a minute to the running or paused stage. When a stage just finished, it runs one more minute.
    func addMinute(_ id: UUID, now: Date = Date()) {
        update(id) { run in
            switch run.phase {
            case .running:
                run.endDate = (run.endDate ?? now).addingTimeInterval(60)
            case .paused:
                run.pausedRemaining = (run.pausedRemaining ?? 0) + 60
            case .waiting, .finished:
                // Go back to the stage that just ended and give it one more minute.
                if run.phase == .waiting, run.index > 0 { run.index -= 1 }
                if run.phase == .finished { run.index = max(0, run.stages.count - 1) }
                run.phase = .running
                run.finishedAt = nil
                run.endDate = now.addingTimeInterval(60)
                return "Added one minute to \(run.current?.title ?? "the timer")."
            }
            return "Added one minute. \(StepTimerParser.spokenRemaining(run.remaining(at: now))) left."
        }
    }

    /// Ends the current stage now and moves on, as if its time had run out.
    func skip(_ id: UUID, now: Date = Date()) {
        update(id) { run in
            guard run.phase != .finished else { return nil }
            return KitchenTimerCenter.advance(&run, now: now, early: true)
        }
    }

    func cancel(_ id: UUID) {
        guard let run = run(id) else { return }
        runs.removeAll { $0.id == id }
        alerting?.cancel(runID: id)
        save()
        announce("Canceled timers for \(run.title).")
    }

    func removeFinished() {
        for run in runs where run.phase == .finished { alerting?.cancel(runID: run.id) }
        runs.removeAll { $0.phase == .finished }
        save()
    }

    // MARK: Time passing

    /// Moves any stage whose time is up to the next stage. Called every half second and when the app returns.
    func tick(now: Date = Date()) {
        self.now = now
        var messages: [String] = []
        var touched: [UUID] = []
        for index in runs.indices where runs[index].phase == .running {
            guard let end = runs[index].endDate, end <= now else { continue }
            var run = runs[index]
            if let message = KitchenTimerCenter.advance(&run, now: now, early: false) {
                messages.append(message)
            }
            runs[index] = run
            touched.append(run.id)
        }
        guard !touched.isEmpty else { return }
        touched.forEach { changed($0) }
        onStageFinished()
        messages.forEach(announce)
    }

    /// Finishes the current stage. Returns what to announce.
    private static func advance(_ run: inout KitchenTimerRun, now: Date, early: Bool) -> String? {
        guard let finished = run.current else { return nil }
        let lateBy = run.endDate.map { Int(now.timeIntervalSince($0)) } ?? 0
        var message = "\(run.title). \(finished.title) \(early ? "skipped" : "finished")"
        if !early && lateBy >= 60 {
            message += " \(StepTimerParser.spokenRemaining(lateBy)) ago"
        }
        message += "."
        if finished.isPreheat && !early {
            message += " It should be up to temperature now."
        }
        run.endDate = nil
        run.pausedRemaining = nil
        if run.index + 1 < run.stages.count {
            run.index += 1
            run.phase = .waiting
            let next = run.stages[run.index]
            message += " Next, \(run.position.lowercased()), \(next.spokenTitle)."
            if !next.prompt.isEmpty { message += " \(next.prompt)" }
            message += " Use Start \(next.title) when you are ready."
        } else {
            run.phase = .finished
            run.finishedAt = now
            message += " All timers for \(run.title) are done."
        }
        return message
    }

    // MARK: Plumbing

    private func update(_ id: UUID, now: Date = Date(), _ change: (inout KitchenTimerRun) -> String?) {
        guard let index = runs.firstIndex(where: { $0.id == id }) else { return }
        var run = runs[index]
        let message = change(&run)
        runs[index] = run
        self.now = Date()
        changed(id)
        if let message { announce(message) }
    }

    private func changed(_ id: UUID) {
        save()
        guard let run = run(id) else { return }
        if run.phase == .running || run.phase == .waiting {
            alerting?.schedule(for: run)
        } else {
            alerting?.cancel(runID: id)
        }
    }

    private func save() {
        if let data = try? JSONEncoder().encode(runs) {
            defaults.set(data, forKey: KitchenTimerCenter.storageKey)
        }
    }

    func startTicker() {
        guard ticker == nil else { return }
        let timer = Timer(timeInterval: 0.5, repeats: true) { [weak self] _ in
            guard let self, !self.runs.isEmpty else { return }
            self.tick()
        }
        RunLoop.main.add(timer, forMode: .common)
        ticker = timer
    }
}
