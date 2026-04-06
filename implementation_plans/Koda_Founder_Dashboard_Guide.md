# Koda — Founder Dashboard & Business Intelligence Guide

## How to oversee your app's health, growth, and finances

---

## Overview: Three layers of visibility

As Koda's owner, you need three layers of visibility at different frequencies:

| Layer | What | How | When to check |
|-------|------|-----|---------------|
| **Daily pulse** | Email digest with key metrics | Automated email at 8 AM AEST | Every morning, 2 minutes |
| **Weekly deep-dive** | Web dashboard with charts and trends | Supabase-powered web page | Sunday, 15 minutes |
| **Real-time alerts** | Push notifications for emergencies | ntfy.sh to your phone | Only when something breaks |

You should NOT need to open Xcode, SSH into a server, or query a database to understand how your business is doing. Everything comes to you.

---

## 1. Daily Email Digest

Every morning at 8 AM AEST, you receive an email that takes 2 minutes to scan. It tells you if everything is fine or if something needs attention.

### What the email contains

```
Subject: Koda Daily Report — Mar 15, 2026 ✅

BUSINESS
━━━━━━━
Active users yesterday:     87  (+3 vs prior day)
New downloads:              6
New Pro subscribers:        1   (annual plan)
Cancellations:              0
Monthly recurring revenue:  $127.24

COSTS
━━━━━
API calls yesterday:        312
API spend yesterday:        $1.62
Month-to-date API spend:    $48.20 / $120 budget (40%)
Month-to-date profit:       +$44.55

APP HEALTH
━━━━━━━━━
Crash-free rate:            99.7% ✅
API success rate:           99.2% ✅
Avg API latency:            1.8s  ✅
Errors (last 24h):          8     (within normal)

ENGAGEMENT
━━━━━━━━━
Sessions completed:         134
Scene Describe attempts:    28
Avg session duration:       14 min
"Too Easy" taps:            3     (monitor if trending up)

ALERTS
━━━━━
No active alerts. ✅

---
View full dashboard: https://kodaapp.com/admin
App Store Connect: https://appstoreconnect.apple.com
```

### Implementation: Supabase Edge Function

