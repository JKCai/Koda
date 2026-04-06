import SwiftUI
import SwiftData

@main
struct KodaApp: App {
    @State private var appState = AppState()
    @State private var authService = AuthService()
    @State private var syncService = SyncService()
    @State private var serviceStatus = ServiceStatusChecker.shared

    init() {
        // Start performance monitoring (MetricKit)
        PerformanceMonitor.shared.startMonitoring()
        KodaLogger.logEvent(category: "Performance", event: "app_launched")
    }

    var sharedModelContainer: ModelContainer = {
        let appSupport = FileManager.default
            .urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: appSupport, withIntermediateDirectories: true)

        let schema = Schema([
            World.self,
            KodaScene.self,
            LearningUnit.self,
            Word.self,
            WordRoot.self,
            NotebookEntry.self,
            UserProfile.self,
            DailySession.self,
            SceneDescribeSession.self,
            AIReviewTracker.self,
            CategoryLevel.self,
            KnownWord.self,
            PlacementTestResult.self,
        ])

        let storeURL = appSupport.appendingPathComponent("koda.store")
        let config = ModelConfiguration(schema: schema, url: storeURL)
        do {
            return try ModelContainer(for: schema, configurations: [config])
        } catch {
            fatalError("Could not create ModelContainer: \(error)")
        }
    }()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(appState)
                .environment(authService)
                .environment(syncService)
                .environment(serviceStatus)
                .onOpenURL { url in
                    Task { await authService.handleOAuthCallback(url: url) }
                }
                .task {
                    await serviceStatus.check()
                }
                .overlay(alignment: .top) {
                    if let message = serviceStatus.statusMessage {
                        HStack(spacing: 8) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundStyle(.yellow)
                            Text(message)
                                .font(.caption)
                        }
                        .padding(10)
                        .frame(maxWidth: .infinity)
                        .background(.ultraThinMaterial)
                    }
                }
        }
        .modelContainer(sharedModelContainer)
    }
}
