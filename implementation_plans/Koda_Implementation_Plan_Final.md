# Koda — Implementation Plan (Final)
## A Visual, Scene-Based English Vocabulary App for iOS

---

## 1. Product Vision

**Koda** helps advanced English speakers fill everyday vocabulary gaps through immersive, real-life visual scenes. Unlike traditional vocabulary apps that drill random word lists, Koda places words in contextual scenes (a fish market, a Sunday BBQ, a cocktail bar) so your brain connects words to vivid, memorable images.

**Target User:** Advanced English speakers (living overseas, professional fluency) who lack daily-life vocabulary depth — cooking methods, ingredients, sports terminology, small talk topics, Australian slang.

**Core Philosophy:**
- Learn words *in context*, not in isolation
- Visual-first — every word lives inside a scene you can picture
- Word roots & families — connect related words through shared etymology
- Gaming progression — Candy Crush-style map, streaks, stars, energy system
- Spaced repetition — the Notebook ensures long-term retention
- Dual example sentences — daily life + PM/workplace context
- 10-20 minutes/day, ~20 new words/day (adjustable)

---

## 2. Monetization Model (Future-Proof Freemium)

Inspired by Duolingo's model: charge for convenience, not content.

### Free Tier
- Full access to ALL learning content (scenes, words, quizzes)
- **5 Energy points per day** (1 energy = 1 learning unit or review session)
- Energy regenerates: +1 every 4 hours, capped at 5
- Ads between sessions (non-intrusive, skippable after 5s)
- Basic notebook review
- Limited to 1 world unlocked at a time

### Premium Tier ("Koda Pro") — Target $6.99/mo or $49.99/yr
- **Unlimited energy** — learn as much as you want
- **Ad-free** experience
- **All worlds unlocked** simultaneously
- **Advanced notebook features**: custom review schedules, export to Anki
- **Streak freeze bank** (up to 5, vs 2 for free)
- **Offline mode**: download scenes for offline learning
- **AI conversation practice**: chat in scene context (future)
- **Priority content**: new scenes released to Pro users first
- **Detailed analytics**: weekly progress reports, weakness analysis

### In-App Purchases
- **Extra energy**: Buy 5 energy for $0.99 (impulse purchase)
- **Streak repair**: $1.99 to restore a broken streak
- **Scene packs**: Themed bundles (e.g., "Melbourne Local" pack) — $2.99 each

### Architecture for Monetization
```swift
// Monetization is built into the data model from day 1
struct UserSubscription {
    var tier: SubscriptionTier      // .free, .pro
    var energy: Int                  // Current energy (free: max 5)
    var maxEnergy: Int               // Free: 5, Pro: unlimited (999)
    var energyRegenRate: TimeInterval // 4 hours for free
    var lastEnergyRegen: Date
    var streakFreezes: Int           // Free: max 2, Pro: max 5
    var adsEnabled: Bool             // true for free, false for pro
    var offlineEnabled: Bool         // false for free, true for pro
    var expirationDate: Date?        // nil = free, date = pro expiry
}

enum SubscriptionTier: String, Codable {
    case free
    case pro
}
```

### StoreKit 2 Integration
- Use StoreKit 2 (native Swift) for subscriptions and IAP
- Receipt validation via Supabase Edge Functions
- Entitlement management synced to cloud
- Designed for App Store submission when ready

**Key Principle:** The free experience must be genuinely useful. Energy limits create healthy pacing (prevents burnout) while giving Pro a clear value prop. Content is NEVER paywalled.

---

## 3. App Architecture Overview

```
┌─────────────────────────────────────────────────────┐
│                   Koda iOS App                 │
│              (Swift 5.9+ / SwiftUI / iOS 18+)        │
├─────────────────────────────────────────────────────┤
│  UI Layer              │  Data Layer                  │
│  ─────────             │  ──────────                  │
│  • Scene Map View      │  • SwiftData (local cache)   │
│  • Learning Flow       │  • Supabase (cloud sync)     │
│  • Drag & Drop Test    │  • Image Cache (on-device)   │
│  • Quiz Engine         │  • UserDefaults (settings)    │
│  • Notebook            │  • StoreKit 2 (IAP/subs)     │
│  • Slang Game          │                              │
│  • Name Match Games    │                              │
│  • Stats/Streaks       │                              │
├─────────────────────────────────────────────────────┤
│  API Services                                        │
│  ─────────────                                       │
│  • ChatAnywhere (gpt-4.1-nano) — text generation     │
│  • Google AI Studio (Gemini Flash) — scene images     │
│  • iOS AVSpeechSynthesizer — pronunciation            │
│  Rate Limiter: Hard cap at 180 calls/day (buffer 20)  │
├─────────────────────────────────────────────────────┤
│  Background Services                                  │
│  ────────────────────                                 │
│  • Content Pre-fetcher (next day's content)           │
│  • Spaced Repetition Scheduler                        │
│  • Streak Tracker + Energy Manager                    │
│  • Local Notification Manager                         │
│  • API Rate Limit Monitor                             │
└─────────────────────────────────────────────────────┘
```