```typescript
// supabase/functions/daily-digest/index.ts
// Triggered by pg_cron: '0 21 * * *' (9 PM UTC = 8 AM AEST next day)

import { serve } from "https://deno.land/std@0.177.0/http/server.ts"
import { createClient } from "https://esm.sh/@supabase/supabase-js@2"

serve(async () => {
  const supabase = createClient(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!
  )

  const yesterday = new Date()
  yesterday.setDate(yesterday.getDate() - 1)
  const yesterdayStr = yesterday.toISOString().split("T")[0]

  // --- BUSINESS METRICS ---
  
  // Active users (had at least 1 session yesterday)
  const { count: activeUsers } = await supabase
    .from("daily_sessions")
    .select("*", { count: "exact", head: true })
    .gte("session_date", yesterdayStr)
    .lt("session_date", new Date().toISOString().split("T")[0])

  // New users (registered yesterday)
  const { count: newUsers } = await supabase
    .from("users")
    .select("*", { count: "exact", head: true })
    .gte("created_at", yesterdayStr)
    .lt("created_at", new Date().toISOString().split("T")[0])

  // Pro subscribers count
  const { count: proSubscribers } = await supabase
    .from("users")
    .select("*", { count: "exact", head: true })
    .eq("subscription_tier", "pro")

  // --- COST METRICS ---
  
  // API calls yesterday
  const { count: apiCalls } = await supabase
    .from("app_events")
    .select("*", { count: "exact", head: true })
    .eq("category", "API")
    .eq("event", "api_call_made")
    .gte("timestamp", yesterdayStr)
    .lt("timestamp", new Date().toISOString().split("T")[0])

  // Estimated spend (from logged metadata)
  const { data: costEvents } = await supabase
    .from("app_events")
    .select("metadata")
    .eq("category", "API")
    .eq("event", "api_call_made")
    .gte("timestamp", new Date(new Date().getFullYear(), new Date().getMonth(), 1).toISOString())

  const monthSpend = (costEvents || []).reduce((sum, e) => {
    return sum + (parseFloat(e.metadata?.estimated_cost || "0.001"))
  }, 0)

  // --- APP HEALTH ---
  
  // Errors in last 24h
  const { count: errorCount } = await supabase
    .from("app_events")
    .select("*", { count: "exact", head: true })
    .in("severity", ["error", "critical"])
    .gte("timestamp", yesterday.toISOString())

  // Sessions completed yesterday
  const { count: sessionsCompleted } = await supabase
    .from("app_events")
    .select("*", { count: "exact", head: true })
    .eq("event", "session_completed")
    .gte("timestamp", yesterdayStr)
    .lt("timestamp", new Date().toISOString().split("T")[0])

  // --- ENGAGEMENT ---
  
  // Scene Describe attempts
  const { count: describeAttempts } = await supabase
    .from("scene_describe_sessions")
    .select("*", { count: "exact", head: true })
    .gte("created_at", yesterdayStr)
    .lt("created_at", new Date().toISOString().split("T")[0])

  // "Too Easy" taps
  const { count: tooEasyTaps } = await supabase
    .from("app_events")
    .select("*", { count: "exact", head: true })
    .eq("event", "too_easy_tapped")
    .gte("timestamp", yesterdayStr)

  // --- ALERTS ---
  const { data: activeAlerts } = await supabase
    .from("alert_notifications")
    .select("*")
    .eq("acknowledged", false)
    .order("created_at", { ascending: false })
    .limit(5)

  // --- BUILD EMAIL ---
  const hasIssues = (errorCount || 0) > 50 || (activeAlerts || []).length > 0
  const statusEmoji = hasIssues ? "⚠️" : "✅"
  const revenue = (proSubscribers || 0) * 4.24  // Net after Apple cut

  const emailBody = `
Koda Daily Report — ${new Date().toLocaleDateString("en-AU")} ${statusEmoji}

BUSINESS
━━━━━━━
Active users yesterday:     ${activeUsers || 0}
New downloads:              ${newUsers || 0}
Pro subscribers (total):    ${proSubscribers || 0}
Est. monthly revenue:       $${revenue.toFixed(2)}

COSTS
━━━━━
API calls yesterday:        ${apiCalls || 0}
Month-to-date API spend:    $${monthSpend.toFixed(2)} / $120 budget (${Math.round(monthSpend / 120 * 100)}%)

APP HEALTH
━━━━━━━━━
Errors (last 24h):          ${errorCount || 0} ${(errorCount || 0) < 20 ? "✅" : "⚠️"}
Sessions completed:         ${sessionsCompleted || 0}

ENGAGEMENT
━━━━━━━━━
Scene Describe attempts:    ${describeAttempts || 0}
"Too Easy" taps:            ${tooEasyTaps || 0}

ALERTS
━━━━━
${(activeAlerts || []).length === 0 ? "No active alerts. ✅" : (activeAlerts || []).map(a => `⚠️ ${a.type}: ${a.message}`).join("\n")}

---
View dashboard: https://kodaapp.com/admin
  `.trim()

  // Send via Resend.com (free: 100 emails/day)
  await fetch("https://api.resend.com/emails", {
    method: "POST",
    headers: {
      "Authorization": `Bearer ${Deno.env.get("RESEND_API_KEY")}`,
      "Content-Type": "application/json"
    },
    body: JSON.stringify({
      from: "Koda <alerts@kodaapp.com>",
      to: ["your-email@gmail.com"],
      subject: `Koda Daily Report — ${new Date().toLocaleDateString("en-AU")} ${statusEmoji}`,
      text: emailBody
    })
  })

  return new Response("Daily digest sent", { status: 200 })
})
```

---

## 2. Web Dashboard (kodaapp.com/admin)

