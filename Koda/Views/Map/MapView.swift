import SwiftUI
import SwiftData

struct MapView: View {
    @Query(sort: \World.order) private var worlds: [World]
    @Query private var profiles: [UserProfile]
    @Environment(\.modelContext) private var modelContext

    @State private var selectedWorldId: UUID?

    private var profile: UserProfile? { profiles.first }

    private var selectedWorld: World? {
        if let id = selectedWorldId { return worlds.first { $0.id == id } }
        // Default: first unlocked world that isn't fully completed, else first world
        return worlds.first { $0.isUnlocked && $0.completedScenes < $0.scenes.count }
            ?? worlds.first
    }

    var body: some View {
        NavigationStack {
            ZStack {
                // Background gradient based on selected world
                backgroundGradient.ignoresSafeArea()

                VStack(spacing: 0) {
                    mapHeader
                    worldSelector
                    scenePath
                }
            }
            .navigationBarHidden(true)
            .navigationDestination(for: KodaScene.self) { scene in
                let color = themeColor(for: scene)
                let wName = worldName(for: scene)
                SceneDetailView(scene: scene, themeColor: color, worldName: wName)
            }
            .onAppear {
                if worlds.isEmpty { seedWorlds() }
            }
        }
    }

    private var currentTheme: Color {
        guard let world = selectedWorld else { return .orange }
        return WorldTheme.color(for: world.order)
    }

