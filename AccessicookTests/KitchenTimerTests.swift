import XCTest
#if os(macOS)
@testable import AccessicookMac
#else
@testable import Accessicook
#endif

private final class RecordingAlerts: TimerAlerting {
    var prepared = 0
    var scheduled: [UUID: Date?] = [:]
    var canceled: [UUID] = []
    func prepare() { prepared += 1 }
    func schedule(for run: KitchenTimerRun) { scheduled[run.id] = run.endDate }
    func cancel(runID: UUID) { canceled.append(runID); scheduled[runID] = nil }
}

final class KitchenTimerTests: XCTestCase {
    private var defaults: UserDefaults!
    private var alerts: RecordingAlerts!
    private var spoken: [String] = []
    private let start = Date(timeIntervalSinceReferenceDate: 800_000_000)

    override func setUp() {
        super.setUp()
        defaults = UserDefaults(suiteName: "KitchenTimerTests")
        defaults.removePersistentDomain(forName: "KitchenTimerTests")
        alerts = RecordingAlerts()
        spoken = []
    }

    private func makeCenter() -> KitchenTimerCenter {
        let center = KitchenTimerCenter(defaults: defaults, alerting: alerts, armTicker: false)
        center.announce = { [weak self] in self?.spoken.append($0) }
        return center
    }

    private func entry(timing: RecipeTiming) -> Entry {
        Entry(id: "test/lasagna", categoryID: "supper", title: "Lasagna", subtitle: nil, fileName: "x.txt",
              sortIndex: 1, kind: "recipe", servings: nil, totalTime: nil, difficulty: nil, sections: [],
              cuisine: "Italian", method: "Oven", courses: ["supper"], timing: timing, timingSource: "written")
    }

    private var lasagnaTiming: RecipeTiming {
        RecipeTiming(preheat: PreheatInfo(appliance: "Oven", temperatureF: 375, seconds: 900),
                     stages: [TimingStage(label: "Bake covered", seconds: 1500, kind: "cook", note: "Foil on."),
                              TimingStage(label: "Bake uncovered", seconds: 1200, kind: "cook", note: "")],
                     restSeconds: 600)
    }

    func testPlanPutsPreheatFirstAndRestLast() {
        let stages = TimerPlan.stages(for: lasagnaTiming)
        XCTAssertEqual(stages.map(\.title), ["Preheat the oven to 375 degrees F", "Bake covered", "Bake uncovered", "Rest"])
        XCTAssertEqual(stages.map(\.seconds), [900, 1500, 1200, 600])
        XCTAssertEqual(stages[1].prompt, "Put the food in the oven, then start this timer.")
        XCTAssertEqual(stages[0].spokenTitle, "Preheat the oven to 375 degrees F, 15 minutes")
    }

    func testPreheatEndsThenWaitsForTheCook() throws {
        let center = makeCenter()
        let id = try XCTUnwrap(center.start(entry: entry(timing: lasagnaTiming), now: start))
        XCTAssertEqual(alerts.prepared, 1)
        XCTAssertEqual(center.run(id)?.phase, .running)
        XCTAssertTrue(spoken.last?.contains("Timers started for Lasagna. 4 stages.") ?? false)

        center.tick(now: start.addingTimeInterval(899))
        XCTAssertEqual(center.run(id)?.index, 0)

        center.tick(now: start.addingTimeInterval(900))
        let run = try XCTUnwrap(center.run(id))
        XCTAssertEqual(run.index, 1)
        XCTAssertEqual(run.phase, .waiting)
        let message = try XCTUnwrap(spoken.last)
        XCTAssertTrue(message.contains("Preheat the oven to 375 degrees F finished"), message)
        XCTAssertTrue(message.contains("Next, stage 2 of 4, Bake covered, 25 minutes"), message)
        XCTAssertTrue(message.contains("Put the food in the oven"), message)

        // Waiting does not count down.
        XCTAssertEqual(run.remaining(at: start.addingTimeInterval(5000)), 1500)

        center.startNext(id, now: start.addingTimeInterval(1000))
        XCTAssertEqual(center.run(id)?.phase, .running)
        XCTAssertEqual(center.run(id)?.remaining(at: start.addingTimeInterval(1100)), 1400)
    }

