import Foundation

struct CookbookData: Codable, Hashable {
    var version: Int
    var title: String
    var honestNotes: [String]
    var categories: [CookbookCategory]
    /// Cooking methods (appliances) in browse order. Added in 1.1.
    var methods: [CookingMethodInfo]?
    var entries: [Entry]
}

/// An appliance or way of cooking, such as Air Fryer or Slow Cooker.
struct CookingMethodInfo: Codable, Hashable, Identifiable {
    var name: String
    var summary: String
    var sortIndex: Int
    var id: String { name }

    /// Shown in lists. Slow Cooker also says Crockpot, so either word finds it.
    var displayName: String { name == "Slow Cooker" ? "Crockpot and Slow Cooker" : name }
}

/// Structured timers for one recipe: an optional preheat, then timed stages, then an optional rest.
struct RecipeTiming: Codable, Hashable {
    var preheat: PreheatInfo?
    var stages: [TimingStage]
    var restSeconds: Int

    var isEmpty: Bool { preheat == nil && stages.isEmpty && restSeconds <= 0 }
}

struct PreheatInfo: Codable, Hashable {
    var appliance: String
    var temperatureF: Int
    var seconds: Int
}

struct TimingStage: Codable, Hashable {
    var label: String
    var seconds: Int
    /// cook, flip, stir, rest, chill, soak, or rise.
    var kind: String
    var note: String
}

struct CookbookCategory: Codable, Identifiable, Hashable {
    var id: String
    var name: String
    var kind: String
    var summary: String
    var sortIndex: Int

    var isLesson: Bool { kind == "lesson" }
}

struct Entry: Codable, Identifiable, Hashable {
    var id: String
    var categoryID: String
    var title: String
    var subtitle: String?
    var fileName: String
    var sortIndex: Int
    var kind: String
    var servings: String?
    var totalTime: String?
    var difficulty: String?
    var sections: [RecipeSection]
    /// Added in 1.1. Lessons have none of these.
    var cuisine: String?
    var method: String?
    var courses: [String]?
    var timing: RecipeTiming?
    /// "written" for 1.1 recipes, or "derived from steps" for the book's original recipes.
    var timingSource: String?

    var isLesson: Bool { kind == "lesson" }
    var courseIDs: [String] { courses ?? [categoryID] }
    var hasTimers: Bool { !(timing?.isEmpty ?? true) }
    var noun: String { isLesson ? "lesson" : "recipe" }
}

/// One headed block of a recipe or lesson. Named so it does not shadow SwiftUI.Section.
struct RecipeSection: Codable, Identifiable, Hashable {
    var id: String
    var title: String
    var isSteps: Bool
    var blocks: [Block]
}

struct Block: Codable, Hashable {
    var kind: String
    var text: String
    var number: Int?

    var isStep: Bool { kind == "step" }
}

/// One cooking method inside a step section. Bacon has four (skillet and oven, pork and turkey).
/// Most recipes have one method titled "Steps".
struct CookMethod: Identifiable, Hashable {
    var id: String
    var title: String
    var steps: [CookStep]
}

struct CookStep: Identifiable, Hashable {
    var id: String
    var number: Int
    var text: String
    var timer: StepTimerCue?
}

enum BrowseAxis: String, Hashable, CaseIterable {
    case method, cuisine, course

    var title: String {
        switch self {
        case .method: return "By appliance"
        case .cuisine: return "By cuisine"
        case .course: return "By course"
        }
    }
}

enum Route: Hashable {
    case category(String)
    case axis(BrowseAxis)
    case method(String)
    case cuisine(String)
    case course(String)
    case timers
    case timerRun(UUID)
    case newTimer
    case entry(String)
    case cook(String)
    case recents
    case settings
    case textSize
    case about
    case privacy
}

enum SavedKey {
    static func recipe(_ id: String) -> String { "recipe:" + id }

    static func entryID(_ key: String) -> String? {
        guard key.hasPrefix("recipe:") else { return nil }
        return String(key.dropFirst(7))
    }
}

extension Optional where Wrapped == String {
    var nonEmpty: String? {
        switch self {
        case .some(let value) where !value.isEmpty: return value
        default: return nil
        }
    }
}

/// NSObject so Bundle(for:) finds the app bundle that holds the JSON.
final class CookbookBundleToken: NSObject {}
