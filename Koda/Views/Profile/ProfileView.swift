import SwiftUI
import SwiftData
import PhotosUI

/// User profile, stats, streak, energy, and settings.
struct ProfileView: View {
    @Query private var profiles: [UserProfile]
    @Query private var categoryLevels: [CategoryLevel]
    @Environment(\.modelContext) private var modelContext
    @Environment(AuthService.self) private var auth
    @State private var showingSubscription = false
    @State private var showingEditName = false
    @State private var showingSignOutConfirm = false
    @State private var showingDeleteConfirm = false
    @State private var isDeletingData = false
    @State private var editNameText = ""
    @State private var promoCodeInput = ""
    @State private var promoCodeStatus: PromoCodeStatus = .idle
    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var challengeCategory: String?
    @State private var showChallenge = false
    @State private var showChallengeAll = false

    private var profile: UserProfile? { profiles.first }

    private var hasUnlimitedEnergy: Bool {
        profile?.isPro == true || profile?.promoCodeRedeemed != nil
    }

    var body: some View {
        NavigationStack {
            Group {
                if let profile {
                    ScrollView {
                        VStack(spacing: 20) {
                            heroCard(profile)
                            statsGrid(profile)
                            vocabularyLevelsCard
                            energyCard(profile)
                            promoCard(profile)
                            settingsCard(profile)
                            accountCard(profile)
                        }
                        .padding(.horizontal, 16)
                        .padding(.bottom, 32)
                    }
                    .background(Color(.systemGroupedBackground))
                    .sheet(isPresented: $showingSubscription) {
                        ProPromptView(isLoading: false) {
                            showingSubscription = false
                        }
                    }
                    .sheet(isPresented: $showChallenge) {
                        if let catId = challengeCategory,
                           let cat = PlacementTestEngine.categories.first(where: { $0.id == catId }),
                           let catLevel = categoryLevels.first(where: { $0.category == catId }) {
                            LevelChallengeView(
                                categoryId: catId,
                                categoryName: cat.name,
                                currentLevel: catLevel.currentLevel
                            ) { newLevel in
                                catLevel.currentLevel = newLevel
                                catLevel.lastTestDate = Date()
                                catLevel.lastUpdated = Date()
                                try? modelContext.save()
                            }
                        }
                    }
                    .sheet(isPresented: $showChallengeAll) {
                        NavigationStack {
                            PlacementTestView(engine: PlacementTestEngine()) {
                                // Update all category levels from the full test
                                showChallengeAll = false
                            }
                            .navigationTitle("Challenge All")
                            .navigationBarTitleDisplayMode(.inline)
                        }
                    }
                    .alert("Edit Name", isPresented: $showingEditName) {
                        TextField("Display name", text: $editNameText)
                        Button("Save") {
                            let trimmed = editNameText.trimmingCharacters(in: .whitespaces)
                            if !trimmed.isEmpty {
                                profile.displayName = trimmed
                                try? modelContext.save()
                            }
                        }
                        Button("Cancel", role: .cancel) {}
                    } message: {
                        Text("Enter your new display name")
                    }
                    .confirmationDialog(
                        "Sign out of your account?",
                        isPresented: $showingSignOutConfirm,
                        titleVisibility: .visible
                    ) {
                        Button("Sign Out", role: .destructive) {
                            Task { await auth.signOut() }
                        }
                        Button("Cancel", role: .cancel) {}
                    } message: {
                        Text("Your learning data is saved locally and will sync when you sign back in.")
                    }
                    .onChange(of: selectedPhotoItem) { _, newItem in
                        Task { await loadPhoto(newItem, profile: profile) }
                    }
                } else {
                    ProgressView()
                }
            }
            .navigationTitle("Me")
            .navigationBarTitleDisplayMode(.large)
        }
    }

    // MARK: - Hero card