### Tech Stack

| Component | Technology | Rationale |
|-----------|-----------|-----------|
| Language | Swift 5.9+ | Native iOS, best performance |
| UI Framework | SwiftUI | Modern, declarative, fast iteration |
| Min iOS Target | **iOS 17.0** | Broad compatibility (iPhone XS+), SwiftData support |
| Local Storage | SwiftData | Apple's modern persistence, works offline |
| Cloud Sync | Supabase (PostgreSQL) | Generous free tier, Swift SDK, real-time sync |
| Text AI | gpt-4.1-nano via ChatAnywhere | Free 200 calls/day, OpenAI-compatible |
| Image AI | Gemini 2.5 Flash Image via Google AI Studio | Free 1,500 images/day |
| TTS | AVSpeechSynthesizer | Built-in, free, works offline |
| Payments | StoreKit 2 | Native, modern Swift API |
| Notifications | UNUserNotificationCenter | Local notifications |
| Deployment | Xcode → iPhone (free account) | Share via Ad Hoc when needed |

### Device Compatibility
- **Min iOS**: 17.0 (supports iPhone XS and later)
- **Tested on**: iOS 26.3 (your iPhone 15 Pro)
- **Sharing with friends**: Use Ad Hoc distribution (register their UDIDs in Xcode, max 3 devices on free account) or TestFlight once on paid developer account
- **Universal layout**: Supports all iPhone screen sizes (SE through 16 Pro Max)

---

## 4. API Rate Limiting & Cost Strategy

### Hard Rate Limit Enforcement

```swift
class APIRateLimiter {
    // ChatAnywhere limit: 200/day. We enforce 180 to leave buffer.
    static let dailyChatLimit = 180
    // Gemini limit: 1500/day. We enforce 1400.
    static let dailyImageLimit = 1400
    
    @AppStorage("chatCallsToday") var chatCallsToday: Int = 0
    @AppStorage("imageCallsToday") var imageCallsToday: Int = 0
    @AppStorage("rateLimitResetDate") var resetDate: Date = .now
    
    func canMakeChatCall() -> Bool {
        resetIfNewDay()
        return chatCallsToday < Self.dailyChatLimit
    }
    
    func canMakeImageCall() -> Bool {
        resetIfNewDay()
        return imageCallsToday < Self.dailyImageLimit
    }
    
    // When limit hit, show user-friendly error:
    // "You've reached today's learning limit! 🌙
    //  New content will be available tomorrow.
    //  Tip: Review your Notebook — it doesn't use API calls!"
}
```

### Error Handling for Rate Limits
- **User-facing message**: Friendly, non-technical ("Daily limit reached! Review your Notebook while you wait.")
- **Notebook reviews work offline** — never blocked by API limits
- **Pre-cached content** still playable when limit is hit
- **Counter visible** in Settings: "API calls today: 45/180"

### Monthly Cost: $0

| Service | Free Allowance | Our Daily Usage | Cost |
|---------|---------------|-----------------|------|
| ChatAnywhere gpt-4.1-nano | 200/day | ~60-80 calls | **$0** |
| Google AI Studio Gemini Flash | 1,500 images/day | 2-8 images | **$0** |
| iOS TTS | Unlimited | ~40 words | **$0** |
| Supabase Free Tier | 500MB DB, 1GB storage | Well within | **$0** |

---

## 5. Word Roots & Family System

Words are tagged with their etymological roots, enabling "root chain" learning.

### Data Model

```swift
struct WordRoot {
    let id: UUID
    let root: String           // "aud"
    let origin: String         // "Latin"
    let meaning: String        // "to hear, listen"
    let relatedWords: [Word]   // [audible, audience, audio, auditorium, inaudible]
}

// Each Word gets a root reference
struct Word {
    // ... existing fields ...
    let rootId: UUID?          // Optional — not all words have clear roots
    let rootHighlight: String? // "aud" — the root portion to highlight in the word
    let prefix: String?        // "in-" for "inaudible"
    let suffix: String?        // "-ible" for "audible"
    let wordFamily: [String]   // ["audible", "inaudible", "audience", "auditorium"]
}
```

### Root Chain Feature

After learning a word, the app shows a "Root Chain" card:

```
┌────────────────────────────────────┐
│  🌱 Root Chain: "aud" (Latin)      │
│  Meaning: "to hear, listen"        │
│                                    │
│  aud·ible → can be heard           │
│  in·aud·ible → cannot be heard     │
│  aud·ience → people who listen     │
│  aud·itorium → place for listening │
│  aud·io → related to sound         │
│  aud·it → to examine (hear out)    │
│                                    │
│  💡 Knowing "aud" unlocks 6 words! │
└────────────────────────────────────┘
```

### Root-Grouped Scenes

Some scenes are specifically organized around word roots:

```
WORLD 5: WORD ROOTS & FAMILIES (Bonus World)
├── Scene: "The Port Family" (port = carry)
│   → export, import, transport, portable, report, deport, support
├── Scene: "The Spect Family" (spect = look)  
│   → inspect, respect, spectacle, spectator, perspective, suspect
├── Scene: "The Struct Family" (struct = build)
│   → construct, destruct, instruct, structure, infrastructure
├── Scene: "The Dict Family" (dict = say/speak)
│   → predict, contradict, dictate, verdict, dictionary, indicate
└── ... (20+ root scenes)
```

### AI Prompt for Root Integration

When generating word lists, the AI is instructed to:
```
For each word, if it has a recognizable Latin/Greek root, include:
- root: the root morpheme (e.g., "aud")
- rootMeaning: meaning of the root (e.g., "to hear")  
- rootOrigin: "Latin" or "Greek"
- prefix: any prefix with meaning (e.g., "in- = not")
- suffix: any suffix with meaning (e.g., "-ible = capable of")
- wordFamily: 3-5 related words sharing the same root
```

---

## 6. Dual Example Sentences

Every word includes TWO example sentences:

```swift
struct Word {
    // ... existing fields ...
    let exampleDaily: String       // Daily life context
    let exampleDailyZh: String
    let exampleWork: String        // PM/workplace context
    let exampleWorkZh: String
}
```

### Example

```
Word: "prioritize"

📱 Daily: "I need to prioritize fixing the leaky tap before the weekend."
         我需要优先修好漏水的水龙头。

💼 Work:  "Let's prioritize the user onboarding flow for this sprint."
         让我们把用户引导流程作为这个迭代的优先事项。
```

```
Word: "simmer"

📱 Daily: "Let the soup simmer on low heat for about 30 minutes."
         让汤用小火慢煮约30分钟。

💼 Work:  "Let's let this proposal simmer for a few days before deciding."
         让我们把这个提案搁置几天再做决定。
```

### AI Prompt Addition

```
For each word, provide two example sentences:
1. exampleDaily: A natural sentence using this word in an everyday Australian 
   context (cooking, shopping, socialising, etc.)
2. exampleWork: A sentence using this word in a product management / tech 
   workplace context. If the word has a figurative/business meaning, use that.
   If purely physical (e.g., "whisk"), create a metaphorical workplace usage 
   or show it in office kitchen/lunch context.
```

---

## 7. Special Scene Types

### 7.1 Movie/TV Show Character Matching

**Format**: Visual matching game (NO typing required)

```
┌──────────────────────────────────┐
│  🎬 Movie Scene: Breaking Bad    │
│  IMDB: 9.5 ⭐ (2.1M reviews)    │
│  ━━━━━━━━━━━━━━━━━━━━━━━━━━━━  │
│                                  │
│  Match the character to their    │
│  actor's real name!              │
│                                  │
│  [AI illustration    ] → [Name]  │
│  [of character       ] → [Name]  │
│  [in scene context   ] → [Name]  │
│                                  │
│  Characters:        Actors:      │
│  Walter White    Bryan Cranston   │
│  Jesse Pinkman   Aaron Paul       │
│  Hank Schrader   Dean Norris      │
│  Skyler White    Anna Gunn        │
│                                  │
│  🔊 Tap any name to hear         │
│     pronunciation                │
│                                  │
│  Drag lines to match!            │
└──────────────────────────────────┘
```

**Content criteria:**
- IMDB rating ≥ 7.5 with ≥ 10K reviews
- Mix of genres: drama, comedy, thriller, sci-fi
- Focus on popular, culturally referenced shows (great for small talk!)
- Include: character name, actor real name, pronunciation of both
- Brief character description for context

**Scene catalog examples:**
```
WORLD: ENTERTAINMENT
├── Breaking Bad (5 main characters)
├── The Office (US) (8 characters)
├── Game of Thrones (10 characters, split 2 days)
├── Stranger Things (8 characters)
├── Succession (6 characters)
├── Ted Lasso (6 characters)
├── The Bear (5 characters)
├── Shogun (5 characters)
├── Severance (6 characters)
├── The White Lotus (6 characters per season)
├── Wednesday (5 characters)
├── Squid Game (6 characters — Korean names!)
├── Dark (5 characters — German names!)
├── Money Heist (6 characters — Spanish names!)
└── ... (expandable)
```

### 7.2 Car Brand Logo Matching

**Format**: Visual matching (NO typing)

```
┌──────────────────────────────────┐
│  🚗 Car Scene: Luxury Brands     │
│  ━━━━━━━━━━━━━━━━━━━━━━━━━━━━  │
│                                  │
│  [Logo Image] → "Mercedes-Benz"  │
│                 🔊 /mɜːˈseɪdɪz/  │
│                 German luxury     │
│                                  │
│  [Logo Image] → "Porsche"        │
│                 🔊 /ˈpɔːrʃə/     │
│                 NOT "porsh"!      │
│                                  │
│  [Logo Image] → "Hyundai"        │
│                 🔊 /ˈhʌndaɪ/     │
│                                  │
│  Quiz: Drag logos to brand names │
└──────────────────────────────────┘
```

