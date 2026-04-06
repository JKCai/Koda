-- Koda Web Additions
-- Self-contained — creates any missing tables from schema.sql, then adds web-specific changes.
-- Safe to run multiple times (all CREATE/ALTER use IF NOT EXISTS or IF EXISTS).

-- ─────────────────────────────────────────────
-- Ensure base tables exist (in case schema.sql was only partially run)
-- ─────────────────────────────────────────────

CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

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

ALTER TABLE user_profiles ENABLE ROW LEVEL SECURITY;
DO $$ BEGIN
    CREATE POLICY "Users can manage own profile" ON user_profiles FOR ALL USING (auth.uid() = id);
EXCEPTION WHEN duplicate_object THEN NULL;
END $$;

CREATE TABLE IF NOT EXISTS worlds (
    id               UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    name             TEXT NOT NULL,
    emoji            TEXT NOT NULL,
    description      TEXT NOT NULL DEFAULT '',
    world_order      INT NOT NULL,
    requires_pro     BOOLEAN NOT NULL DEFAULT FALSE,
    created_at       TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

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

CREATE TABLE IF NOT EXISTS learning_units (
    id               UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    scene_id         UUID NOT NULL REFERENCES scenes(id) ON DELETE CASCADE,
    unit_order       INT NOT NULL,
    day_label        TEXT NOT NULL DEFAULT 'Day 1',
    created_at       TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS learning_units_scene_id_idx ON learning_units(scene_id);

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

CREATE TABLE IF NOT EXISTS notebook_entries (
    id                UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id           UUID NOT NULL REFERENCES user_profiles(id) ON DELETE CASCADE,
    word_id           UUID NOT NULL,
    word_english      TEXT NOT NULL,
    word_mandarin     TEXT NOT NULL,
    leitner_box       INT NOT NULL DEFAULT 1 CHECK (leitner_box BETWEEN 1 AND 5),
    next_review_date  TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    last_reviewed_at  TIMESTAMPTZ,
    correct_count     INT NOT NULL DEFAULT 0,
    incorrect_count   INT NOT NULL DEFAULT 0,
    added_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    added_reason      TEXT NOT NULL DEFAULT 'quiz_error'
        CHECK (added_reason IN ('drag_drop_error', 'quiz_error', 'manually_added', 'scene_describe_missed'))
);
CREATE INDEX IF NOT EXISTS notebook_entries_user_id_idx ON notebook_entries(user_id);
CREATE INDEX IF NOT EXISTS notebook_entries_review_date_idx ON notebook_entries(next_review_date);

ALTER TABLE notebook_entries ENABLE ROW LEVEL SECURITY;
DO $$ BEGIN
    CREATE POLICY "Users can manage own notebook" ON notebook_entries FOR ALL USING (auth.uid() = user_id);
EXCEPTION WHEN duplicate_object THEN NULL;
END $$;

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
DO $$ BEGIN
    CREATE POLICY "Users can manage own sessions" ON daily_sessions FOR ALL USING (auth.uid() = user_id);
EXCEPTION WHEN duplicate_object THEN NULL;
END $$;

CREATE TABLE IF NOT EXISTS user_unit_progress (
    id               UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id          UUID NOT NULL REFERENCES user_profiles(id) ON DELETE CASCADE,
    unit_id          UUID NOT NULL REFERENCES learning_units(id) ON DELETE CASCADE,
    stars            INT NOT NULL DEFAULT 0 CHECK (stars BETWEEN 0 AND 3),
    completed_at     TIMESTAMPTZ,
    UNIQUE (user_id, unit_id)
);

ALTER TABLE user_unit_progress ENABLE ROW LEVEL SECURITY;
DO $$ BEGIN
    CREATE POLICY "Users can manage own progress" ON user_unit_progress FOR ALL USING (auth.uid() = user_id);
EXCEPTION WHEN duplicate_object THEN NULL;
END $$;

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

CREATE TABLE IF NOT EXISTS known_words (
    id                      UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id                 UUID REFERENCES user_profiles(id) ON DELETE CASCADE,
    word                    TEXT NOT NULL,
    category                TEXT NOT NULL,
    date_marked             TIMESTAMPTZ DEFAULT NOW(),
    UNIQUE(user_id, word, category)
);

CREATE TABLE IF NOT EXISTS placement_test_results (
    id                      UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id                 UUID REFERENCES user_profiles(id) ON DELETE CASCADE,
    category_levels         JSONB NOT NULL,
    total_questions         INT,
    total_correct           INT,
    duration_seconds        FLOAT,
    created_at              TIMESTAMPTZ DEFAULT NOW()
);

-- ─────────────────────────────────────────────
-- Updated_at trigger (idempotent)
-- ─────────────────────────────────────────────
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ language 'plpgsql';

DO $$ BEGIN
    CREATE TRIGGER update_user_profiles_updated_at
        BEFORE UPDATE ON user_profiles
        FOR EACH ROW EXECUTE PROCEDURE update_updated_at_column();
EXCEPTION WHEN duplicate_object THEN NULL;
END $$;

-- ─────────────────────────────────────────────
-- Web-specific additions
-- ─────────────────────────────────────────────

-- Image URL columns on learning_units
ALTER TABLE learning_units ADD COLUMN IF NOT EXISTS image_url TEXT;
ALTER TABLE learning_units ADD COLUMN IF NOT EXISTS image_url_2 TEXT;

-- Scene describe sessions
CREATE TABLE IF NOT EXISTS scene_describe_sessions (
    id               UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id          UUID NOT NULL REFERENCES user_profiles(id) ON DELETE CASCADE,
    scene_id         UUID NOT NULL REFERENCES scenes(id) ON DELETE CASCADE,
    unit_id          UUID REFERENCES learning_units(id) ON DELETE SET NULL,
    transcript       TEXT NOT NULL DEFAULT '',
    vocabulary_coverage  FLOAT DEFAULT 0,
    fluency_coherence    FLOAT DEFAULT 0,
    grammatical_range    FLOAT DEFAULT 0,
    pronunciation        FLOAT DEFAULT 0,
    overall_band         FLOAT DEFAULT 0,
    words_used_correctly TEXT[] DEFAULT '{}',
    words_missed         TEXT[] DEFAULT '{}',
    grammar_corrections  TEXT[] DEFAULT '{}',
    improvement_tips     TEXT[] DEFAULT '{}',
    model_answer         TEXT DEFAULT '',
    created_at       TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE scene_describe_sessions ENABLE ROW LEVEL SECURITY;
DO $$ BEGIN
    CREATE POLICY "Users can manage own describe sessions" ON scene_describe_sessions FOR ALL USING (auth.uid() = user_id);
EXCEPTION WHEN duplicate_object THEN NULL;
END $$;

-- AI review tracker
CREATE TABLE IF NOT EXISTS ai_review_trackers (
    id               UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id          UUID NOT NULL REFERENCES user_profiles(id) ON DELETE CASCADE,
    review_date      DATE NOT NULL DEFAULT CURRENT_DATE,
    review_count     INT NOT NULL DEFAULT 0,
    UNIQUE (user_id, review_date)
);

ALTER TABLE ai_review_trackers ENABLE ROW LEVEL SECURITY;
DO $$ BEGIN
    CREATE POLICY "Users can manage own review trackers" ON ai_review_trackers FOR ALL USING (auth.uid() = user_id);
EXCEPTION WHEN duplicate_object THEN NULL;
END $$;

-- ─────────────────────────────────────────────
-- RLS for shared content tables
-- ─────────────────────────────────────────────

ALTER TABLE worlds ENABLE ROW LEVEL SECURITY;
DO $$ BEGIN
    CREATE POLICY "Authenticated users can read worlds" ON worlds FOR SELECT USING (auth.role() = 'authenticated');
EXCEPTION WHEN duplicate_object THEN NULL;
END $$;

ALTER TABLE scenes ENABLE ROW LEVEL SECURITY;
DO $$ BEGIN
    CREATE POLICY "Authenticated users can read scenes" ON scenes FOR SELECT USING (auth.role() = 'authenticated');
EXCEPTION WHEN duplicate_object THEN NULL;
END $$;

ALTER TABLE learning_units ENABLE ROW LEVEL SECURITY;
DO $$ BEGIN
    CREATE POLICY "Authenticated users can read learning units" ON learning_units FOR SELECT USING (auth.role() = 'authenticated');
EXCEPTION WHEN duplicate_object THEN NULL;
END $$;
DO $$ BEGIN
    CREATE POLICY "Authenticated users can insert learning units" ON learning_units FOR INSERT WITH CHECK (auth.role() = 'authenticated');
EXCEPTION WHEN duplicate_object THEN NULL;
END $$;
DO $$ BEGIN
    CREATE POLICY "Authenticated users can update learning units" ON learning_units FOR UPDATE USING (auth.role() = 'authenticated');
EXCEPTION WHEN duplicate_object THEN NULL;
END $$;

ALTER TABLE words ENABLE ROW LEVEL SECURITY;
DO $$ BEGIN
    CREATE POLICY "Authenticated users can read words" ON words FOR SELECT USING (auth.role() = 'authenticated');
EXCEPTION WHEN duplicate_object THEN NULL;
END $$;
DO $$ BEGIN
    CREATE POLICY "Authenticated users can insert words" ON words FOR INSERT WITH CHECK (auth.role() = 'authenticated');
EXCEPTION WHEN duplicate_object THEN NULL;
END $$;

ALTER TABLE category_levels ENABLE ROW LEVEL SECURITY;
DO $$ BEGIN
    CREATE POLICY "Users can manage own category levels" ON category_levels FOR ALL USING (auth.uid() = user_id);
EXCEPTION WHEN duplicate_object THEN NULL;
END $$;

ALTER TABLE known_words ENABLE ROW LEVEL SECURITY;
DO $$ BEGIN
    CREATE POLICY "Users can manage own known words" ON known_words FOR ALL USING (auth.uid() = user_id);
EXCEPTION WHEN duplicate_object THEN NULL;
END $$;

ALTER TABLE placement_test_results ENABLE ROW LEVEL SECURITY;
DO $$ BEGIN
    CREATE POLICY "Users can manage own placement results" ON placement_test_results FOR ALL USING (auth.uid() = user_id);
EXCEPTION WHEN duplicate_object THEN NULL;
END $$;