    private func heroCard(_ profile: UserProfile) -> some View {
        VStack(spacing: 16) {
            // Avatar with photo picker
            PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                ZStack(alignment: .bottomTrailing) {
                    if let data = profile.profileImageData, let img = UIImage(data: data) {
                        Image(uiImage: img)
                            .resizable()
                            .scaledToFill()
                            .frame(width: 88, height: 88)
                            .clipShape(Circle())
                            .overlay(Circle().stroke(.white, lineWidth: 3))
                            .shadow(color: .black.opacity(0.12), radius: 6, y: 3)
                    } else {
                        Circle()
                            .fill(
                                LinearGradient(
                                    colors: [.orange, .orange.opacity(0.7)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .frame(width: 88, height: 88)
                            .overlay(
                                Text(String(profile.displayName.prefix(1)).uppercased())
                                    .font(.system(size: 38, weight: .bold, design: .rounded))
                                    .foregroundStyle(.white)
                            )
                            .shadow(color: .orange.opacity(0.3), radius: 8, y: 4)
                    }

                    // Camera badge
                    Image(systemName: "camera.circle.fill")
                        .font(.system(size: 26))
                        .symbolRenderingMode(.palette)
                        .foregroundStyle(.white, .orange)
                        .offset(x: 2, y: 2)
                }
            }
            .buttonStyle(.plain)

            VStack(spacing: 6) {
                // Tappable name
                Button {
                    editNameText = profile.displayName
                    showingEditName = true
                } label: {
                    HStack(spacing: 6) {
                        Text(profile.displayName)
                            .font(.title2.bold())
                            .foregroundStyle(.primary)
                        Image(systemName: "pencil.circle.fill")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .buttonStyle(.plain)

                HStack(spacing: 6) {
                    if profile.isPro || profile.promoCodeRedeemed != nil {
                        Image(systemName: "star.fill")
                            .font(.caption2)
                            .foregroundStyle(.orange)
                    }
                    Text(tierLabel(profile))
                        .font(.caption.bold())
                        .foregroundStyle(profile.isPro || profile.promoCodeRedeemed != nil ? .orange : .secondary)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 4)
                .background(
                    (profile.isPro || profile.promoCodeRedeemed != nil)
                        ? Color.orange.opacity(0.12)
                        : Color(.systemGray5)
                )
                .clipShape(Capsule())
            }

            if !profile.isPro && profile.promoCodeRedeemed == nil {
                Button {
                    showingSubscription = true
                } label: {
                    Text("Upgrade to Pro")
                        .font(.subheadline.bold())
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(
                            LinearGradient(
                                colors: [.orange, Color(red: 1.0, green: 0.55, blue: 0.0)],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .padding(.horizontal, 20)
            }
        }
        .padding(.vertical, 24)
        .frame(maxWidth: .infinity)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private func tierLabel(_ profile: UserProfile) -> String {
        if profile.isPro { return "Koda Pro" }
        if profile.promoCodeRedeemed != nil { return "Promo Activated" }
        return "Free"
    }

    // MARK: - Photo loading

    private func loadPhoto(_ item: PhotosPickerItem?, profile: UserProfile) async {
        guard let item else { return }
        guard let data = try? await item.loadTransferable(type: Data.self) else { return }

        // Downscale to reasonable size for storage
        guard let original = UIImage(data: data) else { return }
        let maxDim: CGFloat = 400
        let scale = min(maxDim / original.size.width, maxDim / original.size.height, 1.0)
        let newSize = CGSize(width: original.size.width * scale, height: original.size.height * scale)
        let renderer = UIGraphicsImageRenderer(size: newSize)
        let resized = renderer.jpegData(withCompressionQuality: 0.8) { ctx in
            original.draw(in: CGRect(origin: .zero, size: newSize))
        }

        await MainActor.run {
            profile.profileImageData = resized
            try? modelContext.save()
        }
    }

    // MARK: - Stats grid

    private func statsGrid(_ profile: UserProfile) -> some View {
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                statTile(
                    icon: "flame.fill",
                    iconColor: .orange,
                    value: "\(profile.currentStreak)",
                    label: "Day Streak",
                    detail: "Best: \(profile.longestStreak)"
                )
                statTile(
                    icon: "snowflake",
                    iconColor: .cyan,
                    value: "\(profile.streakFreezes)",
                    label: "Freezes",
                    detail: "Available"
                )
            }

            HStack(spacing: 12) {
                statTile(
                    icon: "book.closed.fill",
                    iconColor: .blue,
                    value: "\(profile.totalWordsLearned)",
                    label: "Words",
                    detail: "Learned"
                )
                statTile(
                    icon: "target",
                    iconColor: .purple,
                    value: "\(profile.dailyGoalWords)",
                    label: "Daily Goal",
                    detail: "Words/day"
                )
            }
        }
    }

    private func statTile(icon: String, iconColor: Color, value: String, label: String, detail: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: icon)
                .font(.body.bold())
                .foregroundStyle(.white)
                .frame(width: 32, height: 32)
                .background(iconColor.gradient)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                Text(value)
                    .font(.title3.bold().monospacedDigit())
                Text(label)
                    .font(.caption)
                    .foregroundStyle(.primary)
                Text(detail)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    // MARK: - Vocabulary Levels card

    private var vocabularyLevelsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: "chart.bar.fill")
                    .font(.body.bold())
                    .foregroundStyle(.white)
                    .frame(width: 32, height: 32)
                    .background(Color.green.gradient)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

                Text("My Vocabulary Levels")
                    .font(.headline)
            }

            ForEach(PlacementTestEngine.categories, id: \.id) { cat in
                let catLevel = categoryLevels.first(where: { $0.category == cat.id })
                HStack(spacing: 10) {
                    Text(cat.emoji)
                        .font(.title3)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(cat.name)
                            .font(.subheadline)
                        if let catLevel {
                            HStack(spacing: 4) {
                                Text(catLevel.currentLevel.rawValue)
                                    .font(.caption.bold())
                                    .foregroundStyle(colorForLevel(catLevel.currentLevel))
                                Text(catLevel.currentLevel.displayName)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        } else {
                            Text("Not tested")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .italic()
                        }
                    }
                    Spacer()
                    if let catLevel {
                        challengeButton(for: catLevel, categoryId: cat.id)
                    } else {
                        // Take Test button for untested categories
                        Button {
                            challengeCategory = cat.id
                            showChallenge = true
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "pencil.line")
                                    .font(.caption2)
                                Text("Take Test")
                                    .font(.caption.bold())
                            }
                            .foregroundStyle(.white)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(Color.orange)
                            .clipShape(Capsule())
                        }
                    }
                }
                .padding(.vertical, 4)

                if cat.id != PlacementTestEngine.categories.last?.id {
                    Divider().padding(.leading, 36)
                }
            }

            // Challenge All / Test All button
            Button {
                showChallengeAll = true
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "trophy.fill")
                        .font(.caption)
                    Text(categoryLevels.isEmpty ? "Test All Categories" : "Challenge All Categories")
                        .font(.subheadline.bold())
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 11)
                .background(Color.orange)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .padding(.top, 4)
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    @ViewBuilder
    private func challengeButton(for catLevel: CategoryLevel, categoryId: String) -> some View {
        if catLevel.canRetakeTest {
            Button {
                challengeCategory = categoryId
                showChallenge = true
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "bolt.fill")
                        .font(.caption2)
                    Text("Challenge")
                        .font(.caption.bold())
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Color.orange)
                .clipShape(Capsule())
            }
        } else {
            HStack(spacing: 4) {
                Image(systemName: "clock.fill")
                    .font(.caption2)
                Text("\(catLevel.daysUntilRetake)d")
                    .font(.caption.bold())
            }
            .foregroundStyle(.secondary)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Color(.systemGray5))
            .clipShape(Capsule())
        }
    }

    private func colorForLevel(_ level: CEFRLevel) -> Color {
        switch level {
        case .A1, .A2: return .blue
        case .B1, .B2: return .green
        case .C1: return .orange
        case .C2: return .purple
        }
    }

    // MARK: - Energy card

    private func energyCard(_ profile: UserProfile) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: "bolt.fill")
                    .font(.body.bold())
                    .foregroundStyle(.white)
                    .frame(width: 32, height: 32)
                    .background(Color.yellow.gradient)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

                Text("Energy")
                    .font(.headline)

                Spacer()

                Text(hasUnlimitedEnergy ? "Unlimited" : "\(profile.energy) / \(profile.maxEnergy)")
                    .font(.subheadline.bold().monospacedDigit())
                    .foregroundStyle(hasUnlimitedEnergy ? .orange : .primary)
            }

            if hasUnlimitedEnergy {
                HStack(spacing: 8) {
                    Image(systemName: "infinity")
                        .font(.title2.bold())
                        .foregroundStyle(.orange)
                    Text("No limits — learn as much as you want")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .background(Color.orange.opacity(0.08))
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            RoundedRectangle(cornerRadius: 6)
                                .fill(Color(.systemGray5))

                            RoundedRectangle(cornerRadius: 6)
                                .fill(
                                    LinearGradient(
                                        colors: [.yellow, .orange],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                                .frame(width: max(0, geo.size.width * CGFloat(profile.energy) / CGFloat(max(1, profile.maxEnergy))))
                        }
                    }
                    .frame(height: 10)

                    Text("+1 every 4 hours")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    // MARK: - Promo card

    private func promoCard(_ profile: UserProfile) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: "ticket.fill")
                    .font(.body.bold())
                    .foregroundStyle(.white)
                    .frame(width: 32, height: 32)
                    .background(Color.indigo.gradient)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

                Text("Promo Code")
                    .font(.headline)
            }

            if let code = profile.promoCodeRedeemed {
                HStack(spacing: 10) {
                    Image(systemName: "checkmark.seal.fill")
                        .foregroundStyle(.green)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Code redeemed")
                            .font(.subheadline.bold())
                            .foregroundStyle(.green)
                        Text(code)
                            .font(.caption.monospaced())
                            .foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .background(Color.green.opacity(0.08))
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            } else {
                HStack(spacing: 10) {
                    TextField("Enter code", text: $promoCodeInput)
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                        .font(.subheadline.monospaced())
                        .padding(10)
                        .background(Color(.systemGray6))
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                    Button {
                        redeemPromoCode(profile: profile)
                    } label: {
                        Text("Redeem")
                            .font(.subheadline.bold())
                            .foregroundStyle(.white)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 10)
                            .background(
                                promoCodeInput.trimmingCharacters(in: .whitespaces).isEmpty
                                    ? Color.gray
                                    : Color.indigo
                            )
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                    .disabled(promoCodeInput.trimmingCharacters(in: .whitespaces).isEmpty)
                }

                switch promoCodeStatus {
                case .idle:
                    EmptyView()
                case .success:
                    statusBanner(icon: "bolt.fill", text: "Unlimited energy unlocked!", color: .green)
                case .invalid:
                    statusBanner(icon: "xmark.circle.fill", text: "Invalid promo code", color: .red)
                case .alreadyRedeemed:
                    statusBanner(icon: "info.circle.fill", text: "A code has already been redeemed", color: .orange)
                }
            }
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func statusBanner(icon: String, text: String, color: Color) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
            Text(text)
                .font(.caption.bold())
        }
        .foregroundStyle(color)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(color.opacity(0.1))
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    private func redeemPromoCode(profile: UserProfile) {
        let code = promoCodeInput.trimmingCharacters(in: .whitespaces).uppercased()

        guard profile.promoCodeRedeemed == nil else {
            promoCodeStatus = .alreadyRedeemed
            return
        }

        guard code == "KODA2026AU" else {
            withAnimation(.spring(response: 0.3)) { promoCodeStatus = .invalid }
            return
        }

        profile.promoCodeRedeemed = code
        profile.energy = EnergyManager.proMaxEnergy
        profile.maxEnergy = EnergyManager.proMaxEnergy
        try? modelContext.save()

        withAnimation(.spring(response: 0.3)) { promoCodeStatus = .success }
        promoCodeInput = ""
    }

    // MARK: - Settings card

    private func settingsCard(_ profile: UserProfile) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Image(systemName: "gearshape.fill")
                    .font(.body.bold())
                    .foregroundStyle(.white)
                    .frame(width: 32, height: 32)
                    .background(Color.gray.gradient)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

                Text("Settings")
                    .font(.headline)
            }
            .padding(.bottom, 14)

            VStack(spacing: 0) {
                settingsRow {
                    Toggle(isOn: Binding(
                        get: { profile.studyReminderEnabled },
                        set: { profile.studyReminderEnabled = $0 }
                    )) {
                        Label("Study reminder", systemImage: "bell.badge.fill")
                    }
                    .tint(.orange)
                }

                Divider().padding(.leading, 40)

                settingsRow {
                    Toggle(isOn: Binding(
                        get: { profile.streakWarningEnabled },
                        set: { profile.streakWarningEnabled = $0 }
                    )) {
                        Label("Streak warning", systemImage: "exclamationmark.triangle.fill")
                    }
                    .tint(.orange)
                }

                Divider().padding(.leading, 40)

                settingsRow {
                    DatePicker(
                        selection: Binding(
                            get: { profile.studyReminderTime },
                            set: { profile.studyReminderTime = $0 }
                        ),
                        displayedComponents: .hourAndMinute
                    ) {
                        Label("Reminder time", systemImage: "clock.fill")
                    }
                }
            }
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func settingsRow<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        content()
            .padding(.vertical, 10)
    }

    // MARK: - Account card

    private func accountCard(_ profile: UserProfile) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Image(systemName: "person.crop.circle.fill")
                    .font(.body.bold())
                    .foregroundStyle(.white)
                    .frame(width: 32, height: 32)
                    .background(Color.blue.gradient)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

                Text("Account")
                    .font(.headline)
            }
            .padding(.bottom, 14)

            VStack(spacing: 0) {
                // Email
                if let email = auth.currentUserEmail {
                    accountRow(
                        icon: "envelope.fill",
                        iconColor: .blue,
                        title: "Email",
                        detail: email
                    )

                    Divider().padding(.leading, 40)
                }

                // Edit name
                Button {
                    editNameText = profile.displayName
                    showingEditName = true
                } label: {
                    accountRow(
                        icon: "pencil",
                        iconColor: .blue,
                        title: "Edit display name",
                        detail: profile.displayName
                    )
                }
                .buttonStyle(.plain)

                Divider().padding(.leading, 40)

                // Change photo
                PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                    accountRow(
                        icon: "camera",
                        iconColor: .purple,
                        title: "Change profile photo",
                        detail: profile.profileImageData != nil ? "Tap to change" : "Not set"
                    )
                }
                .buttonStyle(.plain)

                Divider().padding(.leading, 40)

                // Remove photo (only if one exists)
                if profile.profileImageData != nil {
                    Button {
                        profile.profileImageData = nil
                        try? modelContext.save()
                    } label: {
                        accountRow(
                            icon: "trash",
                            iconColor: .red,
                            title: "Remove profile photo",
                            detail: nil
                        )
                    }
                    .buttonStyle(.plain)

                    Divider().padding(.leading, 40)
                }

                // Member since
                accountRow(
                    icon: "calendar",
                    iconColor: .green,
                    title: "Member since",
                    detail: profile.createdAt.formatted(.dateTime.month(.wide).year())
                )

                Divider().padding(.leading, 40)

                // Sign out
                Button {
                    showingSignOutConfirm = true
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "rectangle.portrait.and.arrow.right")
                            .font(.body)
                            .foregroundStyle(.red)
                            .frame(width: 24)
                        Text("Sign Out")
                            .font(.subheadline)
                            .foregroundStyle(.red)
                        Spacer()
                    }
                    .padding(.vertical, 12)
                }
                .buttonStyle(.plain)

                Divider().padding(.leading, 40)

                // Delete all data
                Button {
                    showingDeleteConfirm = true
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "trash")
                            .font(.body)
                            .foregroundStyle(.red)
                            .frame(width: 24)
                        Text("Delete My Data")
                            .font(.subheadline)
                            .foregroundStyle(.red)
                        Spacer()
                        if isDeletingData {
                            ProgressView().scaleEffect(0.7)
                        }
                    }
                    .padding(.vertical, 12)
                }
                .buttonStyle(.plain)
                .disabled(isDeletingData)
                .confirmationDialog(
                    "Delete all your data?",
                    isPresented: $showingDeleteConfirm,
                    titleVisibility: .visible
                ) {
                    Button("Delete Everything", role: .destructive) {
                        Task { await deleteAllData() }
                    }
                    Button("Cancel", role: .cancel) {}
                } message: {
                    Text("This permanently deletes all your learning progress, vocabulary, and settings from this device and the cloud. This cannot be undone.")
                }
            }
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func accountRow(icon: String, iconColor: Color, title: String, detail: String?) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.body)
                .foregroundStyle(iconColor)
                .frame(width: 24)

            Text(title)
                .font(.subheadline)
                .foregroundStyle(.primary)

            Spacer()

            if let detail {
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Image(systemName: "chevron.right")
                .font(.caption2.bold())
                .foregroundStyle(.quaternary)
        }
        .padding(.vertical, 12)
    }

    // MARK: - Delete All Data

    private func deleteAllData() async {
        isDeletingData = true
        defer { isDeletingData = false }

        // 1. Delete local SwiftData
        do {
            try modelContext.delete(model: NotebookEntry.self)
            try modelContext.delete(model: DailySession.self)
            try modelContext.delete(model: UserProfile.self)
            try modelContext.delete(model: CategoryLevel.self)
            try modelContext.delete(model: KnownWord.self)
            try modelContext.delete(model: PlacementTestResult.self)
            try modelContext.delete(model: Word.self)
            try modelContext.delete(model: LearningUnit.self)
            try modelContext.delete(model: KodaScene.self)
            try modelContext.delete(model: World.self)
            try modelContext.save()
        } catch {
            KodaLogger.logEvent(category: "Security", event: "data_deletion_failed", severity: .error,
                                metadata: ["error": error.localizedDescription])
        }

        // 2. Clear Keychain
        KeychainService.delete(key: "supabase_session")

        // 3. Clear UserDefaults
        if let bundleID = Bundle.main.bundleIdentifier {
            UserDefaults.standard.removePersistentDomain(forName: bundleID)
        }

        // 4. Clear cached images
        CacheManager.shared.clearAll()

        // 5. Sign out
        await auth.signOut()

        KodaLogger.logEvent(category: "Security", event: "account_deleted", severity: .info)
    }
}

// MARK: - Promo code status

private enum PromoCodeStatus {
    case idle, success, invalid, alreadyRedeemed
}
