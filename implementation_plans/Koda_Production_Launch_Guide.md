# Koda — Production Launch & Subscription Implementation Guide

## For Claude Code: Complete instructions for productionising Koda

---

## Table of Contents

1. [Production Cost Model & Budget](#1-production-cost-model)
2. [Subscription Implementation (StoreKit 2)](#2-subscription-implementation)
3. [API Cost Control System](#3-api-cost-control)
4. [Legal Requirements](#4-legal-requirements)
5. [Privacy Policy](#5-privacy-policy)
6. [Terms of Service](#6-terms-of-service)
7. [App Store Connect Setup](#7-app-store-connect)
8. [Supabase Production Setup](#8-supabase-production)
9. [Pre-Launch Checklist](#9-pre-launch-checklist)
10. [Claude Code Implementation Instructions](#10-claude-code-instructions)

---

## 1. Production Cost Model & Budget {#1-production-cost-model}

### Fixed monthly costs (regardless of user count)

| Expense | Cost/month | Cost/year | Notes |
|---------|-----------|-----------|-------|
| Apple Developer Program | $8.25 | $99 | Required for App Store |
| Supabase Pro | $25 | $300 | 8GB DB, 100GB storage, 500K auth |
| OpenAI API (gpt-4.1-nano) | Variable | Variable | See per-user below |
| Gemini API (images) | Variable | Variable | See per-user below |
| Domain for legal pages | $1 | $12 | kodaapp.com or similar |
| **Total fixed** | **~$34.25** | **~$411** | |

### Variable costs per active user per month (with caching)

| Service | Per-user/month | Calculation |
|---------|---------------|-------------|
| OpenAI gpt-4.1-nano (text) | $0.05 | ~50 unique calls × ~3K tokens avg × $0.40/M output |
| Gemini images (after caching) | $0.01 | Most images cached; ~1 unique image/month/user |
| Scene Describe AI reviews | $0.05 | ~50 reviews/month × ~3K tokens × $0.40/M output |
| Supabase bandwidth | $0.005 | Negligible at small scale |
| **Total per active user** | **~$0.12** | With aggressive caching |

### Revenue model

| Tier | Price | Apple cut (15% small biz) | Net revenue |
|------|-------|--------------------------|-------------|
| Koda Pro Monthly | $4.99/month | $0.75 | **$4.24/month** |
| Koda Pro Annual | $34.99/year ($2.92/month) | $5.25 | **$29.74/year ($2.48/month)** |

### Profitability thresholds

| Active users | Pro subscribers (5%) | Monthly revenue (net) | Monthly cost (fixed + variable) | Profit/Loss |
|-------------|---------------------|----------------------|-------------------------------|-------------|
| 50 | 3 | $12.72 | $34.25 + $6 = $40.25 | **-$27.53** |
| 100 | 5 | $21.20 | $34.25 + $12 = $46.25 | **-$25.05** |
| 300 | 15 | $63.60 | $34.25 + $36 = $70.25 | **-$6.65** |
| 400 | 20 | $84.80 | $34.25 + $48 = $82.25 | **+$2.55** |
| 500 | 25 | $106.00 | $34.25 + $60 = $94.25 | **+$11.75** |
| 1000 | 50 | $212.00 | $34.25 + $120 = $154.25 | **+$57.75** |

**Breakeven: ~400 active users with 5% conversion rate.**

Before reaching 400 users, expect to subsidise the app out of pocket. Maximum monthly loss at early stage: ~$40/month (very manageable as a personal investment).

### Cost reduction levers (ordered by impact)

1. **Cache scene content globally** — Generate each scene's word list once, store in Supabase, serve to ALL users. Cost savings: ~80% reduction in text API calls.
2. **Pre-generate all scene images** — Batch generate 250 images ($5 one-time), store in Supabase Storage. Cost savings: images become $0/month.
3. **Use OpenAI Batch API** — For non-urgent content generation (next day's content), use batch processing at 50% discount.
4. **Rate-limit free users more tightly** — Free users generate less API cost by design.
5. **Monthly budget hard cap** — Automatically disable content generation if monthly API spend exceeds $100. Serve cached content only.

---

## 2. Subscription Implementation (StoreKit 2) {#2-subscription-implementation}

### 2.1 App Store Connect: Product Configuration

Before writing any code, configure these products in App Store Connect:

```
Subscription Group: "Koda Pro"
Group Display Name: "Koda Pro Subscription"

Product 1: Monthly
  - Product ID: com.kodaapp.pro.monthly
  - Reference Name: Koda Pro Monthly
  - Duration: 1 Month
  - Price: $4.99 (Tier 5)
  - Introductory Offer: 7-day free trial
  
Product 2: Annual
  - Product ID: com.kodaapp.pro.annual
  - Reference Name: Koda Pro Annual  
  - Duration: 1 Year
  - Price: $34.99 (Tier 35)
  - Introductory Offer: 7-day free trial
  - Highlight: "Save 42%" badge
```

### 2.2 SubscriptionManager.swift

```swift
import StoreKit
import SwiftUI

@Observable
final class SubscriptionManager {
    
    // MARK: - State
    
    var products: [Product] = []
    var purchasedProductIDs: Set<String> = []
    var isProSubscriber: Bool = false
    var subscriptionStatus: Product.SubscriptionInfo.Status?
    var isLoading: Bool = false
    var errorMessage: String?
    
    // MARK: - Product IDs
    
    static let monthlyProductID = "com.kodaapp.pro.monthly"
    static let annualProductID = "com.kodaapp.pro.annual"
    static let allProductIDs: Set<String> = [monthlyProductID, annualProductID]
    
    private var transactionListener: Task<Void, Error>?
    
    init() {
        // Start listening for transactions immediately
        transactionListener = listenForTransactions()
        
        // Check current entitlements on launch
        Task {
            await updateSubscriptionStatus()
        }
    }
    
    deinit {
        transactionListener?.cancel()
    }
    
    // MARK: - Fetch Products
    
    /// Load subscription products from App Store
    func loadProducts() async {
        isLoading = true
        errorMessage = nil
        
        do {
            products = try await Product.products(for: Self.allProductIDs)
                .sorted { $0.price < $1.price } // Monthly first, then annual
            isLoading = false
        } catch {
            errorMessage = "Failed to load subscription options."
            isLoading = false
        }
    }
    
    // MARK: - Purchase
    
    /// Purchase a subscription product
    func purchase(_ product: Product) async throws -> StoreKit.Transaction? {
        isLoading = true
        errorMessage = nil
        
        do {
            let result = try await product.purchase()
            
            switch result {
            case .success(let verification):
                let transaction = try checkVerified(verification)
                await transaction.finish()
                await updateSubscriptionStatus()
                isLoading = false
                return transaction
                
            case .userCancelled:
                isLoading = false
                return nil
                
            case .pending:
                isLoading = false
                errorMessage = "Purchase is pending approval."
                return nil
                
            @unknown default:
                isLoading = false
                return nil
            }
        } catch {
            isLoading = false
            errorMessage = "Purchase failed: \(error.localizedDescription)"
            throw error
        }
    }
    
    // MARK: - Restore Purchases (REQUIRED by Apple)
    
    func restorePurchases() async {
        isLoading = true
        try? await AppStore.sync()
        await updateSubscriptionStatus()
        isLoading = false
    }
    
    // MARK: - Check Subscription Status
    
    func updateSubscriptionStatus() async {
        var hasActiveSubscription = false
        
        for await result in Transaction.currentEntitlements {
            if let transaction = try? checkVerified(result) {
                if Self.allProductIDs.contains(transaction.productID) {
                    hasActiveSubscription = true
                }
            }
        }
        
        isProSubscriber = hasActiveSubscription
    }
    
    // MARK: - Transaction Listener
    
    /// Listen for transaction updates (renewals, refunds, etc.)
    private func listenForTransactions() -> Task<Void, Error> {
        Task.detached {
            for await result in Transaction.updates {
                if let transaction = try? self.checkVerified(result) {
                    await transaction.finish()
                    await self.updateSubscriptionStatus()
                }
            }
        }
    }
    
    // MARK: - Helpers
    
    private func checkVerified<T>(_ result: VerificationResult<T>) throws -> T {
        switch result {
        case .unverified:
            throw SubscriptionError.verificationFailed
        case .verified(let safe):
            return safe
        }
    }
    
    // MARK: - Formatted Prices (for UI)
    
    var monthlyPrice: String {
        products.first { $0.id == Self.monthlyProductID }?.displayPrice ?? "$4.99"
    }
    
    var annualPrice: String {
        products.first { $0.id == Self.annualProductID }?.displayPrice ?? "$34.99"
    }
    
    var annualMonthlyEquivalent: String {
        guard let annual = products.first(where: { $0.id == Self.annualProductID }) else {
            return "$2.92"
        }
        let monthly = annual.price / 12
        return monthly.formatted(.currency(code: annual.priceFormatStyle.currencyCode ?? "USD"))
    }
    
    enum SubscriptionError: LocalizedError {
        case verificationFailed
        
        var errorDescription: String? {
            "Purchase verification failed. Please try again."
        }
    }
}
```

### 2.3 PaywallView.swift

Apple requires clear, transparent pricing. The paywall must show:
- Price per billing period
- Free trial duration (if any)
- That payment is charged to Apple ID
- Link to Terms of Service
- Link to Privacy Policy
- Restore Purchases button

```swift
import SwiftUI
import StoreKit

struct PaywallView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var subscriptionManager: SubscriptionManager
    @State private var selectedProduct: Product?
    
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    
                    // Hero section
                    VStack(spacing: 8) {
                        Image(systemName: "star.circle.fill")
                            .font(.system(size: 60))
                            .foregroundStyle(.orange)
                        
                        Text("Unlock Koda Pro")
                            .font(.title.bold())
                        
                        Text("Learn faster with unlimited access")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.top, 20)
                    
                    // Features list
                    VStack(alignment: .leading, spacing: 12) {
                        FeatureRow(icon: "infinity", text: "Unlimited energy — learn as much as you want")
                        FeatureRow(icon: "mic.fill", text: "Unlimited AI voice reviews")
                        FeatureRow(icon: "globe", text: "All 12 worlds & 100+ scenes")
                        FeatureRow(icon: "arrow.down.circle", text: "Offline mode")
                        FeatureRow(icon: "nosign", text: "No ads")
                        FeatureRow(icon: "chart.bar", text: "Detailed progress analytics")
                    }
                    .padding()
                    .background(Color(.systemGray6))
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                    
                    // Subscription options
                    VStack(spacing: 12) {
                        ForEach(subscriptionManager.products) { product in
                            SubscriptionOptionCard(
                                product: product,
                                isSelected: selectedProduct?.id == product.id,
                                isAnnual: product.id == SubscriptionManager.annualProductID,
                                onSelect: { selectedProduct = product }
                            )
                        }
                    }
                    
                    // Purchase button
                    Button {
                        Task {
                            guard let product = selectedProduct else { return }
                            try? await subscriptionManager.purchase(product)
                            if subscriptionManager.isProSubscriber {
                                dismiss()
                            }
                        }
                    } label: {
                        Text("Start 7-Day Free Trial")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding()
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(selectedProduct == nil || subscriptionManager.isLoading)
                    
                    // REQUIRED: Legal text (Apple will reject without this)
                    VStack(spacing: 8) {
                        Text("After the free trial, your subscription will automatically renew at \(selectedProduct?.displayPrice ?? "$4.99") per \(selectedProduct?.id == SubscriptionManager.annualProductID ? "year" : "month") unless cancelled at least 24 hours before the end of the current period. Payment will be charged to your Apple ID account. You can manage and cancel your subscriptions by going to your Account Settings on the App Store after purchase.")
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                            .multilineTextAlignment(.center)
                        
                        HStack(spacing: 16) {
                            Link("Terms of Service", destination: URL(string: "https://kodaapp.com/terms")!)
                                .font(.caption2)
                            
                            Link("Privacy Policy", destination: URL(string: "https://kodaapp.com/privacy")!)
                                .font(.caption2)
                        }
                        
                        // REQUIRED: Restore purchases button
                        Button("Restore Purchases") {
                            Task { await subscriptionManager.restorePurchases() }
                        }
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    }
                    .padding(.top, 8)
                }
                .padding()
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Close") { dismiss() }
                }
            }
        }
        .task {
            await subscriptionManager.loadProducts()
            // Default to annual (better value, higher LTV)
            selectedProduct = subscriptionManager.products.first {
                $0.id == SubscriptionManager.annualProductID
            }
        }
    }
}

struct FeatureRow: View {
    let icon: String
    let text: String
    
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .foregroundStyle(.orange)
                .frame(width: 24)
            Text(text)
                .font(.subheadline)
        }
    }
}

struct SubscriptionOptionCard: View {
    let product: Product
    let isSelected: Bool
    let isAnnual: Bool
    let onSelect: () -> Void
    
    var body: some View {
        Button(action: onSelect) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(isAnnual ? "Annual" : "Monthly")
                            .font(.headline)
                        if isAnnual {
                            Text("Save 42%")
                                .font(.caption.bold())
                                .padding(.horizontal, 8)
                                .padding(.vertical, 2)
                                .background(.orange.opacity(0.2))
                                .foregroundStyle(.orange)
                                .clipShape(Capsule())
                        }
                    }
                    if isAnnual {
                        Text("\(product.displayPrice)/year")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
                Text(isAnnual ? "\(product.price / 12, format: .currency(code: "AUD"))/mo" : product.displayPrice + "/mo")
                    .font(.headline)
            }
            .padding()
            .background(isSelected ? Color.orange.opacity(0.1) : Color(.systemGray6))
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .strokeBorder(isSelected ? Color.orange : Color.clear, lineWidth: 2)
            )
        }
        .buttonStyle(.plain)
    }
}
```

### 2.4 StoreKit Testing Configuration

Create a `Koda.storekit` file in Xcode for local testing:

```json
{
  "identifier": "Koda Subscriptions",
  "type": "Configuration",
  "version": 3,
  "subscriptionGroups": [
    {
      "id": "koda_pro_group",
      "localizations": [{ "locale": "en_US", "displayName": "Koda Pro" }],
      "subscriptions": [
        {
          "id": "com.kodaapp.pro.monthly",
          "referenceName": "Koda Pro Monthly",
          "subscriptionPeriod": "P1M",
          "introductoryOffers": [
            { "paymentMode": "free", "subscriptionPeriod": "P1W" }
          ],
          "localizations": [
            { "locale": "en_US", "displayName": "Monthly", "price": 4.99 }
          ]
        },
        {
          "id": "com.kodaapp.pro.annual",
          "referenceName": "Koda Pro Annual",
          "subscriptionPeriod": "P1Y",
          "introductoryOffers": [
            { "paymentMode": "free", "subscriptionPeriod": "P1W" }
          ],
          "localizations": [
            { "locale": "en_US", "displayName": "Annual", "price": 34.99 }
          ]
        }
      ]
    }
  ]
}
```

---

## 3. API Cost Control System {#3-api-cost-control}

### 3.1 CostControlManager.swift

This is the central cost enforcement system. It tracks spending, enforces per-user and global limits, and prevents runaway costs.

```swift
import Foundation
import SwiftData

@Observable
final class CostControlManager {
    
    // MARK: - Budget Configuration
    
    struct BudgetConfig {
        // Per-user limits
        static let freeUserDailyAPICalls = 15          // Enough for 1 session
        static let proUserDailyAPICalls = 50            // Generous for power users
        static let freeUserDailyAIReviews = 3
        static let proUserDailyAIReviews = 20           // Generous cap (not truly unlimited to control cost)
        static let freeUserDailyImages = 1              // Most served from cache
        static let proUserDailyImages = 5
        
        // Global limits (protect YOUR budget)
        static let globalDailyAPICalls = 10_000          // Kill switch
        static let globalDailyImages = 1_000             // Kill switch
        static let monthlyBudgetSoftCap: Decimal = 80    // Alert you
        static let monthlyBudgetHardCap: Decimal = 120   // Stop new API calls
        
        // Cost tracking (approximate, per call)
        static let costPerTextCall: Decimal = 0.001      // gpt-4.1-nano average
        static let costPerImageCall: Decimal = 0.039     // Gemini Flash 1024px
        static let costPerAIReview: Decimal = 0.001      // gpt-4.1-nano for review
    }
    
    // MARK: - State
    
    private(set) var dailyTextCalls: Int = 0
    private(set) var dailyImageCalls: Int = 0
    private(set) var dailyAIReviews: Int = 0
    private(set) var estimatedMonthlySpend: Decimal = 0
    private(set) var lastResetDate: Date = .now
    
    var isBudgetExceeded: Bool {
        estimatedMonthlySpend >= BudgetConfig.monthlyBudgetHardCap
    }
    
    var budgetWarning: Bool {
        estimatedMonthlySpend >= BudgetConfig.monthlyBudgetSoftCap
    }
    
    // MARK: - Permission Checks
    
    func canMakeTextCall(isProUser: Bool) -> Bool {
        resetIfNewDay()
        guard !isBudgetExceeded else { return false }
        let limit = isProUser ? BudgetConfig.proUserDailyAPICalls : BudgetConfig.freeUserDailyAPICalls
        return dailyTextCalls < limit
    }
    
    func canMakeImageCall(isProUser: Bool) -> Bool {
        resetIfNewDay()
        guard !isBudgetExceeded else { return false }
        let limit = isProUser ? BudgetConfig.proUserDailyImages : BudgetConfig.freeUserDailyImages
        return dailyImageCalls < limit
    }
    
    func canMakeAIReview(isProUser: Bool) -> Bool {
        resetIfNewDay()
        guard !isBudgetExceeded else { return false }
        let limit = isProUser ? BudgetConfig.proUserDailyAIReviews : BudgetConfig.freeUserDailyAIReviews
        return dailyAIReviews < limit
    }
    
    func remainingTextCalls(isProUser: Bool) -> Int {
        resetIfNewDay()
        let limit = isProUser ? BudgetConfig.proUserDailyAPICalls : BudgetConfig.freeUserDailyAPICalls
        return max(0, limit - dailyTextCalls)
    }
    
    func remainingAIReviews(isProUser: Bool) -> Int {
        resetIfNewDay()
        let limit = isProUser ? BudgetConfig.proUserDailyAIReviews : BudgetConfig.freeUserDailyAIReviews
        return max(0, limit - dailyAIReviews)
    }
    
    // MARK: - Record Usage
    
    func recordTextCall() {
        resetIfNewDay()
        dailyTextCalls += 1
        estimatedMonthlySpend += BudgetConfig.costPerTextCall
        persistState()
    }
    
    func recordImageCall() {
        resetIfNewDay()
        dailyImageCalls += 1
        estimatedMonthlySpend += BudgetConfig.costPerImageCall
        persistState()
    }
    
    func recordAIReview() {
        resetIfNewDay()
        dailyAIReviews += 1
        estimatedMonthlySpend += BudgetConfig.costPerAIReview
        persistState()
    }
    
    // MARK: - Error Messages
    
    func rateLimitMessage(for action: String, isProUser: Bool) -> String {
        if isBudgetExceeded {
            return "Koda is experiencing high demand. New content will be available soon. In the meantime, review your Notebook — it works offline!"
        }
        if !isProUser {
            return "You've reached today's free limit for \(action). Upgrade to Koda Pro for more, or come back tomorrow!"
        }
        return "You've reached today's limit for \(action). Come back tomorrow for more!"
    }
    
    // MARK: - Private
    
    private func resetIfNewDay() {
        let today = Calendar.current.startOfDay(for: .now)
        if lastResetDate < today {
            dailyTextCalls = 0
            dailyImageCalls = 0
            dailyAIReviews = 0
            lastResetDate = today
            
            // Reset monthly spend on the 1st
            let day = Calendar.current.component(.day, from: .now)
            if day == 1 {
                estimatedMonthlySpend = 0
            }
            
            persistState()
        }
    }
    
    private func persistState() {
        // Save to UserDefaults for persistence across app launches
        UserDefaults.standard.set(dailyTextCalls, forKey: "koda_daily_text_calls")
        UserDefaults.standard.set(dailyImageCalls, forKey: "koda_daily_image_calls")
        UserDefaults.standard.set(dailyAIReviews, forKey: "koda_daily_ai_reviews")
        UserDefaults.standard.set(NSDecimalNumber(decimal: estimatedMonthlySpend).doubleValue, forKey: "koda_monthly_spend")
        UserDefaults.standard.set(lastResetDate.timeIntervalSince1970, forKey: "koda_last_reset")
    }
    
    func loadState() {
        dailyTextCalls = UserDefaults.standard.integer(forKey: "koda_daily_text_calls")
        dailyImageCalls = UserDefaults.standard.integer(forKey: "koda_daily_image_calls")
        dailyAIReviews = UserDefaults.standard.integer(forKey: "koda_daily_ai_reviews")
        estimatedMonthlySpend = Decimal(UserDefaults.standard.double(forKey: "koda_monthly_spend"))
        let resetTimestamp = UserDefaults.standard.double(forKey: "koda_last_reset")
        lastResetDate = resetTimestamp > 0 ? Date(timeIntervalSince1970: resetTimestamp) : .now
        resetIfNewDay()
    }
}
```

### 3.2 Content Cache Service

This is how you avoid paying for the same content twice.

```swift
import Foundation

actor ContentCacheService {
    
    private let supabase: SupabaseClient // Your existing Supabase client
    
    /// Check if scene content exists in cache before calling API
    func getCachedWordList(sceneId: String, level: String) async -> [Word]? {
        // 1. Check local SwiftData cache
        // 2. If not local, check Supabase "scene_content_cache" table
        // 3. If found in Supabase, save locally for offline access
        // 4. If not found anywhere, return nil (caller will generate via API)
        return nil
    }
    
    /// Cache generated content for ALL users
    func cacheWordList(sceneId: String, level: String, words: [Word]) async {
        // 1. Save to local SwiftData
        // 2. Upload to Supabase "scene_content_cache" table
        // Key: sceneId + level (e.g., "fish_market_C1")
        // This means user #2 who opens the same scene gets it for FREE
    }
    
    /// Check if scene image exists in cache
    func getCachedSceneImage(sceneId: String) async -> URL? {
        // 1. Check local file cache
        // 2. Check Supabase Storage "scene-images" bucket
        // 3. Download to local cache if found remotely
        return nil
    }
    
    /// Cache generated image for ALL users
    func cacheSceneImage(sceneId: String, imageData: Data) async -> URL? {
        // 1. Save to local file cache
        // 2. Upload to Supabase Storage
        // Returns local file URL for display
        return nil
    }
}
```

### 3.3 API Service with Cost Control Integration

Modify the existing APIService to check cost control before every call:

```swift
// Before EVERY API call:
guard costControl.canMakeTextCall(isProUser: subscriptionManager.isProSubscriber) else {
    throw APIError.rateLimited(costControl.rateLimitMessage(for: "content generation", isProUser: ...))
}

// Check cache FIRST:
if let cached = await contentCache.getCachedWordList(sceneId: id, level: level.rawValue) {
    return cached // No API call needed!
}

// Only if cache miss, make the API call:
let result = try await openAIService.chatCompletion(...)
costControl.recordTextCall()

// Cache the result for future users:
await contentCache.cacheWordList(sceneId: id, level: level.rawValue, words: result)
```

---

## 4. Legal Requirements {#4-legal-requirements}

### What you need before App Store submission

| Document | Required by | Where to host | Link in app |
|----------|------------|---------------|-------------|
| Privacy Policy | Apple, Australian Privacy Act 1988, GDPR | kodaapp.com/privacy | Settings + App Store listing + paywall |
| Terms of Service | Apple (for subscriptions) | kodaapp.com/terms | Settings + App Store listing + paywall |
| EULA (optional) | Recommended | Can use Apple's standard EULA | App Store listing |
| Subscription Terms | Apple (mandatory for auto-renewable) | Within Terms of Service | Paywall screen |

### Australian-Specific Requirements

As an Australian developer:
- Comply with the **Australian Privacy Act 1988** (APP — Australian Privacy Principles)
- If revenue exceeds AUD $3M/year, you must comply with all 13 APPs
- Below $3M: still required to have a privacy policy and handle data responsibly
- **Australian Consumer Law (ACL)**: Subscription terms must be clear, no hidden charges, easy cancellation
- **GST**: If annual revenue exceeds AUD $75K, you must register for GST (Apple handles GST collection for App Store purchases)
- **ABN**: You'll need an ABN (Australian Business Number) to register for the Apple Developer Program as an individual

### App Store Review Requirements for Subscriptions

Apple will REJECT your app if you don't meet these:

1. **Clear pricing**: Total price must be prominently displayed
2. **Free trial disclosure**: Must clearly state when billing begins after trial
3. **Auto-renewal disclosure**: Must explain the subscription auto-renews
4. **Cancellation instructions**: Must explain how to cancel
5. **Restore Purchases**: Must have a visible "Restore Purchases" button
6. **Privacy Policy link**: Must be accessible from paywall and Settings
7. **Terms of Service link**: Must be accessible from paywall and Settings
8. **No misleading text**: Cannot imply the app is free if core features require subscription

---

## 5. Privacy Policy {#5-privacy-policy}

Host this at `kodaapp.com/privacy`. Also include a link inside the app (Settings screen).

```
KODA PRIVACY POLICY
Last updated: [DATE]
Effective date: [DATE]

Koda ("we", "us", "our") operates the Koda mobile application (the "App"). 
This Privacy Policy explains how we collect, use, and protect your information 
when you use the App.

We are based in Melbourne, Victoria, Australia and comply with the Australian 
Privacy Act 1988.

1. INFORMATION WE COLLECT

1.1 Information You Provide
- Account registration: Device identifier (anonymous), display name (optional)
- Learning preferences: Daily goal, vocabulary level, scene categories
- Voice recordings: When you use the Scene Describe feature, your audio is 
  recorded temporarily on your device for transcription. Audio is NOT uploaded 
  to our servers. Transcribed text is sent to our AI service for evaluation.

1.2 Information Collected Automatically
- Usage data: Scenes completed, quiz scores, streak data, session duration
- Device information: Device model, iOS version, app version
- Crash reports: Anonymous crash data via Apple's built-in crash reporting

1.3 Information We Do NOT Collect
- Real name, email address, or phone number (not required for app use)
- Location data (the app does not access GPS)
- Contacts, photos, or other personal files
- Payment information (handled entirely by Apple)

2. HOW WE USE YOUR INFORMATION

We use your information solely to:
- Provide and improve the vocabulary learning experience
- Sync your progress across sessions via cloud backup
- Generate personalised vocabulary content using AI services
- Track your learning streak and daily goals
- Process AI-powered voice evaluations

3. THIRD-PARTY SERVICES

We use the following third-party services:

3.1 OpenAI API (gpt-4.1-nano)
- Purpose: Generate vocabulary content, evaluate scene descriptions
- Data sent: Anonymised text (transcriptions, scene context)
- Data NOT sent: Any personally identifiable information
- OpenAI's privacy policy: https://openai.com/policies/privacy-policy

3.2 Google Gemini API
- Purpose: Generate scene illustration images
- Data sent: Text prompts describing scenes
- Data NOT sent: Any user data or personally identifiable information
- Google's privacy policy: https://policies.google.com/privacy

3.3 Supabase
- Purpose: Cloud data storage and synchronisation
- Data stored: Anonymous user profile, learning progress, notebook entries
- Location: Supabase servers (region configurable, default: Sydney, Australia)
- Supabase privacy policy: https://supabase.com/privacy

3.4 Apple
- Purpose: Subscription billing, App Store distribution
- Data handled: Payment processing (we never see your payment details)
- Apple's privacy policy: https://www.apple.com/legal/privacy/

4. DATA STORAGE AND SECURITY

- Your learning data is stored locally on your device using Apple's SwiftData
- Cloud backup is stored on Supabase (encrypted at rest and in transit)
- Voice recordings are processed on-device and are NOT stored permanently
- We use industry-standard encryption (TLS 1.3) for all data transmission
- We do not sell, rent, or share your personal information with third parties

5. DATA RETENTION

- Active accounts: Data is retained for the lifetime of your account
- Deleted accounts: Data is deleted within 30 days of account deletion
- Voice recordings: Deleted from device immediately after transcription
- Cached content: Stored locally until app is uninstalled

6. YOUR RIGHTS

Under the Australian Privacy Act 1988, you have the right to:
- Access the personal information we hold about you
- Request correction of inaccurate information
- Request deletion of your data
- Withdraw consent for data processing
- Lodge a complaint with the Office of the Australian Information Commissioner

To exercise these rights, contact us at: privacy@kodaapp.com

7. CHILDREN'S PRIVACY

Koda is designed for users aged 13 and older. We do not knowingly collect 
information from children under 13. If you believe a child under 13 has 
provided us with personal information, please contact us.

8. CHANGES TO THIS POLICY

We may update this Privacy Policy from time to time. We will notify you of 
significant changes through the App or by updating the "Last updated" date.

9. CONTACT US

If you have questions about this Privacy Policy:
Email: privacy@kodaapp.com
Address: Melbourne, Victoria, Australia

For complaints about how we handle your data, you may also contact:
Office of the Australian Information Commissioner (OAIC)
Website: www.oaic.gov.au
Phone: 1300 363 992
```

---

## 6. Terms of Service {#6-terms-of-service}

Host at `kodaapp.com/terms`.

```
KODA TERMS OF SERVICE
Last updated: [DATE]

Welcome to Koda. By downloading, installing, or using the Koda app, you 
agree to these Terms of Service ("Terms"). Please read them carefully.

1. ACCEPTANCE OF TERMS

By using Koda, you agree to be bound by these Terms and our Privacy Policy. 
If you do not agree, do not use the App.

2. DESCRIPTION OF SERVICE

Koda is a vocabulary learning application that uses AI-generated content 
to help users learn English vocabulary through visual scenes. The App 
offers a free tier with limited features and a paid subscription ("Koda Pro") 
with enhanced features.

3. ELIGIBILITY

You must be at least 13 years old to use Koda. By using the App, you 
represent that you meet this age requirement.

4. ACCOUNT

Your Koda account is tied to your device. If you use cloud sync, your data 
is associated with an anonymous device identifier. You are responsible for 
maintaining the security of your device.

5. SUBSCRIPTIONS AND PAYMENTS

5.1 Free Tier
The free tier includes access to limited learning content, 5 energy per day, 
and 3 AI voice reviews per day. The free tier may include advertisements.

5.2 Koda Pro Subscription
Koda Pro is available as:
- Monthly subscription: AUD $4.99 per month
- Annual subscription: AUD $34.99 per year

5.3 Free Trial
New subscribers may be eligible for a 7-day free trial. If you do not cancel 
before the end of the trial period, your subscription will automatically 
begin, and you will be charged.

5.4 Billing
- Payment is charged to your Apple ID account
- Subscriptions automatically renew unless cancelled at least 24 hours 
  before the end of the current billing period
- Your account will be charged for renewal within 24 hours prior to the 
  end of the current period at the same price

5.5 Cancellation
You may cancel your subscription at any time through your Apple ID Account 
Settings. Cancellation takes effect at the end of the current billing period. 
No refunds are provided for partial billing periods.

To cancel:
1. Open the Settings app on your iPhone
2. Tap your name at the top
3. Tap Subscriptions
4. Tap Koda Pro
5. Tap Cancel Subscription

5.6 Price Changes
We may change subscription prices from time to time. Price changes will 
take effect at the start of the next subscription period following the 
date of the price change. You will be notified in advance.

6. AI-GENERATED CONTENT

6.1 Koda uses AI (OpenAI, Google Gemini) to generate vocabulary content, 
images, and evaluations. AI-generated content may occasionally contain 
errors or inaccuracies.

6.2 AI evaluations of your speaking (Scene Describe feature) are 
approximate assessments for learning purposes only. They are NOT equivalent 
to official language proficiency tests (IELTS, TOEFL, etc.).

6.3 We do not guarantee the accuracy, completeness, or suitability of any 
AI-generated content.

7. ACCEPTABLE USE

You agree NOT to:
- Use the App for any unlawful purpose
- Attempt to reverse-engineer, decompile, or disassemble the App
- Use automated tools to make excessive API calls
- Share your account or subscription with others
- Use the App to generate content that is offensive, harmful, or illegal

8. INTELLECTUAL PROPERTY

8.1 Koda and its original content, features, and functionality are owned 
by the developer and are protected by copyright and other intellectual 
property laws.

8.2 AI-generated content (vocabulary lists, images, evaluations) is 
generated for your personal learning use. You may not redistribute, sell, 
or commercially exploit this content.

9. LIMITATION OF LIABILITY

To the maximum extent permitted by Australian law:

9.1 The App is provided "as is" without warranties of any kind, either 
express or implied.

9.2 We shall not be liable for any indirect, incidental, special, 
consequential, or punitive damages, including loss of data, profits, 
or goodwill.

9.3 Our total liability shall not exceed the amount you paid for the 
App in the 12 months preceding the claim.

9.4 Nothing in these Terms excludes or limits any consumer guarantee 
under the Australian Consumer Law that cannot be excluded or limited.

10. SERVICE AVAILABILITY

10.1 We aim to provide uninterrupted service but cannot guarantee 
availability at all times.

10.2 Features relying on AI services (content generation, voice evaluation) 
require an internet connection and depend on third-party service 
availability.

10.3 We reserve the right to modify, suspend, or discontinue any feature 
of the App at any time, with reasonable notice where possible.

11. TERMINATION

We may suspend or terminate your access to the App at any time for 
violation of these Terms. Upon termination, your right to use the App 
ceases immediately.

12. GOVERNING LAW

These Terms are governed by the laws of the State of Victoria, Australia. 
Any disputes shall be resolved in the courts of Victoria, Australia.

13. CHANGES TO TERMS

We may update these Terms from time to time. We will notify you of 
significant changes through the App. Continued use of the App after 
changes constitutes acceptance of the new Terms.

14. CONTACT

For questions about these Terms:
Email: support@kodaapp.com
Address: Melbourne, Victoria, Australia
```

---

## 7. App Store Connect Setup {#7-app-store-connect}

### Step-by-step checklist

1. **Enrol in Apple Developer Program** ($99/year)
   - Go to developer.apple.com
   - Sign in with your Apple ID
   - Enrol as an Individual (not Organisation — simpler for solo developer)
   - You'll need: Apple ID, government-issued ID for verification, ABN

2. **Create the App in App Store Connect**
   - Name: Koda
   - Bundle ID: com.kodaapp.koda
   - Primary Language: English (Australia)
   - Category: Education
   - Secondary Category: Word Games

3. **Configure Subscription Products**
   - Go to In-App Purchases → Subscriptions
   - Create subscription group: "Koda Pro"
   - Add products as specified in Section 2.1

4. **App Store Listing Required Fields**
   - Screenshots: 6.7" (iPhone 15 Pro) — at least 3
   - App description (max 4000 chars)
   - Keywords (max 100 chars): "vocabulary,english,learn,IELTS,scenes,visual,speaking"
   - Privacy Policy URL: kodaapp.com/privacy
   - Support URL: kodaapp.com/support
   - App Rating: 4+ (no restricted content)

5. **App Privacy Details** (required on App Store)
   - Data types collected: Identifiers (Device ID), Usage Data, Diagnostics
   - Data NOT collected: Name, Email, Location, Financial, Health, Contacts
   - Data linked to user: Usage Data
   - Data used to track: None

---

## 8. Supabase Production Setup {#8-supabase-production}

### Upgrade from free to Pro

- **Supabase Pro**: $25/month
- **Region**: Sydney (ap-southeast-2) — lowest latency for AU users
- **Benefits**: 8GB database, 100GB storage, daily backups, no pause on inactivity

### Row Level Security (CRITICAL for production)

Enable RLS on ALL tables. Users should only access their own data.

```sql
-- Enable RLS
ALTER TABLE users ENABLE ROW LEVEL SECURITY;
ALTER TABLE notebook_entries ENABLE ROW LEVEL SECURITY;
ALTER TABLE scene_progress ENABLE ROW LEVEL SECURITY;
ALTER TABLE daily_sessions ENABLE ROW LEVEL SECURITY;
ALTER TABLE category_levels ENABLE ROW LEVEL SECURITY;

-- Policy: users can only read/write their own data
CREATE POLICY "Users can access own data" ON users
    FOR ALL USING (id = auth.uid());

CREATE POLICY "Users can access own notebook" ON notebook_entries
    FOR ALL USING (user_id = auth.uid());

CREATE POLICY "Users can access own progress" ON scene_progress
    FOR ALL USING (user_id = auth.uid());

-- Cached content is readable by ALL authenticated users (shared cache)
CREATE POLICY "All users can read cached content" ON scene_content_cache
    FOR SELECT USING (auth.role() = 'authenticated');

-- Only the system (service role) can write to cache
CREATE POLICY "System can write cache" ON scene_content_cache
    FOR INSERT WITH CHECK (auth.role() = 'service_role');
```

---

## 9. Pre-Launch Checklist {#9-pre-launch-checklist}

### Technical
- [ ] All features work on iPhone XS through iPhone 16 Pro Max
- [ ] iOS 17.0 minimum deployment target tested
- [ ] StoreKit 2 subscription flow tested in Sandbox
- [ ] Restore Purchases works correctly
- [ ] Offline mode gracefully degrades
- [ ] API rate limits enforced and error messages shown
- [ ] Budget hard cap implemented and tested
- [ ] Content caching working (second user gets cached content)
- [ ] Supabase RLS enabled on all tables
- [ ] No API keys hardcoded (use environment configuration)

### Legal & Compliance
- [ ] Privacy Policy hosted at kodaapp.com/privacy
- [ ] Terms of Service hosted at kodaapp.com/terms
- [ ] Privacy Policy accessible from app Settings
- [ ] Terms of Service accessible from paywall
- [ ] Subscription auto-renewal disclosure on paywall
- [ ] Cancellation instructions visible
- [ ] "Restore Purchases" button on paywall
- [ ] App Store Connect privacy details completed
- [ ] ABN obtained (if not already)

### App Store
- [ ] Apple Developer Program enrolled ($99 paid)
- [ ] App name "Koda" available (check in App Store Connect)
- [ ] Bundle ID registered: com.kodaapp.koda
- [ ] Subscription products created in App Store Connect
- [ ] App screenshots prepared (minimum 3 for 6.7" display)
- [ ] App description written
- [ ] App icon designed (1024×1024)
- [ ] Age rating: 4+
- [ ] Demo account credentials prepared (for App Review)

### Financial
- [ ] OpenAI API account with billing enabled
- [ ] Google AI Studio account with billing enabled
- [ ] Budget alerts set up in OpenAI dashboard
- [ ] Monthly spend tracking in CostControlManager
- [ ] Scene images pre-generated and cached ($5 one-time)
- [ ] Basic word lists pre-generated for World 1

---

## 10. Claude Code Implementation Instructions {#10-claude-code-instructions}

### Priority order for implementation

1. **SubscriptionManager.swift** — StoreKit 2 integration (Section 2.2)
2. **PaywallView.swift** — Subscription UI with all Apple-required elements (Section 2.3)
3. **CostControlManager.swift** — API budget enforcement (Section 3.1)
4. **ContentCacheService.swift** — Cache-first content delivery (Section 3.2)
5. **Modify existing APIService** — Integrate cost control checks before every call
6. **Modify existing views** — Add paywall triggers at energy/AI review limits
7. **Add Settings items** — Links to Privacy Policy, Terms, Manage Subscription
8. **StoreKit configuration file** — For Xcode testing (Section 2.4)
9. **Supabase RLS policies** — Security for production (Section 8)

### Files to create

```
Koda/
├── Services/
│   ├── SubscriptionManager.swift       // NEW
│   ├── CostControlManager.swift        // NEW
│   └── ContentCacheService.swift       // NEW
├── Views/
│   ├── Subscription/
│   │   └── PaywallView.swift           // NEW
│   └── Settings/
│       └── LegalLinksView.swift        // NEW (Privacy Policy, ToS links)
└── Resources/
    └── Koda.storekit                   // NEW (testing config)
```

### Files to modify

```
Koda/
├── App/
│   └── KodaApp.swift                   // Add SubscriptionManager to environment
├── Views/
│   ├── Learning/
│   │   ├── SessionStartView.swift      // Check energy before starting
│   │   └── SceneDescribeView.swift     // Check AI review limit
│   ├── Components/
│   │   └── AIReviewLimitBanner.swift   // Trigger paywall
│   └── Profile/
│       └── SettingsView.swift          // Add legal links, manage subscription
└── Services/
    └── APIService.swift                // Add cost control checks
```

### Environment setup

```swift
// In KodaApp.swift, add to the scene:
@main
struct KodaApp: App {
    @State private var subscriptionManager = SubscriptionManager()
    @State private var costControl = CostControlManager()
    
    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(subscriptionManager)
                .environment(costControl)
        }
    }
}
```

### Testing subscription flow

1. In Xcode: Product → Scheme → Edit Scheme → Run → Options → StoreKit Configuration → Select `Koda.storekit`
2. Build and run on simulator or device
3. Purchases will use sandbox environment (no real charges)
4. Test: purchase → verify entitlement → cancel → verify access removed → restore
