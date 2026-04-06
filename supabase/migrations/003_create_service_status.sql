-- Service status table — single row checked by the app on launch
CREATE TABLE IF NOT EXISTS service_status (
    id INT PRIMARY KEY DEFAULT 1 CHECK (id = 1),
    status TEXT DEFAULT 'operational',
    message TEXT DEFAULT NULL,
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

INSERT INTO service_status (status) VALUES ('operational')
ON CONFLICT (id) DO NOTHING;

-- RLS
ALTER TABLE service_status ENABLE ROW LEVEL SECURITY;

-- Allow anon to read status (app checks on launch)
CREATE POLICY "anon_read_status" ON service_status
    FOR SELECT TO anon
    USING (true);

-- Only service_role can update status
CREATE POLICY "service_update_status" ON service_status
    FOR UPDATE TO service_role
    USING (true)
    WITH CHECK (true);