**Scenes:**
```
├── Luxury European (Mercedes, BMW, Audi, Porsche, Bentley, Rolls-Royce)
├── Japanese Reliability (Toyota, Honda, Mazda, Subaru, Lexus, Nissan)  
├── Korean Wave (Hyundai, Kia, Genesis)
├── American Muscle (Ford, Chevrolet, Tesla, Jeep, Cadillac, RAM)
├── Italian Style (Ferrari, Lamborghini, Maserati, Alfa Romeo, Fiat)
├── Swedish & Others (Volvo, Saab, Land Rover, Jaguar, Mini)
└── Australian Roads (Holden, common brands seen in AU)
```

### 7.3 Sports — Deep Breakdown

**For players**: Visual face-name matching only (NO typing)
**For rules/equipment/terminology**: Full learning + typing quiz

```
WORLD: SPORTS
├── 🎾 Tennis
│   ├── Scene: Top Players (face matching — Djokovic, Sinner, Alcaraz, Sabalenka...)
│   ├── Scene: Court & Equipment (net, baseline, racquet, deuce — typing required)
│   ├── Scene: Rules & Scoring (love, set, match, tiebreak — typing required)
│   └── Scene: Shot Types (volley, lob, ace, drop shot — typing required)
├── 🚴 Cycling
│   ├── Scene: Pro Cyclists (face matching — Pogačar, Vingegaard, Van Aert...)
│   ├── Scene: Bike Parts & Gear (derailleur, cassette, cleat — typing required)
│   └── Scene: Race Terms (peloton, breakaway, GC, domestique — typing required)
├── ⚽ Football (Soccer)
│   ├── Scene: Premier League Stars (face matching)
│   ├── Scene: A-League / Melbourne Teams (face matching)
│   ├── Scene: Pitch & Positions (typing required)
│   └── Scene: Tactics & Fouls (offside, nutmeg, hat trick — typing required)
├── 🏈 AFL (Melbourne-specific!)
│   ├── Scene: AFL Stars (face matching)
│   ├── Scene: Rules & Positions (typing required)
│   └── Scene: AFL Slang (speccy, sausage roll, behind — typing required)
├── 🏏 Cricket
│   ├── Scene: Cricket Stars (face matching)
│   ├── Scene: Equipment & Field (wicket, crease, silly mid-on — typing required)
│   └── Scene: Scoring & Terms (maiden, duck, bowling figures — typing required)
├── 🏀 Basketball (NBA)
│   ├── Scene: NBA Stars (face matching)
│   └── Scene: Court Terms & Plays (typing required)
└── 🏋️ Gym & Fitness
    ├── Scene: Equipment (kettlebell, barbell, resistance band — typing required)
    └── Scene: Exercises (deadlift, squat, lunge — typing required)
```

### 7.4 Australian Slang Game

**Special format**: Not just vocabulary — includes appropriateness context

```
┌──────────────────────────────────┐
│  🦘 Aussie Slang Challenge       │
│  ━━━━━━━━━━━━━━━━━━━━━━━━━━━━  │
│                                  │
│  "arvo"                          │
│  🔊 /ˈɑːvoʊ/                    │
│                                  │
│  Meaning: afternoon              │
│                                  │
│  📱 "See you this arvo at the    │
│     barbie!"                     │
│                                  │
│  💼 "Can we push the meeting to  │
│     this arvo? I've got a        │
│     conflict at 2."              │
│                                  │
│  ✅ OK at work (casual office)   │
│  ✅ OK with friends              │
│  ❌ NOT for formal presentations │
│  ❌ NOT for client emails        │
│                                  │
│  Appropriateness meter:          │
│  Friends ████████ 100%           │
│  Casual work ██████ 75%          │
│  Formal work ██ 20%              │
│  Client-facing █ 10%             │
└──────────────────────────────────┘
```

**Slang scenes:**
```
WORLD: AUSSIE SLANG
├── Scene: Office Slang (arvo, sickie, smoko, reckon, heaps, no worries)
├── Scene: Food & Drink Slang (brekkie, barbie, chook, snag, coldie, goon)
├── Scene: People & Personality (bloke, sheila, mate, bogan, legend, larrikin)
├── Scene: Reactions & Emotions (stoked, gutted, chuffed, suss, dodgy, ripper)
├── Scene: Melbourne Specific (tram, hook turn, parma vs parmi, footy, MCG)
├── Scene: Nature & Weather (arvo storm, bushfire, creek, outback, roo)
└── Scene: Workplace Phrases ("give it a burl", "she'll be right", "flat out 
    like a lizard drinking", "hard yakka", "knock off")
```

---

## 8. Expanded Scene Catalog

### Worlds & Scenes (Creative, based on your interests + research)

