import SwiftUI
#if os(macOS)
import AppKit
#else
import UIKit
#endif

/// Words that name the device. The iPhone app keeps its original wording.
enum Device {
    #if os(macOS)
    static let name = "Mac"
    static let settingsName = "System Settings"
    static let textSizeHelp = "Every screen uses text styles that scale. Pick a size here to make text larger or smaller inside Accessicook. This includes the largest accessibility sizes."
    #else
    static let name = "iPhone"
    static let settingsName = "iPhone Settings"
    static let textSizeHelp = "Every screen uses Dynamic Type. Use iPhone setting follows Settings, Accessibility, Display and Text Size. This includes the largest accessibility sizes."
    #endif
}

extension Color {
    /// Primary text color on both platforms.
    static var accLabel: Color {
        #if os(macOS)
        Color(nsColor: .labelColor)
        #else
        Color(uiColor: .label)
        #endif
    }

    /// Plain page background on both platforms.
    static var accBackground: Color {
        #if os(macOS)
        Color(nsColor: .windowBackgroundColor)
        #else
        Color(uiColor: .systemBackground)
        #endif
    }
}

extension View {
    /// Compact title bar on iPhone. On Mac the title already sits in the window toolbar.
    @ViewBuilder
    func compactNavigationTitle() -> some View {
        #if os(iOS)
        self.navigationBarTitleDisplayMode(.inline)
        #else
        self
        #endif
    }

    /// Grouped form look on Mac, so Settings reads as sections. iPhone keeps its default.
    @ViewBuilder
    func macGroupedForm() -> some View {
        #if os(macOS)
        self.formStyle(.grouped)
        #else
        self
        #endif
    }

    /// Search field in the navigation bar on iPhone, in the window toolbar on Mac.
    @ViewBuilder
    func accessicookSearchable(text: Binding<String>) -> some View {
        #if os(iOS)
        self.searchable(text: text, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search")
            .textInputAutocapitalization(.never)
        #else
        self.searchable(text: text, prompt: "Search")
        #endif
    }
}

/// Keeps the screen (iPhone) or display (Mac) awake while a recipe is being cooked.
enum KeepAwake {
    #if os(macOS)
    private static var activity: NSObjectProtocol?
    static func set(_ on: Bool) {
        if on {
            if activity == nil {
                activity = ProcessInfo.processInfo.beginActivity(
                    options: [.idleDisplaySleepDisabled, .userInitiated],
                    reason: "Cooking mode is open")
            }
        } else if let activity {
            ProcessInfo.processInfo.endActivity(activity)
            self.activity = nil
        }
    }
    #else
    static func set(_ on: Bool) {
        UIApplication.shared.isIdleTimerDisabled = on
    }
    #endif
}

/// A short tap when a timer finishes. The Mac uses the trackpad's haptic if there is one.
enum Haptics {
    static func success() {
        #if os(macOS)
        NSHapticFeedbackManager.defaultPerformer.perform(.levelChange, performanceTime: .default)
        #else
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        #endif
    }
}

/// The four places the app is organized around. iPhone shows them as tabs, Mac as a sidebar.
enum AppTab: String, Hashable, CaseIterable {
    case browse, search, timers, favorites, more

    var title: String {
        switch self {
        case .browse: return "Browse"
        case .search: return "Search"
        case .timers: return "Timers"
        case .favorites: return "Favorites"
        case .more: return "More"
        }
    }

    var systemImage: String {
        switch self {
        case .browse: return "books.vertical"
        case .search: return "magnifyingglass"
        case .timers: return "timer"
        case .favorites: return "star"
        case .more: return "ellipsis.circle"
        }
    }

    var shortcut: KeyEquivalent {
        switch self {
        case .browse: return "1"
        case .search: return "2"
        case .timers: return "3"
        case .favorites: return "4"
        case .more: return "5"
        }
    }
}

final class AppNavigation: ObservableObject {
    @Published var tab: AppTab

    init(tab: AppTab = .browse) {
        self.tab = tab
    }
}

/// Launch arguments used only by the screenshot helper on the Mac build runner.
enum ScreenshotLaunch {
    static let sampleRecipe = "breakfast/pancakes"

    static var scene: String? {
        let args = ProcessInfo.processInfo.arguments
        guard let index = args.firstIndex(of: "-AccessicookScreenshot") else { return nil }
        if args.indices.contains(index + 1), !args[index + 1].hasPrefix("-") {
            return args[index + 1]
        }
        return "browse"
    }

    static var outputPath: String? {
        let args = ProcessInfo.processInfo.arguments
        guard let index = args.firstIndex(of: "-AccessicookScreenshotPath"),
              args.indices.contains(index + 1) else { return nil }
        return args[index + 1]
    }

    static var tab: AppTab {
        switch scene {
        case "search": return .search
        case "favorites": return .favorites
        case "settings", "about", "more": return .more
        default: return .browse
        }
    }

    /// Scenes that show one page in the detail area instead of a tab's own screen.
    static var route: Route? {
        switch scene {
        case "recipe": return .entry(sampleRecipe)
        case "cook": return .cook(sampleRecipe)
        case "settings": return .settings
        case "about": return .about
        default: return nil
        }
    }

    static var searchText: String { scene == "search" ? "pancakes" : "" }
}