A simple, password-protected web page that queries Supabase directly. No framework needed — just static HTML + JavaScript.

### Option A: Supabase Studio custom queries (free, no code)

Supabase provides a built-in SQL editor and table viewer at your project dashboard. You can bookmark these queries and run them manually:

```sql
-- Business KPIs
SELECT 
  COUNT(DISTINCT user_id) as active_users_today,
  COUNT(*) FILTER (WHERE event = 'session_completed') as sessions_today,
  COUNT(*) FILTER (WHERE event = 'pro_purchased') as new_subs_today,
  COUNT(*) FILTER (WHERE event = 'pro_cancelled') as cancellations_today
FROM app_events 
WHERE timestamp > CURRENT_DATE;

-- Monthly revenue estimate
SELECT 
  COUNT(*) as pro_subscribers,
  COUNT(*) * 4.24 as monthly_revenue_net
FROM users 
WHERE subscription_tier = 'pro';

-- User growth (last 30 days)
SELECT 
  DATE(created_at) as date,
  COUNT(*) as new_users,
  SUM(COUNT(*)) OVER (ORDER BY DATE(created_at)) as cumulative_users
FROM users 
WHERE created_at > NOW() - INTERVAL '30 days'
GROUP BY DATE(created_at)
ORDER BY date;

-- Conversion funnel
SELECT 
  COUNT(*) as total_users,
  COUNT(*) FILTER (WHERE placement_completed = true) as completed_placement,
  COUNT(*) FILTER (WHERE EXISTS (
    SELECT 1 FROM daily_sessions ds WHERE ds.user_id = users.id
  )) as had_first_session,
  COUNT(*) FILTER (WHERE subscription_tier = 'pro') as pro_subscribers
FROM users;

-- Top scenes by completion
SELECT 
  scene_name,
  COUNT(*) as completions,
  AVG(stars_earned) as avg_stars
FROM scene_progress 
WHERE status = 'completed'
GROUP BY scene_name 
ORDER BY completions DESC 
LIMIT 10;

-- API cost this month
SELECT 
  DATE(timestamp) as date,
  COUNT(*) as api_calls,
  COUNT(*) * 0.001 as estimated_cost
FROM app_events 
WHERE category = 'API' 
  AND event = 'api_call_made'
  AND timestamp >= DATE_TRUNC('month', CURRENT_DATE)
GROUP BY DATE(timestamp)
ORDER BY date;

-- Error rates
SELECT 
  event,
  COUNT(*) as count,
  MIN(timestamp) as first_seen,
  MAX(timestamp) as last_seen
FROM app_events 
WHERE severity IN ('error', 'critical')
  AND timestamp > NOW() - INTERVAL '7 days'
GROUP BY event 
ORDER BY count DESC;

-- Retention cohorts (users by signup week)
SELECT 
  DATE_TRUNC('week', u.created_at)::date as signup_week,
  COUNT(DISTINCT u.id) as cohort_size,
  COUNT(DISTINCT CASE WHEN ds.session_date > u.created_at::date + 1 THEN u.id END) as day1_retained,
  COUNT(DISTINCT CASE WHEN ds.session_date > u.created_at::date + 7 THEN u.id END) as day7_retained,
  COUNT(DISTINCT CASE WHEN ds.session_date > u.created_at::date + 30 THEN u.id END) as day30_retained
FROM users u
LEFT JOIN daily_sessions ds ON ds.user_id = u.id
WHERE u.created_at > NOW() - INTERVAL '90 days'
GROUP BY signup_week
ORDER BY signup_week DESC;

-- Scene Describe performance
SELECT 
  AVG(overall_band) as avg_band,
  COUNT(*) as total_attempts,
  COUNT(*) FILTER (WHERE overall_band >= 7.0) as band_7_plus,
  AVG(duration_seconds) as avg_duration
FROM scene_describe_sessions
WHERE created_at > NOW() - INTERVAL '30 days';
```

### Option B: Custom admin web page (recommended)