    func testPauseResumeAndAddMinute() throws {
        let center = makeCenter()
        let id = center.startCustom(title: "Rice", seconds: 600, now: start)
        center.pause(id, now: start.addingTimeInterval(100))
        XCTAssertEqual(center.run(id)?.phase, .paused)
        XCTAssertEqual(center.run(id)?.remaining(at: start.addingTimeInterval(9999)), 500)
        center.addMinute(id, now: start.addingTimeInterval(200))
        XCTAssertEqual(center.run(id)?.remaining(at: start), 560)
        center.resume(id, now: start.addingTimeInterval(300))
        XCTAssertEqual(center.run(id)?.remaining(at: start.addingTimeInterval(310)), 550)
        center.tick(now: start.addingTimeInterval(300 + 560))
        XCTAssertEqual(center.run(id)?.phase, .finished)
        XCTAssertTrue(spoken.last?.contains("All timers for Rice are done.") ?? false)
        // One more minute on a finished timer runs the last stage again.
        center.addMinute(id, now: start.addingTimeInterval(1000))
        XCTAssertEqual(center.run(id)?.phase, .running)
        XCTAssertEqual(center.run(id)?.remaining(at: start.addingTimeInterval(1000)), 60)
    }

    func testAddMinuteWhileWaitingReturnsToTheStageThatEnded() throws {
        let center = makeCenter()
        let id = try XCTUnwrap(center.start(entry: entry(timing: lasagnaTiming), now: start))
        center.tick(now: start.addingTimeInterval(901))
        XCTAssertEqual(center.run(id)?.phase, .waiting)
        center.addMinute(id, now: start.addingTimeInterval(910))
        XCTAssertEqual(center.run(id)?.index, 0)
        XCTAssertEqual(center.run(id)?.phase, .running)
    }

    func testSkipAndSeveralTimersAtOnce() throws {
        let center = makeCenter()
        let lasagna = try XCTUnwrap(center.start(entry: entry(timing: lasagnaTiming), now: start))
        let rice = center.startCustom(title: "Rice", seconds: 120, now: start)
        XCTAssertEqual(center.activeCount, 2)
        center.skip(lasagna, now: start.addingTimeInterval(10))
        XCTAssertEqual(center.run(lasagna)?.index, 1)
        XCTAssertEqual(center.run(lasagna)?.phase, .waiting)
        center.tick(now: start.addingTimeInterval(121))
        XCTAssertEqual(center.run(rice)?.phase, .finished)
        XCTAssertEqual(center.run(lasagna)?.phase, .waiting)
        XCTAssertEqual(center.activeCount, 1)
        center.removeFinished()
        XCTAssertNil(center.run(rice))
        center.cancel(lasagna)
        XCTAssertTrue(center.runs.isEmpty)
        XCTAssertTrue(alerts.canceled.contains(lasagna))
    }

    func testTimersAreSavedAndComeBack() throws {
        let center = makeCenter()
        let id = center.startCustom(title: "Eggs", seconds: 720, preheatSeconds: 300, now: start)
        let restored = KitchenTimerCenter(defaults: defaults, alerting: nil, armTicker: false)
        XCTAssertEqual(restored.run(id)?.title, "Eggs")
        XCTAssertEqual(restored.run(id)?.stages.count, 2)
        // Time that passed while the app was closed still counts.
        restored.tick(now: start.addingTimeInterval(400))
        XCTAssertEqual(restored.run(id)?.phase, .waiting)
        XCTAssertEqual(restored.run(id)?.current?.title, "Cook")
    }

    func testBundledRecipeLoadsItsTimers() throws {
        let store = try CookbookStore.loadBundled()
        let chicken = try XCTUnwrap(store.entry("supper/baked-chicken-breasts"))
        let stages = TimerPlan.stages(for: chicken)
        XCTAssertEqual(stages.first?.title, "Preheat the oven to 400 degrees F")
        XCTAssertTrue(stages.contains { $0.kind == "cook" })
        let slow = try XCTUnwrap(store.recipes(method: "Slow Cooker").first)
        XCTAssertTrue(TimerPlan.stages(for: slow).contains { $0.seconds >= 2 * 3600 })
    }
}
