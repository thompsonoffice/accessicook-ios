import SwiftUI
#if os(iOS)
import UIKit
#endif

extension CookbookStore: ObservableObject {}

@main
struct AccessicookApp: App {
    @StateObject private var favorites: FavoritesStore
    @StateObject private var recents: RecentsStore
    @StateObject private var navigation: AppNavigation
    @StateObject private var timers: KitchenTimerCenter
    @Environment(\.scenePhase) private var scenePhase
    private let defaults: UserDefaults
    /// Kept for the life of the app, because the notification center holds its delegate weakly.
    private static let notifications = TimerNotifications()
    private let loaded: Result<CookbookStore, Error>

    init() {
        #if os(iOS)
        AccessicookApp.configureOpaqueBars()
        #endif
        let defaults = AccessicookApp.makeDefaults()
        self.defaults = defaults
        let favoritesStore = FavoritesStore(defaults: defaults)
        let recentsStore = RecentsStore(defaults: defaults)
        if let scene = ScreenshotLaunch.scene {
            let sample = ["breakfast/pancakes", "breakfast/omelette", "breakfast/bacon"].map(SavedKey.recipe)
            if scene == "favorites" { sample.forEach { favoritesStore.toggle($0) } }
            if scene == "browse" || scene == "favorites" { sample.reversed().forEach { recentsStore.record($0) } }
        }
        _favorites = StateObject(wrappedValue: favoritesStore)
        _recents = StateObject(wrappedValue: recentsStore)
        _navigation = StateObject(wrappedValue: AppNavigation(tab: ScreenshotLaunch.tab))
        let center = KitchenTimerCenter(defaults: defaults)
        center.announce = { message in
            Task { @MainActor in AccessibilityNotification.Announcement(message).post() }
        }
        center.onStageFinished = {
            Task { @MainActor in Haptics.success() }
        }
        // UI tests and screenshots never ask for notification permission.
        let quiet = ProcessInfo.processInfo.arguments.contains("-AccessicookUITesting") || ScreenshotLaunch.scene != nil
        if !quiet {
            AccessicookApp.notifications.install(center: center)
            center.alerting = AccessicookApp.notifications
        }
        KitchenTimerCenter.shared = center
        _timers = StateObject(wrappedValue: center)
        loaded = Result { try CookbookStore.loadBundled() }
    }

    /// UI tests launch with -AccessicookUITesting so they start from a clean, separate store
    /// and never touch real favorites.
    private static func makeDefaults() -> UserDefaults {
        let arguments = ProcessInfo.processInfo.arguments
        let suiteName = arguments.contains("-AccessicookUITesting") ? "AccessicookUITesting"
            : (ScreenshotLaunch.scene != nil ? "AccessicookScreenshot" : nil)
        guard let suiteName, let suite = UserDefaults(suiteName: suiteName) else { return .standard }
        suite.removePersistentDomain(forName: suiteName)
        return suite
    }

    #if os(iOS)
    /// Opaque bars with the label color, so unselected tab and title text clears the contrast audit.
    private static func configureOpaqueBars() {
        let tab = UITabBarAppearance()
        tab.configureWithOpaqueBackground()
        let normal = tab.stackedLayoutAppearance.normal
        normal.iconColor = .label
        normal.titleTextAttributes = [.foregroundColor: UIColor.label]
        let selected = tab.stackedLayoutAppearance.selected
        selected.iconColor = UIColor(red: 0.043, green: 0.227, blue: 0.431, alpha: 1)
        selected.titleTextAttributes = [.foregroundColor: UIColor(red: 0.043, green: 0.227, blue: 0.431, alpha: 1)]
        UITabBar.appearance().standardAppearance = tab
        UITabBar.appearance().scrollEdgeAppearance = tab

        let navigation = UINavigationBarAppearance()
        navigation.configureWithOpaqueBackground()
        navigation.titleTextAttributes = [.foregroundColor: UIColor.label]
        navigation.largeTitleTextAttributes = [.foregroundColor: UIColor.label]
        UINavigationBar.appearance().standardAppearance = navigation
        UINavigationBar.appearance().scrollEdgeAppearance = navigation
    }
    #endif

    var body: some Scene {
        WindowGroup {
            switch loaded {
            case .success(let store):
                RootView()
                    .environmentObject(store)
                    .environmentObject(favorites)
                    .environmentObject(recents)
                    .environmentObject(navigation)
                    .environmentObject(timers)
                    .defaultAppStorage(defaults)
                    .onChange(of: scenePhase) { _, phase in
                        if phase == .active { timers.tick() }
                    }
                    #if os(macOS)
                    .onAppear { MacScreenshot.captureIfRequested() }
                    #endif
            case .failure(let error):
                Text("Accessicook could not load its recipes. \(error.localizedDescription)")
                    .font(.body)
                    .padding()
            }
        }
        #if os(macOS)
        .defaultSize(width: 1100, height: 740)
        .commands {
            CommandGroup(replacing: .newItem) {}
            CommandMenu("Go") {
                ForEach(AppTab.allCases, id: \.self) { tab in
                    Button(tab.title) { navigation.tab = tab }
                        .keyboardShortcut(tab.shortcut, modifiers: .command)
                }
            }
            CommandGroup(after: .textEditing) {
                Button("Search") { navigation.tab = .search }
                    .keyboardShortcut("f", modifiers: .command)
            }
        }
        #endif
    }
}

/// Applies the text size chosen in Settings, and turns off motion when Reduce Motion is on.
struct RootView: View {
    @AppStorage(TextSizeOption.storageKey) private var textSize: TextSizeOption = .system
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        let base = ContentView()
            .transaction { transaction in
                if reduceMotion { transaction.disablesAnimations = true }
            }
        let sized: AnyView = {
            if let size = textSize.dynamicTypeSize {
                return AnyView(base.dynamicTypeSize(size))
            }
            return AnyView(base)
        }()
        if contrast == .increased {
            sized.environment(\.legibilityWeight, .bold)
        } else {
            sized
        }
    }
}