Host a simple HTML page at kodaapp.com/admin that fetches data from Supabase. This is more user-friendly than raw SQL.

```html
<!-- kodaapp.com/admin/index.html -->
<!-- Protected by a simple password check against Supabase -->
<!-- Uses Supabase JS client to query app_events and users tables -->
<!-- Renders metric cards, charts (via Chart.js), and tables -->
<!-- Updates every time you visit — no auto-refresh needed -->
```

Key implementation details:
- Use the `service_role` key (server-side only) for admin queries
- Or create a dedicated "admin" role in Supabase with read-only access to all tables
- Password protect with a simple check: hash a password, store in Supabase, verify on page load
- Use Chart.js for line charts (user growth, revenue trend, API spend)
- Mobile-responsive so you can check from your phone

### Supabase views for the dashboard

Create materialized views that pre-compute metrics (faster loading):

```sql
-- Daily metrics summary (refreshed by pg_cron every hour)
CREATE MATERIALIZED VIEW daily_metrics AS
SELECT 
  DATE(timestamp) as date,
  COUNT(DISTINCT user_id) as active_users,
  COUNT(*) FILTER (WHERE event = 'session_completed') as sessions,
  COUNT(*) FILTER (WHERE event = 'pro_purchased') as new_subscribers,
  COUNT(*) FILTER (WHERE event = 'pro_cancelled') as cancellations,
  COUNT(*) FILTER (WHERE category = 'API' AND event = 'api_call_made') as api_calls,
  COUNT(*) FILTER (WHERE severity IN ('error', 'critical')) as errors,
  COUNT(*) FILTER (WHERE event = 'too_easy_tapped') as too_easy_taps
FROM app_events
WHERE timestamp > NOW() - INTERVAL '90 days'
GROUP BY DATE(timestamp)
ORDER BY date DESC;

-- Refresh every hour
SELECT cron.schedule(
  'refresh-daily-metrics',
  '0 * * * *',
  'REFRESH MATERIALIZED VIEW daily_metrics'
);

-- User growth summary
CREATE MATERIALIZED VIEW user_growth AS
SELECT 
  DATE(created_at) as date,
  COUNT(*) as new_users,
  SUM(COUNT(*)) OVER (ORDER BY DATE(created_at)) as total_users,
  COUNT(*) FILTER (WHERE subscription_tier = 'pro') as pro_users
FROM users
GROUP BY DATE(created_at)
ORDER BY date;

SELECT cron.schedule(
  'refresh-user-growth',
  '0 * * * *',
  'REFRESH MATERIALIZED VIEW user_growth'
);
```

---

## 3. What App Store Connect gives you (free, built-in)

You don't need to build everything yourself. Apple provides excellent analytics for the business side:

### What to check in App Store Connect (weekly)

| Section | What it tells you | Why it matters |
|---------|------------------|----------------|
| **App Analytics > Overview** | Downloads, product page views, conversion rate | Is your App Store listing working? |
| **App Analytics > Metrics** | Installations, sessions, active devices, crashes | User growth and retention |
| **App Analytics > Retention** | Day 1, 7, 28 retention by cohort | Are users sticking around? |
| **Subscriptions** | Active subscribers, trials, renewals, cancellation reasons | Revenue health |
| **Sales & Trends** | Daily/weekly/monthly proceeds | Cash flow |
| **Financial Reports** | Final earnings after Apple's cut, taxes | Accounting |
| **Crashes** | Crash count by version, OS | App stability |

### Key App Store Connect metrics to watch weekly