```
WORLD 1: FOOD & COOKING 🍳
├── Scene 1: Fish Market (2 days, ~40 words)
├── Scene 2: Sunday BBQ (2 days)
├── Scene 3: Kitchen Tools (2 days)
├── Scene 4: Cooking Methods (2 days) — sear, blanch, julienne, deglaze...
├── Scene 5: Asian Grocery Store (3 days)
├── Scene 6: Bakery & Pastry (2 days) — knead, proof, fold, glaze...
├── Scene 7: Butcher Shop (2 days) — cuts, marbling, tenderloin...
├── Scene 8: Farmers Market — Fruits & Veg (3 days)
├── Scene 9: Spice Rack & Seasonings (2 days)
├── Scene 10: Coffee Culture (2 days) — flat white, pour-over, tamper...
├── Scene 11: Wine & Cheese Tasting (2 days) — tannin, bouquet, rind...
├── Scene 12: Making Cocktails 🍸 (2 days) — muddle, jigger, garnish, shaker...
├── Scene 13: Plating & Presentation (1 day)
├── Scene 14: Dining Out — Restaurant Vocab (2 days) — sommelier, prix fixe...
└── Scene 15: Food Photography Terms (1 day) — styling, overhead, props...

WORLD 2: SOCIAL & SMALL TALK 💬
├── Scene 1: Monday Morning Office Chat (2 days)
├── Scene 2: Weekend Plans (2 days)
├── Scene 3: Weather & Seasons in Melbourne (2 days)
├── Scene 4: Sports Talk — AFL/Cricket (2 days)
├── Scene 5: Hobbies & Interests (2 days)
├── Scene 6: Pub & Bar Culture (2 days) — shout, round, tab, pint...
├── Scene 7: Holiday & Travel Stories (2 days)
├── Scene 8: Neighbourhood & Local Area (2 days)
├── Scene 9: Compliments & Reactions (1 day)
├── Scene 10: Expressing Opinions (2 days) — "I reckon", "fair enough"...
└── Scene 11: Party & Social Events (2 days) — RSVP, plus-one, potluck...

WORLD 3: HOME & DIY 🏠
├── Scene 1: Garden & Backyard (2 days)
├── Scene 2: Bathroom & Plumbing (2 days)
├── Scene 3: Power Tools & Workshop (2 days)
├── Scene 4: Cleaning & Laundry (2 days)
├── Scene 5: Furniture & Interior (2 days)
├── Scene 6: Painting & Decorating (2 days)
├── Scene 7: Electrical & Appliances (2 days)
├── Scene 8: Moving House (2 days)
└── Scene 9: Pest Control & Maintenance (1 day)

WORLD 4: SHOPPING 🛒
├── Scene 1: Sunday Market (3 days)
├── Scene 2: Supermarket Aisles (3 days)
├── Scene 3: Clothing & Fitting Room (2 days)
├── Scene 4: Electronics Store (2 days)
├── Scene 5: Pharmacy & Health (2 days)
├── Scene 6: Bunnings / Hardware Store (2 days)
├── Scene 7: Op Shop / Thrift Store (1 day)
└── Scene 8: Online Shopping & Returns (1 day)

WORLD 5: WORD ROOTS & FAMILIES 🌱
├── Scene 1: The Port Family (carry)
├── Scene 2: The Spect Family (look)
├── Scene 3: The Struct Family (build)
├── Scene 4: The Dict Family (speak)
├── Scene 5: The Graph/Scrib Family (write)
├── Scene 6: The Aud Family (hear)
├── Scene 7: The Vert/Vers Family (turn)
├── Scene 8: The Duct Family (lead)
├── Scene 9: The Cred Family (believe)
├── Scene 10: The Fac/Fic Family (make/do)
├── Scene 11: Common Prefixes Power Pack
└── Scene 12: Common Suffixes Power Pack

WORLD 6: ENTERTAINMENT 🎬
├── Scene: Breaking Bad Characters (1 day)
├── Scene: The Office (US) Characters (1 day)
├── Scene: Game of Thrones Characters (2 days)
├── Scene: Stranger Things Characters (1 day)
├── Scene: Succession Characters (1 day)
├── Scene: Ted Lasso Characters (1 day)
├── Scene: The Bear Characters (1 day)
├── Scene: Movie Genres & Reviews (2 days) — cinematography, plot twist...
└── Scene: Music Genres & Instruments (2 days)

WORLD 7: SPORTS ⚽
├── (Detailed breakdown in Section 7.3 above)
├── Tennis (4 scenes)
├── Cycling (3 scenes)
├── Football/Soccer (4 scenes)
├── AFL (3 scenes)
├── Cricket (3 scenes)
├── Basketball (2 scenes)
└── Gym & Fitness (2 scenes)

WORLD 8: AUSSIE SLANG 🦘
├── (Detailed breakdown in Section 7.4 above)
├── Office Slang (2 days)
├── Food & Drink Slang (2 days)
├── People & Personality (2 days)
├── Reactions & Emotions (1 day)
├── Melbourne Specific (2 days)
└── Workplace Phrases (2 days)

WORLD 9: OUTDOORS & ADVENTURE 🏕
├── Scene: Hiking Gear & Trail Terms (2 days) — switchback, cairn, scree...
├── Scene: Camping Equipment (2 days) — guy rope, vestibule, billy...
├── Scene: Road Trip Vocabulary (2 days) — rest stop, overtake, caravan...
├── Scene: Backpacking Essentials (2 days)
├── Scene: Beach & Ocean (2 days) — rip, undertow, reef, snorkel...
└── Scene: Australian Wildlife (2 days) — platypus, echidna, quokka...

WORLD 10: CARS & TRANSPORT 🚗
├── Scene: Car Parts & Mechanics (2 days) — bonnet, boot, windscreen...
├── Scene: Luxury European Logos (1 day — matching game)
├── Scene: Japanese & Korean Logos (1 day — matching game)
├── Scene: American & Other Logos (1 day — matching game)
├── Scene: Driving & Road Rules (2 days)
└── Scene: Public Transport — Melbourne (1 day) — Myki, tram zone...

WORLD 11: PHOTOGRAPHY 📸
├── Scene: Camera Parts & Settings (2 days) — aperture, shutter, ISO...
├── Scene: Composition Terms (2 days) — rule of thirds, leading lines...
├── Scene: Lighting Techniques (1 day) — golden hour, backlit, diffused...
├── Scene: Editing & Post-Processing (2 days) — crop, saturation, vignette...
└── Scene: Photography Genres (1 day) — portrait, landscape, macro, street...

WORLD 12: TECHNOLOGY & WORK 💻
├── Scene: Tech Jargon (2 days) — deploy, iterate, scalable, bandwidth...
├── Scene: PM Vocabulary (2 days) — stakeholder, sprint, backlog, OKR...
├── Scene: Meeting & Presentation (2 days)
├── Scene: Email & Communication (2 days)
└── Scene: Startup Culture (1 day) — pivot, runway, MVP, unicorn...
```

