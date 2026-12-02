import SwiftUI

/// The Timers tab: every running recipe timer and custom timer, newest last.
struct TimersView: View {
    @EnvironmentObject private var timers: KitchenTimerCenter

    var body: some View {
        NavigationStack {
            List {
                Section {
                    NavigationLink(value: Route.newTimer) {
                        Text("New timer")
                            .font(.body.weight(.semibold))
                            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    }
                    .accessibilityHint("Makes a timer of your own, with an optional preheat stage.")
                    .accessibilityIdentifier("newTimer")
                } header: {
                    SectionHeader("Start a timer")
                }
                if timers.runs.isEmpty {
                    Section {
                        Text("No timers yet. Open a recipe and choose Start timers to load its preheat, cook, and rest timers in order. Several timers can run at once.")
                            .font(.body)
                            .readableSecondary()
                            .fixedSize(horizontal: false, vertical: true)
                    }
                } else {
                    Section {
                        ForEach(timers.runs) { run in
                            TimerRunRow(run: run)
                        }
                    } header: {
                        SectionHeader(timers.runs.count == 1 ? "1 timer" : "\(timers.runs.count) timers")
                    }
                    if timers.runs.contains(where: { $0.phase == .finished }) {
                        Section {
                            Button("Clear finished timers") { timers.removeFinished() }
                                .font(.body)
                                .accessibilityHint("Removes timers whose stages are all done.")
                        }
                    }
                }
            }
            .navigationTitle("Timers")
            .tint(Color.accLabel)
            .accessicookDestinations()
        }
    }
}

/// A list row read as one element, with VoiceOver actions so a timer can be controlled without opening it.
struct TimerRunRow: View {
    let run: KitchenTimerRun
    @EnvironmentObject private var timers: KitchenTimerCenter
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        NavigationLink(value: Route.timerRun(run.id)) {
            TimelineView(.periodic(from: .now, by: 1)) { context in
                VStack(alignment: .leading, spacing: 3) {
                    Text(run.title)
                        .font(.body.weight(.semibold))
                        .fixedSize(horizontal: false, vertical: true)
                    Text(detail(at: context.date))
                        .font(.body)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .foregroundStyle(scheme == .dark ? Color.white : Color.black)
                .padding(.vertical, 4)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(run.status(at: context.date))
            }
        }
        .accessibilityAction(named: Text(primaryActionName)) { primaryAction() }
        .accessibilityAction(named: Text("Add one minute")) { timers.addMinute(run.id) }
        .accessibilityAction(named: Text("Cancel these timers")) { timers.cancel(run.id) }
        .accessibilityIdentifier("timerRow")
    }

    private func detail(at date: Date) -> String {
        guard let current = run.current else { return "Done" }
        switch run.phase {
        case .running:
            return "\(run.position), \(current.title), \(StepTimerParser.clock(run.remaining(at: date))) left"
        case .paused:
            return "\(run.position), \(current.title), paused at \(StepTimerParser.clock(run.remaining(at: date)))"
        case .waiting:
            return "Ready: \(run.position.lowercased()), \(current.title)"
        case .finished:
            return "All timers done"
        }
    }

    private var primaryActionName: String {
        switch run.phase {
        case .running: return "Pause"
        case .paused: return "Resume"
        case .waiting: return "Start \(run.current?.title ?? "next stage")"
        case .finished: return "Remove"
        }
    }

    private func primaryAction() {
        switch run.phase {
        case .running: timers.pause(run.id)
        case .paused: timers.resume(run.id)
        case .waiting: timers.startNext(run.id)
        case .finished: timers.cancel(run.id)
        }
    }
}

/// One timer run: the current stage, a large clock, and full-width controls.
struct TimerRunView: View {
    let runID: UUID
    @EnvironmentObject private var timers: KitchenTimerCenter
    @Environment(\.scenePhase) private var scenePhase
    @State private var confirmCancel = false

