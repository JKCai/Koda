import SwiftUI

/// Global observable app state shared across the view hierarchy.
@Observable
final class AppState {
    var selectedTab: Tab = .map
    var isLoading: Bool = false
    var errorMessage: String? = nil

    enum Tab: Hashable {
        case map, calendar, notebook, profile
    }
}