```
1. DOWNLOADS → Are we growing?
   Target: Steady growth week-over-week
   Warning: Decline for 2+ consecutive weeks

2. CONVERSION RATE (page views → downloads) → Is the listing effective?
   Target: > 30% for education apps
   Warning: < 20% means listing needs work

3. DAY 1 RETENTION → Is onboarding good?
   Target: > 60%
   Warning: < 40% means onboarding is failing

4. DAY 7 RETENTION → Is the content engaging?
   Target: > 35%
   Warning: < 20% means content isn't sticky

5. TRIAL → PAID CONVERSION → Is the paywall effective?
   Target: > 40% of trials convert
   Warning: < 20% means free trial isn't convincing

6. CANCELLATION REASONS → Why are people leaving?
   Action: If "not enough value" → add more content
   Action: If "too expensive" → consider price adjustment
   Action: If "billing issue" → this is involuntary churn, Apple handles retry
```

---

## 4. Real-Time Alerts (to your phone)

Already covered in the Production Operations Handbook, but here's a quick summary of what triggers an alert to your phone:

| Alert | Trigger | Urgency |
|-------|---------|---------|
| Budget at 70% | Monthly API spend > $84 | Low (informational) |
| Budget at 90% | Monthly API spend > $108 | High |
| Budget exceeded | Monthly API spend > $120 | Critical (app goes cache-only) |
| Error spike | > 50 errors in 15 minutes | Critical |
| Crash spike | Crash rate > 1% in 1 hour | Critical |
| API outage | 3+ consecutive API failures | High |
| New Pro subscriber | Someone subscribes | Low (celebration!) |
| Subscriber cancellation | Someone cancels | Medium (review reason) |

---

## 5. Hidden Admin Panel in the App

For quick checks without opening a browser, add a hidden admin panel in the app itself. Access it by tapping the version number in Settings 5 times rapidly.

```swift
// In SettingsView.swift
struct SettingsView: View {
    @State private var versionTapCount = 0
    @State private var showAdminPanel = false
    
    var body: some View {
        List {
            // ... normal settings ...
            
            Section {
                // Version number — tap 5 times to open admin
                Text("Version \(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0")")
                    .foregroundStyle(.secondary)
                    .onTapGesture {
                        versionTapCount += 1
                        if versionTapCount >= 5 {
                            showAdminPanel = true
                            versionTapCount = 0
                        }
                        // Reset after 3 seconds of no taps
                        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                            versionTapCount = 0
                        }
                    }
            }
        }
        .sheet(isPresented: $showAdminPanel) {
            AdminPanelView()
        }
    }
}

struct AdminPanelView: View {
    @Environment(CostControlManager.self) var costControl
    @Environment(SubscriptionManager.self) var subscriptions
    
    var body: some View {
        NavigationStack {
            List {
                Section("Cost control") {
                    LabeledContent("API calls today", value: "\(costControl.dailyTextCalls)")
                    LabeledContent("Image calls today", value: "\(costControl.dailyImageCalls)")
                    LabeledContent("AI reviews today", value: "\(costControl.dailyAIReviews)")
                    LabeledContent("Est. monthly spend", value: "$\(costControl.estimatedMonthlySpend)")
                    LabeledContent("Budget status", value: costControl.isBudgetExceeded ? "EXCEEDED" : "OK")
                        .foregroundStyle(costControl.isBudgetExceeded ? .red : .green)
                }
                
                Section("Subscription") {
                    LabeledContent("Is Pro", value: subscriptions.isProSubscriber ? "Yes" : "No")
                    LabeledContent("Monthly price", value: subscriptions.monthlyPrice)
                    LabeledContent("Annual price", value: subscriptions.annualPrice)
                }
                
                Section("Cache stats") {
                    // Show cached scene count, image count, total cache size
                    LabeledContent("Cached scenes", value: "42")
                    LabeledContent("Cached images", value: "38")
                    LabeledContent("Cache size", value: "124 MB")
                }
                
                Section("Debug actions") {
                    Button("Force sync to Supabase") {
                        // Trigger immediate sync
                    }
                    Button("Clear content cache") {
                        // Clear and re-download
                    }
                    Button("Reset daily counters") {
                        // For testing
                    }
                    Button("Simulate API failure") {
                        // For testing error handling
                    }
                }
            }
            .navigationTitle("Admin panel")
        }
    }
}
```

---