**Total: ~100+ scenes, ~200+ days of content, ~4,000+ words**

**Note on image breakdowns:** If a scene has 40 words, it's split across 2 days (2 units × 20 words). Each unit gets its OWN scene image focused on that unit's subset of words. The AI generates focused images showing only the relevant items.

---

## 9. Updated Learning Flow

### Step 1: Explore the Scene (unchanged from v1)

Tappable word bubbles over/below AI-generated scene image. Each word popup now shows:
- English word + IPA pronunciation + 🔊 button
- Mandarin translation + pinyin
- Part of speech
- English definition
- **📱 Daily example sentence**
- **💼 Work/PM example sentence**
- **🌱 Root chain** (if applicable): "This word shares the root 'port' (carry) with: export, transport, portable"
- Context/usage note

### Step 2: Drag & Drop Test (REDESIGNED)

```
┌──────────────────────────────────────┐
│  🧩 Match the Words!                 │
│  Drag each word to its correct spot  │
│  ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━  │
│                                      │
│  ┌──────────────────────────────┐    │
│  │                              │    │
│  │   [Scene Image with          │    │
│  │    numbered empty boxes      │    │
│  │    near each item]           │    │
│  │                              │    │
│  │   ┌───┐         ┌───┐       │    │
│  │   │ 1 │  🐟     │ 2 │ 🦐   │    │
│  │   └───┘         └───┘       │    │
│  │        ┌───┐                 │    │
│  │        │ 3 │  🦀             │    │
│  │        └───┘                 │    │
│  │                              │    │
│  └──────────────────────────────┘    │
│                                      │
│  Word Bank (draggable):              │
│  ┌────────┐ ┌────────┐ ┌────────┐   │
│  │ salmon │ │ prawn  │ │  crab  │   │
│  └────────┘ └────────┘ └────────┘   │
│  ┌────────┐ ┌────────┐ ┌────────┐   │
│  │  trout │ │lobster │ │mussel  │   │
│  └────────┘ └────────┘ └────────┘   │
│                                      │
│  ✅ Correct placements: 2/6          │
│  ❌ Wrong → added to Notebook        │
│                                      │
│  [Pass this exercise]                │
│  ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━  │
│  ░░░░░░████░░░ 8/20                  │
└──────────────────────────────────────┘
```

**Drag & Drop mechanics:**
- Image shows numbered empty boxes positioned near visual items
- Word bank at bottom with draggable word pills
- Drag a word to a box → snap into place
- **Correct**: Box turns green, word locks in
- **Wrong**: Box flashes red, word bounces back to bank, **word auto-added to Notebook**
- User can retry (unlimited attempts per word) or tap "Pass" to skip
- Passed/failed words also added to Notebook
- Progress tracked: "12/20 correct on first try"
- Works for ALL scene types (food, tools, sports equipment, etc.)

**For non-visual scenes** (e.g., cooking methods, abstract words):
- Instead of an image, show descriptions/definitions in the boxes
- User matches words to their definitions via drag & drop

### Step 3: Quiz (unchanged mechanics, but includes root questions)

Additional quiz type for root-connected words:
```
Which of these words does NOT share the root "port" (to carry)?
A) transport  B) portable  C) portion  D) export
→ Answer: C (portion comes from "partire" = to divide)
```

---

## 10. Spaced Repetition System (Notebook)

