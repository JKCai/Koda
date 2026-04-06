-- Alert notifications table for the alerting system
CREATE TABLE IF NOT EXISTS alert_notifications (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    type TEXT NOT NULL,
    message TEXT NOT NULL,
    severity TEXT NOT NULL DEFAULT 'warning',
    acknowledged BOOLEAN DEFAULT FALSE,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- RLS
ALTER TABLE alert_notifications ENABLE ROW LEVEL SECURITY;

-- Only service_role can read/write alerts
CREATE POLICY "service_manage_alerts" ON alert_notifications
    FOR ALL TO service_role
    USING (true)
    WITH CHECK (true);
