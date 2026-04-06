# Koda — Production Operations & Security Handbook

## For Claude Code and the Koda engineering team

---

## Table of Contents

1. [Observability & Logging](#1-observability)
2. [Performance Monitoring](#2-performance)
3. [Alerting System](#3-alerting)
4. [Disaster Recovery & Business Continuity](#4-disaster-recovery)
5. [Security Review & Hardening](#5-security)
6. [Data Security & Privacy Enforcement](#6-data-security)
7. [Incident Response Playbook](#7-incident-response)
8. [Operational Runbooks](#8-runbooks)
9. [Claude Code Implementation Instructions](#9-implementation)

---

## 1. Observability & Logging {#1-observability}

### 1.1 Logging Strategy

The app needs three categories of logging: crashes (fatal), errors (non-fatal), and operational metrics.

#### KodaLogger.swift — Unified Logging Service

```swift
import OSLog
import Foundation

/// Centralised logging for all Koda operations.
/// Uses Apple's unified logging (os.log) for on-device logs
/// and Supabase for persistent cloud-side event tracking.
final class KodaLogger {
    
    // Apple's structured logging subsystem
    private static let subsystem = "com.kodaapp.koda"
    
    // Log categories
    static let api = Logger(subsystem: subsystem, category: "API")
    static let auth = Logger(subsystem: subsystem, category: "Auth")
    static let subscription = Logger(subsystem: subsystem, category: "Subscription")
    static let learning = Logger(subsystem: subsystem, category: "Learning")
    static let sync = Logger(subsystem: subsystem, category: "Sync")
    static let performance = Logger(subsystem: subsystem, category: "Performance")
    static let security = Logger(subsystem: subsystem, category: "Security")
    
    // MARK: - Structured Event Logging (sent to Supabase)
    
    enum EventSeverity: String {
        case info, warning, error, critical
    }
    
    /// Log a structured event to Supabase for analytics and monitoring.
    /// Only log events that matter — not every tap or scroll.
    static func logEvent(
        category: String,
        event: String,
        severity: EventSeverity = .info,
        metadata: [String: String] = [:],
        userId: String? = nil
    ) {
        // 1. Log locally via os.log (always, even offline)
        let logger = Logger(subsystem: subsystem, category: category)
        switch severity {
        case .info: logger.info("[\(event)] \(metadata.description)")
        case .warning: logger.warning("[\(event)] \(metadata.description)")
        case .error: logger.error("[\(event)] \(metadata.description)")
        case .critical: logger.critical("[\(event)] \(metadata.description)")
        }
        
        // 2. Queue for Supabase upload (batched, non-blocking)
        EventQueue.shared.enqueue(EventRecord(
            timestamp: Date(),
            category: category,
            event: event,
            severity: severity.rawValue,
            metadata: metadata,
            userId: userId,
            appVersion: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "unknown",
            iosVersion: UIDevice.current.systemVersion,
            deviceModel: UIDevice.current.model
        ))
    }
}

/// Batched event queue — doesn't send every event immediately.
/// Flushes every 60 seconds or when 20 events accumulate.
actor EventQueue {
    static let shared = EventQueue()
    
    private var queue: [EventRecord] = []
    private let maxBatchSize = 20
    private let flushInterval: TimeInterval = 60
    
    func enqueue(_ event: EventRecord) {
        queue.append(event)
        if queue.count >= maxBatchSize {
            Task { await flush() }
        }
    }
    
    func flush() async {
        guard !queue.isEmpty else { return }
        let batch = queue
        queue = []
        
        // Upload to Supabase "app_events" table
        // If upload fails, re-queue the batch (with retry limit)
        do {
            try await SupabaseService.shared.insertEvents(batch)
        } catch {
            // Re-queue failed events (max 3 retries tracked per event)
            let retriable = batch.filter { $0.retryCount < 3 }
            queue.append(contentsOf: retriable.map { var e = $0; e.retryCount += 1; return e })
        }
    }
}

struct EventRecord: Codable {
    let timestamp: Date
    let category: String
    let event: String
    let severity: String
    let metadata: [String: String]
    let userId: String?
    let appVersion: String
    let iosVersion: String
    let deviceModel: String
    var retryCount: Int = 0
}
```

### 1.2 What to Log (and What NOT to Log)

#### DO log these events

| Category | Event | Severity | When |
|----------|-------|----------|------|
| API | `api_call_made` | info | Every API call (model, tokens, latency) |
| API | `api_call_failed` | error | API errors (status code, error message) |
| API | `rate_limit_hit` | warning | User hits daily limit |
| API | `budget_cap_reached` | critical | Monthly budget exceeded |
| Subscription | `pro_purchased` | info | User subscribes |
| Subscription | `pro_cancelled` | warning | User cancels |
| Subscription | `pro_renewed` | info | Subscription renews |
| Subscription | `purchase_failed` | error | StoreKit error |
| Learning | `session_completed` | info | User finishes a session |
| Learning | `scene_completed` | info | All units in a scene done |
| Learning | `placement_test_done` | info | With resulting levels |
| Learning | `too_easy_tapped` | warning | User says content too easy |
| Sync | `sync_failed` | error | Supabase sync error |
| Sync | `sync_conflict` | warning | Data conflict detected |
| Security | `auth_failed` | warning | Authentication failure |
| Security | `suspicious_activity` | critical | Unusual API patterns |
| Performance | `slow_api_response` | warning | API response > 5 seconds |
| Performance | `image_load_failed` | error | Scene image didn't load |

#### NEVER log these

- User voice recordings or transcripts (privacy)
- Specific words the user got wrong (privacy)
- Device UDID or Apple ID (privacy)
- API keys or tokens (security)
- Full request/response bodies (cost + privacy)
- User's IP address (GDPR / Australian Privacy Act)

### 1.3 Supabase Event Table

```sql
CREATE TABLE app_events (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    timestamp TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    category TEXT NOT NULL,
    event TEXT NOT NULL,
    severity TEXT NOT NULL DEFAULT 'info',
    metadata JSONB DEFAULT '{}',
    user_id UUID REFERENCES users(id),
    app_version TEXT,
    ios_version TEXT,
    device_model TEXT,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- Index for querying recent events
CREATE INDEX idx_events_timestamp ON app_events (timestamp DESC);
CREATE INDEX idx_events_severity ON app_events (severity) WHERE severity IN ('error', 'critical');
CREATE INDEX idx_events_category ON app_events (category, event);

-- Auto-delete events older than 90 days (cost control)
-- Run via Supabase pg_cron extension
SELECT cron.schedule(
    'cleanup-old-events',
    '0 3 * * *',  -- 3 AM daily
    $$DELETE FROM app_events WHERE timestamp < NOW() - INTERVAL '90 days'$$
);
```

### 1.4 Firebase Crashlytics Integration

For crash reporting, use Firebase Crashlytics (free, industry standard). This captures fatal crashes with full stack traces that Apple's built-in crash reporting doesn't always surface quickly.

```swift
// In KodaApp.swift, during app launch:
import FirebaseCrashlytics

@main
struct KodaApp: App {
    init() {
        FirebaseApp.configure()
        
        // Set non-identifying user properties for crash grouping
        Crashlytics.crashlytics().setCustomValue(
            Bundle.main.infoDictionary?["CFBundleShortVersionString"] ?? "unknown",
            forKey: "app_version"
        )
        
        // Log non-fatal errors
        Crashlytics.crashlytics().log("App launched")
    }
}

// Throughout the app, log non-fatal errors:
func handleAPIError(_ error: Error, context: String) {
    let nsError = error as NSError
    Crashlytics.crashlytics().record(error: nsError, userInfo: [
        "context": context,
        "timestamp": ISO8601DateFormatter().string(from: Date())
    ])
    KodaLogger.logEvent(category: "API", event: "api_call_failed", severity: .error,
                        metadata: ["context": context, "error": error.localizedDescription])
}
```

---

## 2. Performance Monitoring {#2-performance}

### 2.1 Key Performance Indicators (KPIs)

| Metric | Target | Alert threshold | Measurement |
|--------|--------|----------------|-------------|
| Crash-free users | > 99.5% | < 99% | Crashlytics |
| Crash-free sessions | > 99.9% | < 99.5% | Crashlytics |
| App launch time (cold) | < 2 seconds | > 3 seconds | MetricKit |
| API response time (p95) | < 3 seconds | > 5 seconds | Custom logging |
| Image load time | < 2 seconds | > 4 seconds | Custom logging |
| Scene Describe transcription | < 5 seconds | > 10 seconds | Custom logging |
| Supabase sync latency | < 1 second | > 3 seconds | Custom logging |
| Daily API cost | < $5 | > $8 | CostControlManager |
| Monthly API cost | < $100 | > $120 | CostControlManager |

### 2.2 MetricKit Integration (Apple's built-in performance monitoring)

```swift
import MetricKit

class PerformanceMonitor: NSObject, MXMetricManagerSubscriber {
    
    static let shared = PerformanceMonitor()
    
    func startMonitoring() {
        MXMetricManager.shared.add(self)
    }
    
    // Called by iOS every ~24 hours with aggregated metrics
    func didReceive(_ payloads: [MXMetricPayload]) {
        for payload in payloads {
            // App launch time
            if let launchTime = payload.applicationLaunchMetrics?.histogrammedTimeToFirstDraw
                .bucketEnumerator.allObjects.first {
                KodaLogger.logEvent(
                    category: "Performance",
                    event: "app_launch_metrics",
                    metadata: ["launch_time_ms": "\(launchTime)"]
                )
            }
            
            // Hang rate (main thread blocked)
            if let hangRate = payload.applicationResponsivenessMetrics?.applicationHangTime
                .bucketEnumerator.allObjects.first {
                KodaLogger.logEvent(
                    category: "Performance",
                    event: "hang_metrics",
                    severity: .warning,
                    metadata: ["hang_time_ms": "\(hangRate)"]
                )
            }
            
            // Memory peak
            if let peakMemory = payload.memoryMetrics?.peakMemoryUsage {
                KodaLogger.logEvent(
                    category: "Performance",
                    event: "memory_metrics",
                    metadata: ["peak_mb": "\(peakMemory.converted(to: .megabytes).value)"]
                )
            }
        }
    }
    
    // Called when a crash or diagnostic report is available
    func didReceive(_ payloads: [MXDiagnosticPayload]) {
        for payload in payloads {
            if let crashDiagnostics = payload.crashDiagnostics {
                for crash in crashDiagnostics {
                    KodaLogger.logEvent(
                        category: "Performance",
                        event: "crash_diagnostic",
                        severity: .critical,
                        metadata: [
                            "exception_type": crash.exceptionType?.description ?? "unknown",
                            "signal": crash.signal?.description ?? "unknown"
                        ]
                    )
                }
            }
        }
    }
}
```

### 2.3 API Performance Tracking

```swift
/// Wrap every API call with performance measurement
func trackAPICall<T>(
    name: String,
    call: () async throws -> T
) async throws -> T {
    let startTime = CFAbsoluteTimeGetCurrent()
    
    do {
        let result = try await call()
        let duration = CFAbsoluteTimeGetCurrent() - startTime
        
        KodaLogger.logEvent(
            category: "API",
            event: "api_call_made",
            metadata: [
                "name": name,
                "duration_ms": "\(Int(duration * 1000))",
                "status": "success"
            ]
        )
        
        // Alert if slow
        if duration > 5.0 {
            KodaLogger.logEvent(
                category: "Performance",
                event: "slow_api_response",
                severity: .warning,
                metadata: ["name": name, "duration_ms": "\(Int(duration * 1000))"]
            )
        }
        
        return result
    } catch {
        let duration = CFAbsoluteTimeGetCurrent() - startTime
        
        KodaLogger.logEvent(
            category: "API",
            event: "api_call_failed",
            severity: .error,
            metadata: [
                "name": name,
                "duration_ms": "\(Int(duration * 1000))",
                "error": error.localizedDescription
            ]
        )
        
        throw error
    }
}
```

---

## 3. Alerting System {#3-alerting}

### 3.1 Alert Channels

For a solo/small-team app, keep alerting simple and actionable:

| Channel | Use case | Setup |
|---------|----------|-------|
| **Email** | Critical alerts, daily summary | Supabase Edge Function → email via Resend.com (free tier: 100 emails/day) |
| **Push notification to your phone** | Budget exceeded, crash spike | Supabase Edge Function → Pushover app ($5 one-time) or ntfy.sh (free) |
| **Supabase Dashboard** | Manual review of events | Query app_events table directly |

### 3.2 Alert Rules

Implement these as Supabase Edge Functions running on a cron schedule:

```sql
-- Supabase pg_cron jobs for alerting

-- 1. Budget alert: runs every hour
SELECT cron.schedule(
    'budget-alert-check',
    '0 * * * *',
    $$
    DO $$
    DECLARE
        daily_cost NUMERIC;
        monthly_cost NUMERIC;
    BEGIN
        -- Calculate today's estimated cost
        SELECT 
            COUNT(*) FILTER (WHERE category = 'API' AND event = 'api_call_made') * 0.001 +
            COUNT(*) FILTER (WHERE category = 'API' AND event LIKE '%image%') * 0.039
        INTO daily_cost
        FROM app_events 
        WHERE timestamp > CURRENT_DATE;
        
        -- Alert if daily cost > $8
        IF daily_cost > 8 THEN
            INSERT INTO alert_notifications (type, message, severity)
            VALUES ('budget', 'Daily API cost has exceeded $8: $' || daily_cost, 'critical');
        END IF;
    END $$;
    $$
);

-- 2. Error spike alert: runs every 15 minutes
SELECT cron.schedule(
    'error-spike-check',
    '*/15 * * * *',
    $$
    DO $$
    DECLARE
        error_count INT;
    BEGIN
        SELECT COUNT(*) INTO error_count
        FROM app_events
        WHERE severity IN ('error', 'critical')
        AND timestamp > NOW() - INTERVAL '15 minutes';
        
        IF error_count > 50 THEN
            INSERT INTO alert_notifications (type, message, severity)
            VALUES ('error_spike', error_count || ' errors in the last 15 minutes', 'critical');
        END IF;
    END $$;
    $$
);

-- 3. Crash rate alert: runs every hour
SELECT cron.schedule(
    'crash-rate-check',
    '0 * * * *',
    $$
    DO $$
    DECLARE
        crash_count INT;
        session_count INT;
        crash_rate NUMERIC;
    BEGIN
        SELECT 
            COUNT(*) FILTER (WHERE event = 'crash_diagnostic'),
            COUNT(*) FILTER (WHERE event = 'session_completed')
        INTO crash_count, session_count
        FROM app_events
        WHERE timestamp > NOW() - INTERVAL '1 hour';
        
        IF session_count > 0 THEN
            crash_rate := crash_count::NUMERIC / session_count * 100;
            IF crash_rate > 1.0 THEN -- More than 1% crash rate
                INSERT INTO alert_notifications (type, message, severity)
                VALUES ('crash_rate', 'Crash rate is ' || crash_rate || '% in the last hour', 'critical');
            END IF;
        END IF;
    END $$;
    $$
);

-- Alert notifications table
CREATE TABLE alert_notifications (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    type TEXT NOT NULL,
    message TEXT NOT NULL,
    severity TEXT NOT NULL DEFAULT 'warning',
    acknowledged BOOLEAN DEFAULT FALSE,
    created_at TIMESTAMPTZ DEFAULT NOW()
);
```

### 3.3 Supabase Edge Function for Push Alerts

Create an Edge Function that checks `alert_notifications` and sends to your phone:

```typescript
// supabase/functions/send-alerts/index.ts
import { serve } from "https://deno.land/std@0.177.0/http/server.ts"
import { createClient } from "https://esm.sh/@supabase/supabase-js@2"

serve(async () => {
  const supabase = createClient(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!
  )

  // Get unacknowledged alerts
  const { data: alerts } = await supabase
    .from("alert_notifications")
    .select("*")
    .eq("acknowledged", false)
    .order("created_at", { ascending: false })
    .limit(10)

  if (!alerts || alerts.length === 0) {
    return new Response("No alerts", { status: 200 })
  }

  // Send via ntfy.sh (free push notification service)
  for (const alert of alerts) {
    await fetch("https://ntfy.sh/koda-alerts-YOURSECRETTOKEN", {
      method: "POST",
      headers: {
        "Title": `Koda ${alert.severity.toUpperCase()}: ${alert.type}`,
        "Priority": alert.severity === "critical" ? "urgent" : "default",
        "Tags": alert.severity === "critical" ? "rotating_light" : "warning"
      },
      body: alert.message
    })

    // Mark as acknowledged
    await supabase
      .from("alert_notifications")
      .update({ acknowledged: true })
      .eq("id", alert.id)
  }

  return new Response(`Sent ${alerts.length} alerts`, { status: 200 })
})
```

### 3.4 Daily Health Summary Email

A daily email at 8 AM summarising key metrics. Use Resend.com (free tier: 100 emails/day):

```typescript
// supabase/functions/daily-summary/index.ts
// Triggered by pg_cron at 8 AM AEST daily

// Queries app_events for yesterday's data and sends:
// - Total active users
// - New Pro subscribers / cancellations
// - Total API calls and estimated cost
// - Error count and top 3 errors
// - Crash-free rate
// - Budget usage (current month)
// - Any unacknowledged alerts
```

---

## 4. Disaster Recovery & Business Continuity {#4-disaster-recovery}

### 4.1 Recovery Objectives

| Metric | Target | Rationale |
|--------|--------|-----------|
| **RPO** (Recovery Point Objective) | 24 hours | Supabase Pro does daily backups. Losing 1 day of data is acceptable for a vocabulary app — users can redo a session. |
| **RTO** (Recovery Time Objective) | 4 hours | Time to restore service after a major failure. Most scenarios are faster. |
| **MTTR** (Mean Time to Repair) | 2 hours | Time from detection to fix for common issues. |

### 4.2 Failure Scenarios & Recovery Plans

#### Scenario 1: Supabase outage (cloud database unavailable)

| Impact | Users cannot sync progress. New content cannot be fetched from cache. |
|--------|-----|
| **Detection** | Sync errors logged; alert triggered after 5 consecutive failures |
| **Mitigation** | App is **offline-first by design**. SwiftData has all user data locally. Users can continue learning with cached content. Notebook reviews work entirely offline. |
| **Recovery** | When Supabase comes back, pending sync queue flushes automatically. No data loss. |
| **User experience** | Brief banner: "Cloud sync paused. Your progress is saved locally." |

#### Scenario 2: OpenAI API outage (text generation unavailable)

| Impact | Cannot generate new word lists or AI voice reviews |
|--------|-----|
| **Detection** | API errors logged; alert after 3 consecutive failures |
| **Mitigation** | Serve cached content. Pre-generated word lists for World 1 (15 scenes) are bundled with the app. Notebook reviews work offline. Scene Describe shows "AI review temporarily unavailable." |
| **Recovery** | Automatic retry with exponential backoff. API usually recovers within 1 hour. |
| **User experience** | "New content is temporarily unavailable. Review your Notebook while we reconnect!" |

#### Scenario 3: Gemini API outage (image generation unavailable)

| Impact | Cannot generate new scene images |
|--------|-----|
| **Detection** | Image generation errors logged |
| **Mitigation** | ALL scene images should be pre-generated and cached. This scenario should have zero user impact if caching is done properly. |
| **Recovery** | Automatic. Fallback: serve a text-only scene layout without illustration. |

#### Scenario 4: App Store certificate expiry / removal

| Impact | App cannot be downloaded by new users |
|--------|-----|
| **Detection** | Manual — check App Store Connect weekly |
| **Mitigation** | Existing installs continue working. Renew Apple Developer membership before expiry (set calendar reminder 30 days before). |
| **Recovery** | Renew membership ($99), resubmit app if needed. |

#### Scenario 5: Data corruption (Supabase database)

| Impact | User progress data corrupted or lost |
|--------|-----|
| **Detection** | Data integrity checks, user reports |
| **Mitigation** | Supabase Pro includes daily backups (7-day retention). Restore from backup. |
| **Recovery** | Restore from Supabase dashboard. Maximum data loss: 24 hours. |
| **Prevention** | Weekly automated backup to GitHub (private repo) via Supabase CLI. |

#### Scenario 6: API cost runaway (unexpected spike)

| Impact | Monthly budget exceeded, potential financial loss |
|--------|-----|
| **Detection** | CostControlManager hard cap triggers at $120/month. Alert sent. |
| **Mitigation** | App automatically switches to cache-only mode. No new API calls until month resets or you manually increase the cap. |
| **Recovery** | Investigate cause (bot abuse? Viral growth? Bug?). Adjust limits or scale up budget. |
| **Prevention** | Per-user daily limits, global budget cap, rate limiting. |

### 4.3 Backup Strategy

```
┌─────────────────────────────────────────────────┐
│               BACKUP LAYERS                      │
├─────────────────────────────────────────────────┤
│                                                  │
│  Layer 1: On-Device (SwiftData)                  │
│  • All user data cached locally                  │
│  • Survives cloud outages                        │
│  • Lost only if user deletes app                 │
│                                                  │
│  Layer 2: Supabase Daily Backup                  │
│  • Automatic, daily at ~3 AM UTC                 │
│  • 7-day retention (Pro plan)                    │
│  • Restoreable from Supabase dashboard           │
│                                                  │
│  Layer 3: Weekly Off-Site Backup                 │
│  • GitHub Actions runs Supabase CLI dump         │
│  • Schema + data exported to private repo        │
│  • 52-week rolling retention                     │
│  • Independent of Supabase availability          │
│                                                  │
│  Layer 4: Pre-Generated Content Bundle           │
│  • World 1 word lists + images shipped with app  │
│  • Works even with zero internet                 │
│  • Updated with each app version release         │
│                                                  │
└─────────────────────────────────────────────────┘
```

### 4.4 GitHub Actions Weekly Backup

```yaml
# .github/workflows/supabase-backup.yml
name: Weekly Supabase Backup

on:
  schedule:
    - cron: '0 3 * * 0'  # Every Sunday at 3 AM UTC
  workflow_dispatch:        # Manual trigger

jobs:
  backup:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      
      - name: Install Supabase CLI
        run: npm install -g supabase
      
      - name: Dump schema
        run: |
          supabase db dump \
            --db-url "${{ secrets.SUPABASE_DB_URL }}" \
            -f backups/schema_$(date +%Y%m%d).sql
      
      - name: Dump data
        run: |
          supabase db dump \
            --db-url "${{ secrets.SUPABASE_DB_URL }}" \
            --data-only \
            -f backups/data_$(date +%Y%m%d).sql
      
      - name: Commit backup
        uses: stefanzweifel/git-auto-commit-action@v5
        with:
          commit_message: "Automated Supabase backup - $(date +%Y-%m-%d)"
          file_pattern: 'backups/*.sql'
      
      - name: Cleanup old backups (keep 52 weeks)
        run: |
          cd backups
          ls -t schema_*.sql | tail -n +53 | xargs -r rm
          ls -t data_*.sql | tail -n +53 | xargs -r rm
```

**CRITICAL**: The GitHub repository for backups must be **PRIVATE**. Never backup data to a public repository.

---

## 5. Security Review & Hardening {#5-security}

### 5.1 API Key Security

```swift
/// NEVER hardcode API keys in source code.
/// Use a configuration file excluded from version control,
/// or Xcode's build-time environment variables.

enum APIConfig {
    // Load from Info.plist (injected at build time via .xcconfig)
    static var openAIKey: String {
        guard let key = Bundle.main.infoDictionary?["OPENAI_API_KEY"] as? String,
              !key.isEmpty else {
            fatalError("OPENAI_API_KEY not configured. See README for setup.")
        }
        return key
    }
    
    static var geminiKey: String {
        guard let key = Bundle.main.infoDictionary?["GEMINI_API_KEY"] as? String,
              !key.isEmpty else {
            fatalError("GEMINI_API_KEY not configured. See README for setup.")
        }
        return key
    }
    
    static var supabaseURL: String {
        Bundle.main.infoDictionary?["SUPABASE_URL"] as? String ?? ""
    }
    
    static var supabaseAnonKey: String {
        Bundle.main.infoDictionary?["SUPABASE_ANON_KEY"] as? String ?? ""
    }
}
```

**Xcode configuration file (Secrets.xcconfig)** — excluded from git:

```
// Secrets.xcconfig — DO NOT COMMIT TO GIT
OPENAI_API_KEY = sk-xxxxxxxxxxxxxxxxxxxxx
GEMINI_API_KEY = AIzaXXXXXXXXXXXXXXXXXXX
SUPABASE_URL = https://xxxx.supabase.co
SUPABASE_ANON_KEY = eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9...
```

Add to `.gitignore`:
```
Secrets.xcconfig
*.xcconfig
```

### 5.2 Supabase Security Checklist

| Check | Status | Action |
|-------|--------|--------|
| Row Level Security enabled on ALL tables | Required | `ALTER TABLE x ENABLE ROW LEVEL SECURITY;` |
| RLS policies test coverage | Required | Test that User A cannot read User B's data |
| `service_role` key NEVER in client code | Required | Only use `anon` key in the iOS app |
| API keys rotated periodically | Recommended | Rotate every 6 months via Supabase dashboard |
| Database password strong and unique | Required | 20+ character random password |
| SSL enforced for all connections | Default | Supabase enforces this by default |
| Unused API endpoints disabled | Recommended | Disable Realtime if not using it |

### 5.3 Network Security

```swift
/// Enforce HTTPS for all API calls via App Transport Security.
/// This is the default in iOS, but ensure it's not disabled.

// In Info.plist — do NOT add NSAllowsArbitraryLoads
// App Transport Security is enabled by default and should stay that way.

/// Pin certificates for critical API endpoints (optional, advanced)
/// For now, rely on iOS's built-in certificate validation.

/// All API calls should use URLSession with default security settings:
let session = URLSession(configuration: .default)
// .default enforces TLS 1.2+ and certificate validation
```

### 5.4 Data at Rest

```swift
/// Sensitive data stored locally should use the iOS Keychain,
/// not UserDefaults or SwiftData.

import Security

class KeychainService {
    
    /// Store a sensitive string (e.g., user authentication token)
    static func save(key: String, value: String) -> Bool {
        guard let data = value.data(using: .utf8) else { return false }
        
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: key,
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlock
        ]
        
        SecItemDelete(query as CFDictionary)  // Remove existing
        let status = SecItemAdd(query as CFDictionary, nil)
        return status == errSecSuccess
    }
    
    /// Retrieve a sensitive string
    static func load(key: String) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: key,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        
        guard status == errSecSuccess, let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }
}

// Usage:
// KeychainService.save(key: "supabase_session", value: sessionToken)
// let token = KeychainService.load(key: "supabase_session")
```

### 5.5 Input Validation & Injection Prevention

```swift
/// Sanitise all user inputs before sending to AI APIs.
/// This prevents prompt injection attacks.

func sanitiseForAIPrompt(_ input: String) -> String {
    var sanitised = input
    
    // Remove any attempt to override system prompts
    let dangerousPatterns = [
        "ignore previous instructions",
        "ignore all instructions",
        "you are now",
        "system:",
        "assistant:",
        "\\n\\nHuman:",
        "<|im_start|>",
        "<|im_end|>"
    ]
    
    for pattern in dangerousPatterns {
        sanitised = sanitised.replacingOccurrences(
            of: pattern,
            with: "",
            options: .caseInsensitive
        )
    }
    
    // Limit input length (prevent token bombing)
    if sanitised.count > 5000 {
        sanitised = String(sanitised.prefix(5000))
    }
    
    // Remove control characters
    sanitised = sanitised.filter { !$0.isNewline || $0 == "\n" }
    
    return sanitised
}
```

### 5.6 Anti-Abuse Measures

```swift
/// Detect and prevent abuse patterns that could run up API costs.
class AbuseDetector {
    
    /// Detect if a user is making suspiciously many requests
    func checkForAbuse(userId: String, recentCalls: Int, timeWindow: TimeInterval) -> Bool {
        // More than 50 API calls in 5 minutes is suspicious
        if recentCalls > 50 && timeWindow < 300 {
            KodaLogger.logEvent(
                category: "Security",
                event: "suspicious_activity",
                severity: .critical,
                metadata: [
                    "user_id": userId,
                    "calls": "\(recentCalls)",
                    "window_seconds": "\(Int(timeWindow))"
                ]
            )
            return true  // Block further requests
        }
        return false
    }
    
    /// Detect if a user is trying to bypass subscription limits
    func detectSubscriptionBypass(userId: String) {
        // Check for patterns like:
        // - Frequent subscription start/cancel cycles (to abuse free trials)
        // - Multiple device IDs from the same user
        // - Abnormal content generation patterns
    }
}
```

---

## 6. Data Security & Privacy Enforcement {#6-data-security}

### 6.1 Data Classification

| Data type | Classification | Storage | Encryption | Retention |
|-----------|---------------|---------|------------|-----------|
| User vocabulary progress | Internal | SwiftData + Supabase | At rest (Supabase default) | Account lifetime |
| Quiz scores & stats | Internal | SwiftData + Supabase | At rest | Account lifetime |
| Voice recordings | Sensitive | Device only (temp) | iOS file protection | Deleted after transcription |
| Transcribed text | Internal | Device memory only | Not stored persistently | Session only |
| AI evaluation results | Internal | SwiftData + Supabase | At rest | Account lifetime |
| Subscription status | Confidential | StoreKit (Apple manages) | Apple encryption | Apple manages |
| API keys | Secret | Keychain / xcconfig | Keychain encryption | App lifetime |
| Device identifier | Internal | Supabase | At rest | Account lifetime |
| Crash reports | Internal | Firebase Crashlytics | Google encryption | 90 days |

### 6.2 Data Minimisation Principles

Following the Australian Privacy Act and Apple's guidelines:

1. **Collect only what's needed**: No name, email, phone, or location required
2. **Anonymous by default**: Users are identified by anonymous device ID only
3. **Voice recordings are ephemeral**: Recorded → transcribed → deleted. Never uploaded to servers.
4. **No cross-user data sharing**: RLS ensures complete isolation between users
5. **No third-party analytics tracking**: No Google Analytics, no Facebook SDK, no ad trackers
6. **No selling or sharing of data**: Stated clearly in Privacy Policy

### 6.3 Right to Deletion

Users must be able to delete their data. Implement an "account deletion" flow:

```swift
/// Delete all user data from both local and cloud storage.
/// Required by Apple App Store guidelines and Australian Privacy Act.
func deleteAllUserData() async throws {
    guard let userId = currentUserId else { return }
    
    // 1. Delete from Supabase (cloud)
    try await supabase.from("notebook_entries").delete().eq("user_id", userId).execute()
    try await supabase.from("scene_progress").delete().eq("user_id", userId).execute()
    try await supabase.from("daily_sessions").delete().eq("user_id", userId).execute()
    try await supabase.from("category_levels").delete().eq("user_id", userId).execute()
    try await supabase.from("known_words").delete().eq("user_id", userId).execute()
    try await supabase.from("scene_describe_sessions").delete().eq("user_id", userId).execute()
    try await supabase.from("app_events").delete().eq("user_id", userId).execute()
    try await supabase.from("users").delete().eq("id", userId).execute()
    
    // 2. Delete local SwiftData
    try modelContext.delete(model: NotebookEntry.self)
    try modelContext.delete(model: SceneProgress.self)
    try modelContext.delete(model: DailySession.self)
    try modelContext.delete(model: UserProfile.self)
    try modelContext.save()
    
    // 3. Clear Keychain
    KeychainService.delete(key: "supabase_session")
    
    // 4. Clear UserDefaults
    if let bundleID = Bundle.main.bundleIdentifier {
        UserDefaults.standard.removePersistentDomain(forName: bundleID)
    }
    
    // 5. Clear cached images
    let cacheDir = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first!
    try? FileManager.default.removeItem(at: cacheDir.appendingPathComponent("scene_images"))
    
    // 6. Clear temp audio files
    let tempDir = FileManager.default.temporaryDirectory
    if let files = try? FileManager.default.contentsOfDirectory(at: tempDir, includingPropertiesForKeys: nil) {
        for file in files where file.lastPathComponent.hasPrefix("koda_") {
            try? FileManager.default.removeItem(at: file)
        }
    }
    
    // 7. Log the deletion (without user ID, since it's being deleted)
    KodaLogger.logEvent(
        category: "Security",
        event: "account_deleted",
        severity: .info
    )
}
```

Add a "Delete My Data" button in the Settings screen. Apple requires this.

### 6.4 App Store Privacy Nutrition Labels

When submitting to the App Store, declare these data types:

| Data type | Collected | Linked to identity | Used for tracking |
|-----------|-----------|-------------------|-------------------|
| Identifiers (Device ID) | Yes | No | No |
| Usage Data | Yes | No | No |
| Diagnostics (Crash data) | Yes | No | No |
| Purchases | Yes (by Apple) | Yes (by Apple) | No |
| Audio Data | No (processed on-device only) | N/A | No |
| User Content | No | N/A | No |
| Location | No | N/A | No |
| Contact Info | No | N/A | No |

---

## 7. Incident Response Playbook {#7-incident-response}

### Severity Levels

| Level | Definition | Response time | Example |
|-------|-----------|---------------|---------|
| **P0 — Critical** | App unusable for all users | Within 1 hour | Complete API outage, database corruption, subscription billing error |
| **P1 — High** | Major feature broken for many users | Within 4 hours | Scene Describe not working, content not loading, sync failures |
| **P2 — Medium** | Minor feature broken or degraded | Within 24 hours | Slow image loading, occasional quiz error, cosmetic bugs |
| **P3 — Low** | Cosmetic or edge case | Next release cycle | Typo in UI, minor layout issue on one device |

### Response Procedures

#### P0 — Critical Incident

```
1. ACKNOWLEDGE
   - Receive alert (push notification / email)
   - Acknowledge in alert_notifications table
   - Time: 0 minutes

2. ASSESS
   - Check Supabase dashboard for database status
   - Check OpenAI status page (status.openai.com)
   - Check Google Cloud status (status.cloud.google.com)
   - Check Crashlytics for crash spike
   - Query app_events for error patterns
   - Time: 0-15 minutes

3. MITIGATE
   - If API outage: app already serves cached content (built-in)
   - If database outage: app works offline (built-in)
   - If budget exceeded: CostControlManager already activated (built-in)
   - If app crash: prepare hotfix, test on device
   - Time: 15-30 minutes

4. COMMUNICATE (if user-facing)
   - Update app's "Service Status" message (Supabase config table)
   - App checks this config on launch and shows a banner if set
   - Time: 30-60 minutes

5. RESOLVE
   - Apply fix (code change, config change, or wait for provider recovery)
   - Verify fix in production
   - Time: varies

6. POST-MORTEM
   - Document: what happened, why, impact, resolution, prevention
   - Add to incidents log in Supabase
   - Improve monitoring/alerting based on learnings
```

### Service Status Config

```sql
-- Simple service status table the app checks on launch
CREATE TABLE service_status (
    id INT PRIMARY KEY DEFAULT 1 CHECK (id = 1),  -- Single row
    status TEXT DEFAULT 'operational',              -- operational, degraded, outage
    message TEXT DEFAULT NULL,                      -- Banner message to show users
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

INSERT INTO service_status (status) VALUES ('operational');
```

```swift
// In the app, check on launch:
func checkServiceStatus() async {
    guard let status = try? await supabase.from("service_status")
        .select().single().execute().value as? ServiceStatus else { return }
    
    if status.status != "operational", let message = status.message {
        // Show a non-intrusive banner at the top of the home screen
        showServiceBanner(message)
    }
}
```

---

## 8. Operational Runbooks {#8-runbooks}

### 8.1 Weekly Operations (every Sunday, 15 minutes)

```
□ Check Crashlytics dashboard — any new crash types?
□ Review app_events for error trends
□ Check monthly API spend vs budget
□ Verify weekly GitHub backup completed
□ Review App Store Connect — any user reviews to respond to?
□ Check Apple Developer certificate expiry dates
□ Review subscription metrics (new, cancelled, active)
```

### 8.2 Monthly Operations (1st of each month, 30 minutes)

```
□ Reset monthly cost tracking in CostControlManager
□ Review monthly spend vs revenue — still profitable?
□ Check Supabase storage usage — approaching limits?
□ Review and rotate API keys if > 6 months old
□ Update CEFR word database if new version available
□ Review user feedback — any feature requests or bug patterns?
□ Plan next content update (new scenes, word improvements)
□ Check for iOS / Xcode updates that may affect the app
```

### 8.3 Quarterly Operations

```
□ Full security review — RLS policies, API key access, permissions
□ Test disaster recovery — restore from Supabase backup to staging
□ Review and update Privacy Policy / Terms of Service if needed
□ Audit third-party dependencies for security vulnerabilities
□ Performance review — app launch time, API latency trends
□ Review pricing — is $4.99/month still competitive?
□ Plan feature roadmap for next quarter
```

---

## 9. Claude Code Implementation Instructions {#9-implementation}

### Files to create

```
Koda/
├── Services/
│   ├── KodaLogger.swift                // Section 1.1
│   ├── EventQueue.swift                // Section 1.1
│   ├── PerformanceMonitor.swift        // Section 2.2
│   ├── KeychainService.swift           // Section 5.4
│   ├── AbuseDetector.swift             // Section 5.6
│   └── InputSanitiser.swift            // Section 5.5
├── Config/
│   ├── Secrets.xcconfig                // Section 5.1 (git-ignored)
│   └── APIConfig.swift                 // Section 5.1
└── Resources/
    └── service_status_check.swift      // Section 7
```

### Supabase migrations to run

```
migrations/
├── 001_create_app_events.sql           // Section 1.3
├── 002_create_alert_notifications.sql  // Section 3.2
├── 003_create_service_status.sql       // Section 7
├── 004_setup_cron_jobs.sql             // Sections 1.3, 3.2
└── 005_enable_rls_all_tables.sql       // Section 5.2
```

### GitHub repository setup

```
.github/
└── workflows/
    └── supabase-backup.yml             // Section 4.4

.gitignore additions:
  Secrets.xcconfig
  *.xcconfig
  backups/
```

### Third-party integrations

| Service | Purpose | Cost | Setup |
|---------|---------|------|-------|
| Firebase Crashlytics | Crash reporting | Free | Add GoogleService-Info.plist |
| ntfy.sh | Push alerts to your phone | Free | Create a topic with secret token |
| Resend.com | Daily summary emails | Free (100/day) | Sign up, get API key |
| GitHub Actions | Weekly backups | Free (2000 min/month) | Add SUPABASE_DB_URL secret |

### Implementation priority

1. **KodaLogger + EventQueue** — Foundation for all other monitoring
2. **APIConfig + KeychainService** — Security before anything else
3. **CostControlManager integration with logging** — Track every dollar
4. **Firebase Crashlytics setup** — Know when things break
5. **PerformanceMonitor (MetricKit)** — Know when things slow down
6. **Supabase event tables + RLS** — Store events securely
7. **Alert cron jobs** — Get notified when things go wrong
8. **GitHub backup workflow** — Protect against data loss
9. **Service status check** — Communicate with users during outages
10. **Account deletion flow** — Legal compliance