(Unchanged from v1 — 5-box Leitner system)

| Box | Interval | After Correct | After Wrong |
|-----|----------|---------------|-------------|
| 1 | 1 day | → Box 2 | Stay Box 1 |
| 2 | 3 days | → Box 3 | → Box 1 |
| 3 | 7 days | → Box 4 | → Box 1 |
| 4 | 14 days | → Box 5 | → Box 1 |
| 5 | 30 days | → Mastered | → Box 1 |

**Words enter Notebook when:**
- Quiz answer is wrong
- Drag & drop placement is wrong (Step 2)
- Self-added by user (long-press any word)

**Weekly Mastery Check:** Sunday mini-quiz of 10 mastered words.

---

## 11. Notification Strategy

Configurable in Settings:

| Notification | Default | Timing |
|---|---|---|
| Daily study reminder | ON | 8:00 AM (configurable) |
| Streak warning | ON | 9:00 PM if no activity |
| Energy refilled | ON | When energy reaches max |
| Notebook words due | ON | With morning reminder |
| Weekly mastery check | ON | Sunday 10:00 AM |
| New scene unlocked | ON | Immediate |

---

## 12. Phased Build Roadmap

### Phase 1: Foundation (Week 1-2)
- [ ] Xcode project (SwiftUI, SwiftData, iOS 17+ target)
- [ ] All data models including Word roots, subscription, energy
- [ ] Supabase project + schema + Swift SDK
- [ ] API service layer (ChatAnywhere + Gemini clients)
- [ ] **API rate limiter with hard caps and error UI**
- [ ] Navigation (TabView: Map, Calendar, Me)
- [ ] Local storage + cloud sync
- [ ] Energy system logic

### Phase 2: Onboarding + Placement Test (Week 2-3)
- [ ] Welcome screens
- [ ] Placement test (100 words, adaptive scoring)
- [ ] Level determination + daily goal config
- [ ] User profile creation (local + Supabase)
- [ ] StoreKit 2 subscription setup (scaffolding)

### Phase 3: Scene Map + Content Pipeline (Week 3-4)
- [ ] World map UI (themed zones, scrollable)
- [ ] Scene nodes (stars, lock states, progress)
- [ ] Full scene catalog metadata (100+ scenes)
- [ ] Content generation (word lists via ChatAnywhere)
- [ ] Image generation (Gemini Flash)
- [ ] **Root/family tagging in word generation prompts**
- [ ] Content caching + pre-fetch

### Phase 4: Learning Flow (Week 4-5)
- [ ] Step 1: Explore (image + word bubbles + detail popup with dual sentences + root chain)
- [ ] TTS pronunciation
- [ ] **Step 2: Drag & Drop test (redesigned)**
- [ ] Step 3: Quiz engine (6 question types including root questions)
- [ ] Wrong answers → auto Notebook
- [ ] Session summary + star calculation
- [ ] **Special modes: Name matching, Logo matching (no typing)**

### Phase 5: Notebook + Spaced Repetition (Week 5-6)
- [ ] Leitner box logic
- [ ] Review flashcard UI (Easy/Hard/Forgot)
- [ ] Daily review scheduling
- [ ] Notebook browse/filter
- [ ] Weekly mastery check
- [ ] Manual word addition

### Phase 6: Slang, Entertainment, Sports Scenes (Week 6-7)
- [ ] Australian slang game (appropriateness meter)
- [ ] Movie/TV character matching game
- [ ] Car logo matching game
- [ ] Sports player face matching
- [ ] Sports terminology scenes (standard flow)

### Phase 7: Gamification, Polish, Monetization (Week 7-8)
- [ ] Streak system + freeze mechanic
- [ ] Energy system UI (battery indicator)
- [ ] Calendar view with activity
- [ ] Local notifications
- [ ] Profile/stats screen
- [ ] **StoreKit 2 subscription flow** (Pro upgrade)
- [ ] Animations, transitions, loading states
- [ ] Offline mode graceful degradation

### Phase 8: Testing + Deploy (Week 8-9)
- [ ] End-to-end daily flow testing
- [ ] Edge cases (API fail, rate limit, midnight rollover, offline)
- [ ] Performance optimization (image caching, lazy loading)
- [ ] Test on multiple iPhone models (ask friends to test)
- [ ] Build → deploy to iPhone 15 Pro
- [ ] **Ad Hoc distribution for friends** (register UDIDs)
- [ ] First week of daily use + bug fixes

---

## 13. Project Structure