    var body: some View {
        Group {
            if let run = timers.run(runID) {
                content(run)
            } else {
                Text("These timers were canceled.")
                    .font(.body)
                    .padding()
            }
        }
        .navigationTitle("Timer")
        .inlineTitle()
        .onAppear {
            KeepAwake.set(true)
            timers.tick()
        }
        .onDisappear { KeepAwake.set(false) }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { timers.tick() }
        }
    }

    @ViewBuilder private func content(_ run: KitchenTimerRun) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text(run.title)
                    .font(.title.weight(.bold))
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                if let current = run.current, run.phase != .finished {
                    Text("\(run.position): \(current.title)")
                        .font(.title2.weight(.semibold))
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityIdentifier("timerStage")
                    if run.phase == .waiting, !current.prompt.isEmpty {
                        BodyText(current.prompt)
                    }
                    TimelineView(.periodic(from: .now, by: 1)) { context in
                        let left = run.remaining(at: context.date)
                        VStack(alignment: .leading, spacing: 6) {
                            Text(StepTimerParser.clock(left))
                                .font(.system(.largeTitle, design: .rounded).monospacedDigit().weight(.bold))
                                .foregroundStyle(Color.accLabel)
                                .fixedSize(horizontal: false, vertical: true)
                                // VoiceOver uses the wrapping sentence below, which matches what the audit reads.
                                .accessibilityHidden(true)
                            Text(clockLabel(run, left: left))
                                .font(.title3.weight(.semibold))
                                .foregroundStyle(Color.accLabel)
                                .fixedSize(horizontal: false, vertical: true)
                                .background(Color.accBackground)
                                .accessibilityAddTraits(.updatesFrequently)
                                .accessibilityIdentifier("timerClock")
                            Text(phaseText(run))
                                .font(.title3)
                                .foregroundStyle(Color.accLabel)
                                .fixedSize(horizontal: false, vertical: true)
                                .background(Color.accBackground)
                        }
                    }
                    if !current.note.isEmpty {
                        BodyText(current.note)
                    }
                } else {
                    Text("All timers done")
                        .font(.title2.weight(.bold))
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityIdentifier("timerStage")
                }
                controls(run)
                DetailSection("All stages") {
                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(Array(run.stages.enumerated()), id: \.offset) { offset, stage in
                            BodyText("\(offset + 1). \(stage.spokenTitle). \(stageState(run, offset))")
                        }
                    }
                }
            }
            .padding()
            .frame(maxWidth: 800, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .confirmationDialog("Cancel the timers for \(run.title)?", isPresented: $confirmCancel, titleVisibility: .visible) {
            Button("Cancel timers", role: .destructive) { timers.cancel(run.id) }
            Button("Keep timers", role: .cancel) {}
        }
    }

    @ViewBuilder private func controls(_ run: KitchenTimerRun) -> some View {
        switch run.phase {
        case .waiting:
            if let current = run.current {
                LargeTextButton(title: "Start \(current.title), \(StepTimerParser.spokenRemaining(current.seconds))",
                                systemImage: "play.fill",
                                hint: "Starts \(run.position.lowercased()).",
                                identifier: "startNextStage") {
                    timers.startNext(run.id)
                }
            }
            if run.index > 0 {
                LargeTextButton(title: "Add 1 minute to \(run.stages[run.index - 1].title)",
                                systemImage: "plus", hint: "Runs the stage that just finished for one more minute.",
                                identifier: "addMinute", prominent: false) {
                    timers.addMinute(run.id)
                }
            }
            LargeTextButton(title: "Skip this stage", systemImage: "forward.end",
                            hint: "Moves on without timing this stage.", identifier: "skipStage", prominent: false) {
                timers.skip(run.id)
            }
        case .running:
            LargeTextButton(title: "Pause", systemImage: "pause.fill", hint: "Pauses this stage.",
                            identifier: "pauseTimer") { timers.pause(run.id) }
            LargeTextButton(title: "Add 1 minute", systemImage: "plus", hint: "Adds 60 seconds to this stage.",
                            identifier: "addMinute", prominent: false) { timers.addMinute(run.id) }
            LargeTextButton(title: "Finish this stage now", systemImage: "forward.end",
                            hint: "Ends this stage early and gets the next one ready.",
                            identifier: "skipStage", prominent: false) { timers.skip(run.id) }
        case .paused:
            LargeTextButton(title: "Resume", systemImage: "play.fill", hint: "Continues this stage.",
                            identifier: "resumeTimer") { timers.resume(run.id) }
            LargeTextButton(title: "Add 1 minute", systemImage: "plus", hint: "Adds 60 seconds to this stage.",
                            identifier: "addMinute", prominent: false) { timers.addMinute(run.id) }
            LargeTextButton(title: "Finish this stage now", systemImage: "forward.end",
                            hint: "Ends this stage early and gets the next one ready.",
                            identifier: "skipStage", prominent: false) { timers.skip(run.id) }
        case .finished:
            LargeTextButton(title: "Add 1 minute", systemImage: "plus",
                            hint: "Runs the last stage for one more minute.",
                            identifier: "addMinute", prominent: false) { timers.addMinute(run.id) }
        }
        LargeTextButton(title: run.phase == .finished ? "Remove these timers" : "Cancel these timers",
                        systemImage: "xmark", hint: "Stops every stage for \(run.title).",
                        identifier: "cancelTimers", prominent: false) {
            if run.phase == .finished { timers.cancel(run.id) } else { confirmCancel = true }
        }
    }

    private func clockLabel(_ run: KitchenTimerRun, left: Int) -> String {
        switch run.phase {
        case .running: return "Time left, \(StepTimerParser.spokenRemaining(left))."
        case .paused: return "Paused, \(StepTimerParser.spokenRemaining(left)) left."
        case .waiting: return "Ready to start, \(StepTimerParser.spokenRemaining(left))."
        case .finished: return "Done."
        }
    }

    private func phaseText(_ run: KitchenTimerRun) -> String {
        switch run.phase {
        case .running: return "Running"
        case .paused: return "Paused"
        case .waiting: return "Waiting for you to start it"
        case .finished: return "Done"
        }
    }

    private func stageState(_ run: KitchenTimerRun, _ offset: Int) -> String {
        if run.phase == .finished || offset < run.index { return "Done." }
        if offset == run.index {
            switch run.phase {
            case .running: return "Running now."
            case .paused: return "Paused."
            default: return "Ready to start."
            }
        }
        return "Not started."
    }
}