## 6. Supabase Tables Needed for Analytics

Add these tables and the corresponding logging calls in the app:

```sql
-- App-wide analytics events (already defined in Operations Handbook)
-- app_events table with: timestamp, category, event, severity, metadata, user_id

-- Add these new Supabase views for the dashboard:

-- Subscription metrics
CREATE VIEW subscription_metrics AS
SELECT 
  COUNT(*) FILTER (WHERE subscription_tier = 'pro') as active_pro,
  COUNT(*) FILTER (WHERE subscription_tier = 'free') as free_users,
  COUNT(*) as total_users,
  ROUND(
    COUNT(*) FILTER (WHERE subscription_tier = 'pro')::numeric / 
    NULLIF(COUNT(*), 0) * 100, 1
  ) as conversion_rate_pct
FROM users;

-- Weekly cohort retention
CREATE VIEW weekly_retention AS
SELECT 
  DATE_TRUNC('week', u.created_at)::date as cohort_week,
  COUNT(DISTINCT u.id) as cohort_size,
  ROUND(
    COUNT(DISTINCT CASE 
      WHEN EXISTS (SELECT 1 FROM daily_sessions ds WHERE ds.user_id = u.id AND ds.session_date >= u.created_at::date + 1)
      THEN u.id END)::numeric / NULLIF(COUNT(DISTINCT u.id), 0) * 100
  ) as d1_retention,
  ROUND(
    COUNT(DISTINCT CASE 
      WHEN EXISTS (SELECT 1 FROM daily_sessions ds WHERE ds.user_id = u.id AND ds.session_date >= u.created_at::date + 7)
      THEN u.id END)::numeric / NULLIF(COUNT(DISTINCT u.id), 0) * 100
  ) as d7_retention,
  ROUND(
    COUNT(DISTINCT CASE 
      WHEN EXISTS (SELECT 1 FROM daily_sessions ds WHERE ds.user_id = u.id AND ds.session_date >= u.created_at::date + 30)
      THEN u.id END)::numeric / NULLIF(COUNT(DISTINCT u.id), 0) * 100
  ) as d30_retention
FROM users u
WHERE u.created_at > NOW() - INTERVAL '90 days'
GROUP BY cohort_week
ORDER BY cohort_week DESC;
```

---

## 7. Events to Log from the App

For the dashboard to work, the app must log these events. Add calls to `KodaLogger.logEvent()` at each point:

```swift
// BUSINESS EVENTS (log these in the relevant view models)

// User registered
KodaLogger.logEvent(category: "User", event: "registered", metadata: ["source": "organic"])

// Placement test completed
KodaLogger.logEvent(category: "User", event: "placement_completed", 
    metadata: ["level_food": "C1", "level_sports": "B2"])

// Session completed
KodaLogger.logEvent(category: "Learning", event: "session_completed",
    metadata: ["scene": sceneName, "quiz_score": "\(score)", "duration_min": "\(duration)"])

// Scene completed (all units done)
KodaLogger.logEvent(category: "Learning", event: "scene_completed",
    metadata: ["scene": sceneName, "stars": "\(stars)"])

// Paywall shown
KodaLogger.logEvent(category: "Subscription", event: "paywall_shown",
    metadata: ["trigger": "world_locked"]) // or "energy_depleted" or "ai_review_limit"

// Free trial started
KodaLogger.logEvent(category: "Subscription", event: "trial_started",
    metadata: ["plan": "annual"])

// Pro purchased
KodaLogger.logEvent(category: "Subscription", event: "pro_purchased",
    metadata: ["plan": product.id])

// Pro cancelled (detected via Transaction.updates)
KodaLogger.logEvent(category: "Subscription", event: "pro_cancelled")

// Too Easy tapped
KodaLogger.logEvent(category: "Learning", event: "too_easy_tapped",
    metadata: ["scene": sceneName, "category": category])

// Word marked as known
KodaLogger.logEvent(category: "Learning", event: "word_marked_known",
    metadata: ["word": word, "scene": sceneName])

// Scene Describe completed
KodaLogger.logEvent(category: "Learning", event: "describe_completed",
    metadata: ["scene": sceneName, "band": "\(overallBand)", "words_used": "\(wordsUsed.count)"])

// API call (already in trackAPICall wrapper)
KodaLogger.logEvent(category: "API", event: "api_call_made",
    metadata: ["name": name, "duration_ms": "\(ms)", "estimated_cost": "\(cost)"])
```

