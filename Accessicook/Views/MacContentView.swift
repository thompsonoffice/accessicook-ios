import SwiftUI

#if os(macOS)
/// Mac layout: a sidebar of the four places, with the chosen one filling the window.
struct MacContentView: View {
    @EnvironmentObject private var navigation: AppNavigation

    private var selection: Binding<AppTab?> {
        Binding(get: { navigation.tab }, set: { if let tab = $0 { navigation.tab = tab } })
    }

    var body: some View {
        NavigationSplitView {
            List(selection: selection) {
                ForEach(AppTab.allCases, id: \.self) { tab in
                    Label(tab.title, systemImage: tab.systemImage)
                        .tag(tab)
                        .accessibilityIdentifier("sidebar" + tab.title)
                }
            }
            .navigationTitle("Accessicook")
            .navigationSplitViewColumnWidth(min: 170, ideal: 200, max: 260)
        } detail: {
            detail
                .id(navigation.tab)
        }
        .frame(minWidth: 820, minHeight: 560)
    }

    @ViewBuilder private var detail: some View {
        if let route = ScreenshotLaunch.route {
            NavigationStack {
                RouteView(route: route)
                    .accessicookDestinations()
            }
        } else {
            switch navigation.tab {
            case .browse: BrowseView()
            case .search: SearchView()
            case .timers: TimersView()
            case .favorites: FavoritesView()
            case .more: MoreView()
            }
        }
    }
}
#endif
