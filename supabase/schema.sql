-- Koda Supabase Schema
-- Run this in your Supabase SQL Editor (Dashboard → SQL Editor → New Query)
-- Project: https://supabase.com/dashboard

-- Enable UUID extension (already enabled in Supabase by default)
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- ─────────────────────────────────────────────
-- 1. USER PROFILES
-- ─────────────────────────────────────────────
CREATE TABLE IF NOT EXISTS user_profiles (
    id                      UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    display_name            TEXT NOT NULL DEFAULT 'Learner',
    created_at              TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    current_streak          INT NOT NULL DEFAULT 0,
    longest_streak          INT NOT NULL DEFAULT 0,
    last_activity_date      DATE,
    streak_freezes          INT NOT NULL DEFAULT 2,
    total_words_learned     INT NOT NULL DEFAULT 0,
    total_sessions          INT NOT NULL DEFAULT 0,
    daily_goal_words        INT NOT NULL DEFAULT 20,
    subscription_tier       TEXT NOT NULL DEFAULT 'free' CHECK (subscription_tier IN ('free', 'pro')),
    energy                  INT NOT NULL DEFAULT 5,
    max_energy              INT NOT NULL DEFAULT 5,
    last_energy_regen_date  TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    subscription_expiry     TIMESTAMPTZ,
    ads_enabled             BOOLEAN NOT NULL DEFAULT TRUE,
    offline_enabled         BOOLEAN NOT NULL DEFAULT FALSE,
    updated_at              TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Row Level Security: users can only read/write their own profile
ALTER TABLE user_profiles ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Users can manage own profile"
    ON user_profiles FOR ALL
    USING (auth.uid() = id);

-- ─────────────────────────────────────────────
-- 2. NOTEBOOK ENTRIES
-- ─────────────────────────────────────────────
CREATE TABLE IF NOT EXISTS notebook_entries (
    id                UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id           UUID NOT NULL REFERENCES user_profiles(id) ON DELETE CASCADE,
    word_id           UUID NOT NULL,   -- References SwiftData Word UUID
    word_english      TEXT NOT NULL,
    word_mandarin     TEXT NOT NULL,
    leitner_box       INT NOT NULL DEFAULT 1 CHECK (leitner_box BETWEEN 1 AND 5),
    next_review_date  TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    last_reviewed_at  TIMESTAMPTZ,
    correct_count     INT NOT NULL DEFAULT 0,
    incorrect_count   INT NOT NULL DEFAULT 0,
    added_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    added_reason      TEXT NOT NULL DEFAULT 'quiz_error'
        CHECK (added_reason IN ('drag_drop_error', 'quiz_error', 'manually_added'))
);

CREATE INDEX IF NOT EXISTS notebook_entries_user_id_idx ON notebook_entries(user_id);
CREATE INDEX IF NOT EXISTS notebook_entries_review_date_idx ON notebook_entries(next_review_date);

ALTER TABLE notebook_entries ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Users can manage own notebook"
    ON notebook_entries FOR ALL
    USING (auth.uid() = user_id);

-- ─────────────────────────────────────────────
-- 3. DAILY SESSIONS
-- ─────────────────────────────────────────────
CREATE TABLE IF NOT EXISTS daily_sessions (
    id               UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id          UUID NOT NULL REFERENCES user_profiles(id) ON DELETE CASCADE,
    session_date     DATE NOT NULL DEFAULT CURRENT_DATE,
    words_learned    INT NOT NULL DEFAULT 0,
    words_reviewed   INT NOT NULL DEFAULT 0,
    total_minutes    INT NOT NULL DEFAULT 0,
    energy_used      INT NOT NULL DEFAULT 0,
    UNIQUE (user_id, session_date)
);

CREATE INDEX IF NOT EXISTS daily_sessions_user_date_idx ON daily_sessions(user_id, session_date DESC);

ALTER TABLE daily_sessions ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Users can manage own sessions"
    ON daily_sessions FOR ALL
    USING (auth.uid() = user_id);

-- ─────────────────────────────────────────────
-- 4. WORLDS (content catalog — shared, not per-user)
-- ─────────────────────────────────────────────
CREATE TABLE IF NOT EXISTS worlds (
    id               UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    name             TEXT NOT NULL,
    emoji            TEXT NOT NULL,
    description      TEXT NOT NULL DEFAULT '',
    world_order      INT NOT NULL,
    requires_pro     BOOLEAN NOT NULL DEFAULT FALSE,
    created_at       TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ─────────────────────────────────────────────
-- 5. SCENES
-- ─────────────────────────────────────────────
CREATE TABLE IF NOT EXISTS scenes (
    id               UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    world_id         UUID NOT NULL REFERENCES worlds(id) ON DELETE CASCADE,
    name             TEXT NOT NULL,
    description      TEXT NOT NULL DEFAULT '',
    scene_order      INT NOT NULL,
    scene_type       TEXT NOT NULL DEFAULT 'standard'
        CHECK (scene_type IN ('standard', 'slang', 'nameMatch', 'logoMatch', 'abstractDefinition')),
    image_url        TEXT,
    created_at       TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS scenes_world_id_idx ON scenes(world_id);

-- ─────────────────────────────────────────────
-- 6. LEARNING UNITS
-- ─────────────────────────────────────────────
CREATE TABLE IF NOT EXISTS learning_units (
    id               UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    scene_id         UUID NOT NULL REFERENCES scenes(id) ON DELETE CASCADE,
    unit_order       INT NOT NULL,
    day_label        TEXT NOT NULL DEFAULT 'Day 1',
    created_at       TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS learning_units_scene_id_idx ON learning_units(scene_id);

-- ─────────────────────────────────────────────
-- 7. WORDS
-- ─────────────────────────────────────────────
CREATE TABLE IF NOT EXISTS words (
    id               UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    unit_id          UUID NOT NULL REFERENCES learning_units(id) ON DELETE CASCADE,
    english          TEXT NOT NULL,
    ipa              TEXT NOT NULL DEFAULT '',
    part_of_speech   TEXT NOT NULL DEFAULT 'noun',
    definition       TEXT NOT NULL DEFAULT '',
    mandarin         TEXT NOT NULL DEFAULT '',
    pinyin           TEXT NOT NULL DEFAULT '',
    example_daily    TEXT NOT NULL DEFAULT '',
    example_daily_zh TEXT NOT NULL DEFAULT '',
    example_work     TEXT NOT NULL DEFAULT '',
    example_work_zh  TEXT NOT NULL DEFAULT '',
    position_x       FLOAT NOT NULL DEFAULT 0.5,
    position_y       FLOAT NOT NULL DEFAULT 0.5,
    root_highlight   TEXT,
    word_prefix      TEXT,
    word_suffix      TEXT,
    word_family      TEXT[] DEFAULT '{}',
    created_at       TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS words_unit_id_idx ON words(unit_id);

-- ─────────────────────────────────────────────
-- 8. USER SCENE PROGRESS (per-user, per-unit completion)
-- ─────────────────────────────────────────────
CREATE TABLE IF NOT EXISTS user_unit_progress (
    id               UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id          UUID NOT NULL REFERENCES user_profiles(id) ON DELETE CASCADE,
    unit_id          UUID NOT NULL REFERENCES learning_units(id) ON DELETE CASCADE,
    stars            INT NOT NULL DEFAULT 0 CHECK (stars BETWEEN 0 AND 3),
    completed_at     TIMESTAMPTZ,
    UNIQUE (user_id, unit_id)
);

ALTER TABLE user_unit_progress ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Users can manage own progress"
    ON user_unit_progress FOR ALL
    USING (auth.uid() = user_id);

-- ─────────────────────────────────────────────
-- 9. UPDATED_AT trigger helper
-- ─────────────────────────────────────────────
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ language 'plpgsql';

CREATE TRIGGER update_user_profiles_updated_at
    BEFORE UPDATE ON user_profiles
    FOR EACH ROW EXECUTE PROCEDURE update_updated_at_column();

-- ─────────────────────────────────────────────
-- VOCABULARY LEVEL CALIBRATION
-- ─────────────────────────────────────────────

-- Per-category vocabulary levels (CEFR)
CREATE TABLE IF NOT EXISTS category_levels (
    id                      UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id                 UUID REFERENCES user_profiles(id) ON DELETE CASCADE,
    category                TEXT NOT NULL,
    current_level           TEXT NOT NULL DEFAULT 'B2',
    confidence_score        FLOAT DEFAULT 0.5,
    recent_quiz_scores      FLOAT[] DEFAULT '{}',
    recent_dragdrop_accuracy FLOAT[] DEFAULT '{}',
    recent_describe_bands   FLOAT[] DEFAULT '{}',
    too_easy_count          INT DEFAULT 0,
    words_marked_known      INT DEFAULT 0,
    last_updated            TIMESTAMPTZ DEFAULT NOW(),
    UNIQUE(user_id, category)
);

-- Words the user has marked as already known (exclusion list)
CREATE TABLE IF NOT EXISTS known_words (
    id                      UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id                 UUID REFERENCES user_profiles(id) ON DELETE CASCADE,
    word                    TEXT NOT NULL,
    category                TEXT NOT NULL,
    date_marked             TIMESTAMPTZ DEFAULT NOW(),
    UNIQUE(user_id, word, category)
);

-- Placement test results (historical)
CREATE TABLE IF NOT EXISTS placement_test_results (
    id                      UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id                 UUID REFERENCES user_profiles(id) ON DELETE CASCADE,
    category_levels         JSONB NOT NULL,
    total_questions         INT,
    total_correct           INT,
    duration_seconds        FLOAT,
    created_at              TIMESTAMPTZ DEFAULT NOW()
);
