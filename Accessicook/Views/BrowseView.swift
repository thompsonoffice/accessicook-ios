import SwiftUI

struct BrowseView: View {
    @EnvironmentObject private var store: CookbookStore
    @EnvironmentObject private var recents: RecentsStore

    var body: some View {
        let recentKeys = Array(recents.keys.filter { store.title(forKey: $0) != nil }.prefix(3))
        NavigationStack {
            List {
                if let start = store.startHere {
                    Section {
                        EntryRow(entry: start)
                    } header: {
                        SectionHeader("Start here")
                    }
                }
                if !recentKeys.isEmpty {
                    Section {
                        ForEach(recentKeys, id: \.self) { key in
                            if let id = SavedKey.entryID(key), let entry = store.entry(id) {
                                EntryRow(entry: entry)
                            }
                        }
                        if recents.keys.count > recentKeys.count {
                            NavigationLink("All recently viewed (\(recents.keys.count))", value: Route.recents)
                        }
                    } header: {
                        SectionHeader("Recently Viewed")
                    }
                }
                Section {
                    NavigationLink(value: Route.axis(.method)) {
                        LabeledCountRow(title: "By appliance", count: store.methods.count,
                                        noun: "appliance", plural: "appliances")
                    }
                    .accessibilityIdentifier("browseByAppliance")
                    NavigationLink(value: Route.axis(.cuisine)) {
                        LabeledCountRow(title: "By cuisine", count: store.cuisines.count,
                                        noun: "cuisine", plural: "cuisines")
                    }
                    .accessibilityIdentifier("browseByCuisine")
                    NavigationLink(value: Route.axis(.course)) {
                        LabeledCountRow(title: "By course", count: store.courses.count,
                                        noun: "course", plural: "courses")
                    }
                    .accessibilityIdentifier("browseByCourse")
                } header: {
                    SectionHeader("Browse \(store.recipeCount) recipes")
                }
                Section {
                    ForEach(store.categories.filter(\.isLesson)) { category in
                        NavigationLink(value: Route.category(category.id)) {
                            LabeledCountRow(title: category.name, count: store.entries(in: category.id).count,
                                            noun: "lesson", plural: "lessons")
                        }
                    }
                } header: {
                    SectionHeader("Lessons")
                }
            }
            .navigationTitle("Accessicook")
            .tint(Color.accLabel)
            .accessicookDestinations()
        }
    }
}

struct CategoryView: View {
    let category: CookbookCategory
    @EnvironmentObject private var store: CookbookStore

    var body: some View {
        let list = store.entries(in: category.id)
        List {
            Section {
                Text(category.summary)
                    .font(.body)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Section {
                ForEach(list) { entry in
                    EntryRow(entry: entry)
                }
            } header: {
                SectionHeader("\(list.count) \(list.count == 1 ? (category.isLesson ? "lesson" : "recipe") : (category.isLesson ? "lessons" : "recipes"))")
            }
        }
        .navigationTitle(category.name)
        .inlineTitle()
        .tint(Color.accLabel)
    }
}

/// The list of appliances, cuisines, or courses, each with its recipe count.
struct BrowseAxisView: View {
    let axis: BrowseAxis
    @EnvironmentObject private var store: CookbookStore

    var body: some View {
        List {
            Section {
                switch axis {
                case .method:
                    ForEach(store.methods) { method in
                        NavigationLink(value: Route.method(method.name)) {
                            LabeledCountRow(title: method.displayName, count: store.recipes(method: method.name).count,
                                            noun: "recipe", plural: "recipes")
                        }
                    }
                case .cuisine:
                    ForEach(store.cuisines, id: \.self) { cuisine in
                        NavigationLink(value: Route.cuisine(cuisine)) {
                            LabeledCountRow(title: cuisine, count: store.recipes(cuisine: cuisine).count,
                                            noun: "recipe", plural: "recipes")
                        }
                    }
                case .course:
                    ForEach(store.courses) { course in
                        NavigationLink(value: Route.course(course.id)) {
                            LabeledCountRow(title: course.name, count: store.recipes(course: course.id).count,
                                            noun: "recipe", plural: "recipes")
                        }
                    }
                }
            } header: {
                SectionHeader(axis.title)
            }
        }
        .navigationTitle(axis.title)
        .inlineTitle()
        .tint(Color.accLabel)
    }
}

/// Recipes for one appliance, cuisine, or course, grouped under headings so the VoiceOver
/// headings rotor can jump between groups. A filter field narrows the list.
struct RecipeGroup {
    let name: String
    let entries: [Entry]
}

struct RecipeListView: View {
    enum Grouping { case course, method }

    let title: String
    let summary: String?
    let entries: [Entry]
    let grouping: Grouping
    let filterName: String
    @EnvironmentObject private var store: CookbookStore
    @State private var filter = ""

    var body: some View {
        let shown = filtered
        let groups = grouped(shown)
        List {
            Section {
                if let summary {
                    Text(summary)
                        .font(.body)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Text(shown.count == 1 ? "1 recipe" : "\(shown.count) recipes")
                    .font(.body)
                    .accessibilityIdentifier("listCount")
            }
            ForEach(groups, id: \.name) { group in
                Section {
                    ForEach(group.entries) { entry in
                        EntryRow(entry: entry)
                    }
                } header: {
                    SectionHeader("\(group.name), \(group.entries.count)")
                }
            }
        }
        .accessicookSearchable(text: $filter)
        .navigationTitle(title)
        .inlineTitle()
        .tint(Color.accLabel)
    }

    private var filtered: [Entry] {
        let words = CookbookStore.terms(filter)
        guard !words.isEmpty else { return entries }
        let ids = Set(store.search(filter).map(\.id))
        return entries.filter { ids.contains($0.id) }
    }

    private func grouped(_ list: [Entry]) -> [RecipeGroup] {
        var result: [RecipeGroup] = []
        switch grouping {
        case .course:
            for course in store.courses {
                let items = list.filter { $0.categoryID == course.id }
                if !items.isEmpty { result.append(RecipeGroup(name: course.name, entries: items)) }
            }
        case .method:
            for method in store.methods {
                let items = list.filter { $0.method == method.name }
                if !items.isEmpty { result.append(RecipeGroup(name: method.displayName, entries: items)) }
            }
        }
        return result
    }
}

struct RecentsView: View {
    @EnvironmentObject private var store: CookbookStore
    @EnvironmentObject private var recents: RecentsStore

    var body: some View {
        let keys = recents.keys.filter { store.title(forKey: $0) != nil }
        List {
            if keys.isEmpty {
                Text("Nothing viewed yet. Recipes and lessons you open appear here, newest first.")
                    .font(.body)
                    .readableSecondary()
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Section {
                    ForEach(keys, id: \.self) { key in
                        if let id = SavedKey.entryID(key), let entry = store.entry(id) {
                            EntryRow(entry: entry)
                                .accessibilityAction(named: Text("Remove from Recently Viewed")) {
                                    recents.remove(key)
                                }
                                .swipeActions {
                                    Button(role: .destructive) {
                                        recents.remove(key)
                                    } label: {
                                        Label("Remove from Recently Viewed", systemImage: "trash")
                                    }
                                }
                        }
                    }
                } header: {
                    SectionHeader("\(keys.count) \(keys.count == 1 ? "page" : "pages"), newest first")
                }
                Section {
                    Button("Clear Recently Viewed", role: .destructive) { recents.removeAll() }
                        .accessibilityHint("Removes every recently viewed page from this \(Device.name).")
                }
            }
        }
        .navigationTitle("Recently Viewed")
        .inlineTitle()
    }
}
