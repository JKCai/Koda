import SwiftUI

struct MainTabView: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        @Bindable var state = appState

        TabView(selection: $state.selectedTab) {
            MapView()
                .tabItem {
                    Label("Map", systemImage: "map.fill")
                }
                .tag(AppState.Tab.map)

            CalendarView()
                .tabItem {
                    Label("Calendar", systemImage: "calendar")
                }
                .tag(AppState.Tab.calendar)

            NotebookView()
                .tabItem {
                    Label("Notebook", systemImage: "book.fill")
                }
                .tag(AppState.Tab.notebook)

            ProfileView()
                .tabItem {
                    Label("Me", systemImage: "person.fill")
                }
                .tag(AppState.Tab.profile)
        }
        .tint(.orange)
    }
}