---

## 8. Your Weekly Review Checklist

Every Sunday, spend 15 minutes checking these in order:

```
STEP 1: Open daily email digest (2 min)
  □ Any alerts this week?
  □ Revenue trending up or down?
  □ Budget on track?

STEP 2: Open App Store Connect (5 min)
  □ Downloads this week vs last week
  □ Subscription dashboard: new, renewed, cancelled
  □ Cancellation reasons — any patterns?
  □ Crash count — any new crash types?
  □ User reviews — any to respond to?

STEP 3: Open Supabase dashboard or admin page (5 min)
  □ Run retention query — is D7 retention holding?
  □ Run scene popularity query — which content resonates?
  □ Run error trends query — any new error patterns?
  □ Check cache hit rate — are we serving cached content efficiently?
  □ Check "too easy" taps — is calibration working?

STEP 4: Decide actions (3 min)
  □ Do I need to create new scene content?
  □ Do I need to fix any bugs?
  □ Do I need to adjust pricing or limits?
  □ Do I need to respond to any reviews?
```

---

## 9. Key Metrics Cheat Sheet

Print this and keep it at your desk:

```
┌─────────────────────────────────────────────┐
│           KODA METRICS CHEAT SHEET          │
├─────────────────────────────────────────────┤
│                                             │
│  NORTH STAR METRIC                          │
│  Weekly active learners who complete        │
│  at least 1 session                         │
│                                             │
│  HEALTH METRICS (check daily)               │
│  ✅ Crash-free rate    > 99.5%              │
│  ✅ API success rate   > 99%                │
│  ✅ Monthly spend      < $120               │
│                                             │
│  GROWTH METRICS (check weekly)              │
│  📈 New downloads      Trending up          │
│  📈 D1 retention       > 60%                │
│  📈 D7 retention       > 35%                │
│  📈 D30 retention      > 20%                │
│                                             │
│  REVENUE METRICS (check weekly)             │
│  💰 MRR                Growing              │
│  💰 Conversion rate    > 4%                 │
│  💰 Trial-to-paid      > 40%               │
│  💰 Monthly churn      < 8%                 │
│                                             │
│  CONTENT METRICS (check monthly)            │
│  📚 Avg session time   10-20 min            │
│  📚 Avg quiz score     70-85%               │
│  📚 "Too easy" rate    < 5% of sessions     │
│  📚 Scene completion   > 60% start→finish   │
│                                             │
│  DANGER SIGNALS (act immediately)           │
│  🚨 D1 retention < 40%                      │
│  🚨 Crash rate > 1%                         │
│  🚨 Monthly spend > $100                    │
│  🚨 Conversion rate < 2%                    │
│  🚨 3+ 1-star reviews in a week             │
│                                             │
└─────────────────────────────────────────────┘
```

---

## 10. Implementation Priority for Claude Code

```
1. KodaLogger event calls at all touchpoints (Section 7)
   → This is the foundation — no data = no dashboard

2. Supabase tables, views, and materialized views (Section 6)
   → Storage for all the events

3. Daily email digest Edge Function (Section 1)
   → Your morning pulse check

4. Hidden admin panel in the app (Section 5)
   → Quick on-device checks

5. pg_cron jobs for view refresh and alerts (Section 6)
   → Keep materialized views fresh

6. Web dashboard (Section 2, Option B)
   → Weekend deep-dive tool (can build later)
```

The most important thing is step 1 — if the app doesn't log events, nothing else works. Start there and build upwards.