    private var backgroundGradient: some View {
        LinearGradient(
            colors: [
                Color(.systemBackground),
                currentTheme.opacity(0.06),
                currentTheme.opacity(0.12)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    // MARK: - Header

    private var mapHeader: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Koda")
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                if let profile {
                    Text("Day \(max(1, profile.currentStreak)) · \(profile.totalWordsLearned) words")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            HStack(spacing: 8) {
                if let profile {
                    StreakBadge(streak: profile.currentStreak,
                                isActive: profile.lastActivityDate.map { Calendar.current.isDateInToday($0) } ?? false)
                }
                EnergyIndicatorView()
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .padding(.bottom, 10)
    }

    // MARK: - World selector (horizontal scroll)

    private var worldSelector: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(worlds) { world in
                        worldTab(world)
                            .id(world.id)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 8)
            }
            .onChange(of: selectedWorldId) { _, newId in
                if let id = newId {
                    withAnimation { proxy.scrollTo(id, anchor: .center) }
                }
            }
        }
    }

    private func worldTab(_ world: World) -> some View {
        let isSelected = selectedWorld?.id == world.id
        let color = WorldTheme.color(for: world.order)
        let progress: Double = world.scenes.count > 0
            ? Double(world.completedScenes) / Double(world.scenes.count) : 0

        return Button {
            guard world.isUnlocked else { return }
            withAnimation(.spring(response: 0.3)) { selectedWorldId = world.id }
        } label: {
            VStack(spacing: 6) {
                ZStack {
                    // Progress ring
                    Circle()
                        .stroke(color.opacity(0.15), lineWidth: 3)
                        .frame(width: 52, height: 52)
                    Circle()
                        .trim(from: 0, to: progress)
                        .stroke(color, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .frame(width: 52, height: 52)

                    // Icon
                    Image(systemName: worldIcon(for: world.order))
                        .font(.title3.bold())
                        .foregroundStyle(world.isUnlocked ? color : .gray)
                        .frame(width: 46, height: 46)
                        .background(
                            isSelected
                                ? color.opacity(0.15)
                                : Color(.systemGray6)
                        )
                        .clipShape(Circle())

                    if !world.isUnlocked {
                        Circle()
                            .fill(.ultraThinMaterial)
                            .frame(width: 46, height: 46)
                        Image(systemName: "lock.fill")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                Text(world.name)
                    .font(.system(size: 10, weight: isSelected ? .bold : .medium))
                    .foregroundStyle(isSelected ? color : .secondary)
                    .lineLimit(1)
                    .frame(width: 64)
            }
            .padding(.vertical, 4)
            .overlay(alignment: .bottom) {
                if isSelected {
                    Capsule()
                        .fill(color)
                        .frame(width: 24, height: 3)
                        .offset(y: 4)
                }
            }
        }
        .buttonStyle(.plain)
        .opacity(world.isUnlocked ? 1 : 0.5)
    }

    // MARK: - Scene path (Duolingo-style vertical)

    private var scenePath: some View {
        ScrollView {
            if let world = selectedWorld, world.isUnlocked {
                let scenes = world.scenes.sorted { $0.order < $1.order }
                let color = WorldTheme.color(for: world.order)

                LazyVStack(spacing: 0) {
                    ForEach(Array(scenes.enumerated()), id: \.element.id) { index, scene in
                        VStack(spacing: 0) {
                            sceneNode(scene, index: index, themeColor: color)
                                .frame(maxWidth: .infinity, alignment: nodeAlignment(for: index))

                            if index < scenes.count - 1 {
                                PathConnector(
                                    color: color,
                                    fromCompleted: scene.isCompleted
                                )
                            }
                        }
                    }
                }
                .padding(.horizontal, 28)
                .padding(.top, 12)
                .padding(.bottom, 40)
            } else if let world = selectedWorld, !world.isUnlocked {
                lockedWorldView
            } else {
                EmptyView()
            }
        }
    }

    private func sceneNode(_ scene: KodaScene, index: Int, themeColor: Color) -> some View {
        NavigationLink(value: scene) {
            HStack(spacing: 14) {
                // Node circle
                ZStack {
                    if scene.isUnlocked {
                        Circle()
                            .fill(
                                scene.isCompleted
                                    ? themeColor.opacity(0.15)
                                    : themeColor.opacity(0.08)
                            )
                            .frame(width: 60, height: 60)
                            .overlay(
                                Circle()
                                    .stroke(themeColor.opacity(scene.isCompleted ? 0.6 : 0.25),
                                            lineWidth: scene.isCompleted ? 2.5 : 1.5)
                            )
                            .shadow(color: themeColor.opacity(0.1), radius: 6, y: 3)
                    } else {
                        Circle()
                            .fill(Color(.systemGray6))
                            .frame(width: 60, height: 60)
                            .overlay(
                                Circle().stroke(Color(.systemGray4), lineWidth: 1)
                            )
                    }

                    if scene.isUnlocked {
                        Image(systemName: sceneTypeIcon(scene))
                            .font(.title3)
                            .foregroundStyle(themeColor)
                    } else {
                        Image(systemName: "lock.fill")
                            .font(.callout)
                            .foregroundStyle(Color(.systemGray3))
                    }

                    // Checkmark badge
                    if scene.isCompleted {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 20))
                            .foregroundStyle(.green)
                            .background(Circle().fill(.white).frame(width: 16, height: 16))
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                            .frame(width: 60, height: 60)
                    }
                }

                // Label
                VStack(alignment: .leading, spacing: 4) {
                    Text(scene.name)
                        .font(.subheadline.bold())
                        .foregroundStyle(scene.isUnlocked ? .primary : .secondary)
                        .lineLimit(1)
                    if scene.isUnlocked {
                        HStack(spacing: 6) {
                            StarRating(stars: scene.stars, size: 11)
                            Text("\(scene.totalWords) words")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    } else {
                        Text("Complete previous scene")
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                    }
                }
            }
            .padding(.vertical, 4)
        }
        .buttonStyle(.plain)
        .disabled(!scene.isUnlocked)
    }

    private var lockedWorldView: some View {
        VStack(spacing: 16) {
            Spacer(minLength: 60)
            Image(systemName: "lock.fill")
                .font(.system(size: 40))
                .foregroundStyle(.secondary)
            Text("Complete the previous world to unlock")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Spacer()
        }
        .frame(maxWidth: .infinity)
    }

    private func nodeAlignment(for index: Int) -> Alignment {
        switch index % 3 {
        case 0:  return .leading
        case 1:  return .center
        default: return .trailing
        }
    }

    private func sceneTypeIcon(_ scene: KodaScene) -> String {
        switch scene.sceneType {
        case .standard:           return "photo"
        case .slang:              return "bubble.left.and.bubble.right"
        case .nameMatch:          return "person.2"
        case .logoMatch:          return "car"
        case .abstractDefinition: return "leaf"
        }
    }

    // MARK: - Theme color lookup

    private func themeColor(for scene: KodaScene) -> Color {
        for world in worlds {
            if world.scenes.contains(where: { $0.id == scene.id }) {
                return WorldTheme.color(for: world.order)
            }
        }
        return .orange
    }

    private func worldName(for scene: KodaScene) -> String {
        for world in worlds {
            if world.scenes.contains(where: { $0.id == scene.id }) {
                return world.name
            }
        }
        return ""
    }

    // MARK: - World icons

    private func worldIcon(for order: Int) -> String {
        switch order {
        case 1:  return "fork.knife"
        case 2:  return "bubble.left.and.bubble.right"
        case 3:  return "house"
        case 4:  return "leaf"
        case 5:  return "film"
        case 6:  return "sportscourt"
        case 7:  return "hand.wave"
        case 8:  return "car"
        case 9:  return "camera"
        case 10: return "laptopcomputer"
        default: return "square.grid.2x2"
        }
    }

    // MARK: - Seed worlds

    private func seedWorlds() {
        for spec in SceneCatalog.worlds {
            let world = World(
                name: spec.name,
                emoji: spec.emoji,
                themeDescription: spec.description,
                order: spec.order,
                isUnlocked: spec.order == 1
            )
            for sceneSpec in spec.scenes {
                let scene = KodaScene(
                    name: sceneSpec.name,
                    sceneDescription: sceneSpec.description,
                    order: sceneSpec.order,
                    sceneType: sceneSpec.type,
                    isUnlocked: sceneSpec.order == 1 && spec.order == 1
                )
                for day in 1...max(1, sceneSpec.dayCount) {
                    scene.units.append(LearningUnit(order: day, dayLabel: "Day \(day)"))
                }
                world.scenes.append(scene)
            }
            modelContext.insert(world)
        }
        try? modelContext.save()
    }
}

// MARK: - Path connector

private struct PathConnector: View {
    let color: Color
    let fromCompleted: Bool

    var body: some View {
        VStack(spacing: 4) {
            ForEach(0..<3, id: \.self) { _ in
                Circle()
                    .fill(fromCompleted ? color.opacity(0.5) : color.opacity(0.15))
                    .frame(width: fromCompleted ? 5 : 4, height: fromCompleted ? 5 : 4)
            }
        }
        .frame(height: 28)
    }
}

// MARK: - World theme colours

enum WorldTheme {
    static func color(for order: Int) -> Color {
        switch order {
        case 1:  return .orange
        case 2:  return .blue
        case 3:  return .green
        case 4:  return .brown
        case 5:  return .purple
        case 6:  return .pink
        case 7:  return .teal
        case 8:  return .yellow
        case 9:  return Color(red: 0.5, green: 0.7, blue: 0.9)
        case 10: return .gray
        case 11: return Color(red: 0.6, green: 0.4, blue: 0.8)
        case 12: return .indigo
        default: return .orange
        }
    }
}