```
Koda/
├── Koda.xcodeproj
├── Koda/
│   ├── App/
│   │   ├── KodaApp.swift
│   │   └── ContentView.swift
│   ├── Models/
│   │   ├── World.swift
│   │   ├── Scene.swift
│   │   ├── Unit.swift
│   │   ├── Word.swift
│   │   ├── WordRoot.swift              // NEW
│   │   ├── NotebookEntry.swift
│   │   ├── UserProfile.swift
│   │   ├── UserSubscription.swift      // NEW
│   │   ├── DailySession.swift
│   │   └── SlangWord.swift             // NEW (extends Word with appropriateness)
│   ├── Views/
│   │   ├── Onboarding/
│   │   ├── Map/
│   │   ├── Calendar/
│   │   ├── Learning/
│   │   │   ├── SessionStartView.swift
│   │   │   ├── ExploreSceneView.swift
│   │   │   ├── WordDetailPopup.swift   // Dual sentences + root chain
│   │   │   ├── DragDropTestView.swift  // NEW (redesigned Step 2)
│   │   │   ├── QuizView.swift
│   │   │   ├── NameMatchView.swift     // NEW (movies, sports, cars)
│   │   │   ├── LogoMatchView.swift     // NEW (car brands)
│   │   │   ├── SlangGameView.swift     // NEW (Aussie slang)
│   │   │   └── SessionSummaryView.swift
│   │   ├── Notebook/
│   │   ├── Profile/
│   │   └── Components/
│   │       ├── StreakBadge.swift
│   │       ├── EnergyIndicator.swift   // NEW
│   │       ├── StarRating.swift
│   │       ├── RootChainCard.swift     // NEW
│   │       ├── AppropriatenessMeter.swift // NEW
│   │       ├── ProgressBar.swift
│   │       └── WordBubble.swift
│   ├── Services/
│   │   ├── APIService.swift
│   │   ├── APIRateLimiter.swift        // NEW — hard cap enforcement
│   │   ├── ContentGenerator.swift
│   │   ├── SpacedRepetitionEngine.swift
│   │   ├── StreakManager.swift
│   │   ├── EnergyManager.swift         // NEW
│   │   ├── SubscriptionManager.swift   // NEW — StoreKit 2
│   │   ├── SyncService.swift
│   │   ├── CacheManager.swift
│   │   ├── NotificationManager.swift
│   │   └── TTSService.swift
│   ├── Data/
│   │   ├── SceneCatalog.swift          // Expanded 100+ scenes
│   │   ├── PlacementTestWords.swift
│   │   └── WordRootsCatalog.swift      // NEW — root/prefix/suffix reference
│   └── Resources/
│       ├── Assets.xcassets
│       └── Localizable.strings
└── KodaTests/
```

---

## 14. Key Design Decisions

| Decision | Choice | Reasoning |
|----------|--------|-----------|
| Min iOS version | 17.0 | SwiftData requires 17+; covers iPhone XS and later; your phone runs 26.3 so fine |
| Energy system from day 1 | Yes | Monetization must be architecturally baked in, not bolted on |
| Dual example sentences | Yes | PM career transition + daily life — both contexts matter |
| Root/family system | Per-word tagging | AI generates root data; bonus World 5 teaches roots directly |
| No typing for people/logos | Matching games | Recognition memory, not recall — appropriate for names/faces |
| Drag & drop for Step 2 | Native SwiftUI | More engaging than self-rating; wrong answers auto-enter Notebook |
| Slang appropriateness | 4-tier meter | Critical for workplace safety — knowing WHEN to use slang |
| Scene image splitting | Max 15-20 items per image | AI generates clearer images with fewer items; split scenes across days |
| Friend sharing | Ad Hoc / TestFlight | Free account: 3 devices; paid ($99): TestFlight up to 10K testers |

---

## 15. Risk Mitigation

| Risk | Mitigation |
|------|-----------|
| ChatAnywhere goes down | Pre-cache content; hardcoded fallback for first 10 scenes |
| API rate limit hit | Hard cap enforcer; friendly error; Notebook always works offline |
| Free Xcode signing (7-day) | Calendar reminder; takes <1 min; consider $99 if sharing with friends |
| AI generates wrong translations | "Report Error" button; manual override; community correction (future) |
| Drag & drop performance | Use native SwiftUI `.draggable()` + `.dropDestination()` (iOS 16+) |
| Name/face content rights | AI-generated illustrations (not real photos); character descriptions only |
| Slang becomes offensive | AI prompt includes "workplace-appropriate only"; manual review of slang list |
| Energy system too restrictive | A/B test thresholds; default 5 is generous for 10-20 min sessions |

---

## 16. Future Enhancements (Post-MVP)

1. **AI Conversation Practice**: Chat with AI in scene context (Pro feature)
2. **Photo Mode**: Snap a photo → AI identifies items and teaches vocabulary
3. **Social features**: Leaderboards, challenge friends, share progress
4. **Custom scenes**: User requests a topic, AI generates it
5. **Pronunciation scoring**: Speech Recognition grades your pronunciation
6. **iOS Widget**: Word of the day + streak on home screen
7. **Apple Watch**: Quick notebook reviews
8. **iPad support**: Larger scenes, split view
9. **Export to Anki**: Export Notebook as Anki deck
10. **Community scenes**: Users create and share scene packs
11. **Themed events**: "Melbourne Cup Week" special sports vocab pack
12. **Referral system**: Invite friends → earn free energy
13. **Annual vocabulary report**: Year-in-review stats (à la Spotify Wrapped)