/// A timer of your own, with an optional preheat stage first.
struct NewTimerView: View {
    @EnvironmentObject private var timers: KitchenTimerCenter
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var hours = 0
    @State private var minutes = 10
    @State private var preheat = false
    @State private var preheatMinutes = 15

    private var totalSeconds: Int { hours * 3600 + minutes * 60 }

    var body: some View {
        Form {
            Section {
                FormHeading("New timer", font: .title2.weight(.bold))
                FormHeading("Name", font: .title3.weight(.bold))
                TextField("Name, for example Rice", text: $name, axis: .vertical)
                    .font(.body)
                    .accessibilityIdentifier("timerName")
            }
            Section {
                FormHeading("Length", font: .title3.weight(.bold))
                Stepper("Hours: \(hours)", value: $hours, in: 0...12)
                    .accessibilityIdentifier("timerHours")
                Stepper("Minutes: \(minutes)", value: $minutes, in: 0...59)
                    .accessibilityIdentifier("timerMinutes")
            }
            Section {
                FormHeading("Preheat", font: .title3.weight(.bold))
                Toggle("Preheat first", isOn: $preheat)
                if preheat {
                    Stepper("Preheat minutes: \(preheatMinutes)", value: $preheatMinutes, in: 1...45)
                }
            }
            Section {
                Button {
                    timers.startCustom(title: name, seconds: totalSeconds, preheatSeconds: preheat ? preheatMinutes * 60 : 0)
                    dismiss()
                } label: {
                    Text(totalSeconds > 0 ? "Start timer, \(StepTimerParser.spokenRemaining(totalSeconds))" : "Choose a length first")
                        .font(.body.weight(.semibold))
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                }
                .disabled(totalSeconds == 0)
                .accessibilityIdentifier("startCustomTimer")
            }
        }
        .macGroupedForm()
        // An empty title, as on recipe pages: a short inline title can be clipped beside the back button.
        .navigationTitle("")
        .inlineTitle()
    }
}

/// The timer plan on a recipe page, with the Start timers button.
struct RecipeTimersSection: View {
    let entry: Entry
    let start: () -> Void

    var body: some View {
        let stages = TimerPlan.stages(for: entry)
        DetailSection("Timers") {
            if stages.isEmpty {
                BodyText("This recipe has no timed stages.")
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(stages) { stage in
                        BodyText("\(stage.id + 1). \(stage.spokenTitle)")
                    }
                    if entry.timingSource == "derived from steps" {
                        BodyText("These timers were read from the times in the steps. The steps have the details.")
                    }
                    LargeTextButton(title: "Start timers", systemImage: "timer",
                                    hint: "Starts stage 1, \(stages[0].spokenTitle). When a stage ends, Accessicook tells you and offers the next one.",
                                    identifier: "startTimers", action: start)
                }
            }
        }
    }
}

/// A heading row inside a form. Form section headers only partly follow Dynamic Type.
struct FormHeading: View {
    let title: String
    let font: Font
    init(_ title: String, font: Font) {
        self.title = title
        self.font = font
    }
    var body: some View {
        Text(title)
            .font(font)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }
}
