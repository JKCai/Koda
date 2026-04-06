-- App events table for observability & logging
CREATE TABLE IF NOT EXISTS app_events (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    timestamp TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    category TEXT NOT NULL,
    event TEXT NOT NULL,
    severity TEXT NOT NULL DEFAULT 'info',
    metadata JSONB DEFAULT '{}',
    user_id UUID REFERENCES auth.users(id) ON DELETE SET NULL,
    app_version TEXT,
    ios_version TEXT,
    device_model TEXT,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- Index for querying recent events
CREATE INDEX idx_events_timestamp ON app_events (timestamp DESC);
CREATE INDEX idx_events_severity ON app_events (severity) WHERE severity IN ('error', 'critical');
CREATE INDEX idx_events_category ON app_events (category, event);

-- RLS
ALTER TABLE app_events ENABLE ROW LEVEL SECURITY;

-- Allow anon inserts (the app uses the anon key to log events)
CREATE POLICY "anon_insert_events" ON app_events
    FOR INSERT TO anon
    WITH CHECK (true);

-- Only service_role can read events (for dashboards/cron jobs)
CREATE POLICY "service_read_events" ON app_events
    FOR SELECT TO service_role
    USING (true);
