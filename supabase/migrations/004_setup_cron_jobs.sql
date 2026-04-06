-- Requires pg_cron extension (enabled by default on Supabase Pro)
-- Run these in the Supabase SQL Editor after the tables are created.

-- 1. Auto-delete events older than 90 days (cost control)
SELECT cron.schedule(
    'cleanup-old-events',
    '0 3 * * *',
    $$DELETE FROM app_events WHERE timestamp < NOW() - INTERVAL '90 days'$$
);

-- 2. Budget alert: runs every hour
SELECT cron.schedule(
    'budget-alert-check',
    '0 * * * *',
    $$
    DO $$
    DECLARE
        daily_cost NUMERIC;
    BEGIN
        SELECT
            COUNT(*) FILTER (WHERE category = 'API' AND event = 'api_call_made') * 0.001 +
            COUNT(*) FILTER (WHERE category = 'API' AND event LIKE '%image%') * 0.039
        INTO daily_cost
        FROM app_events
        WHERE timestamp > CURRENT_DATE;

        IF daily_cost > 8 THEN
            INSERT INTO alert_notifications (type, message, severity)
            VALUES ('budget', 'Daily API cost has exceeded $8: $' || daily_cost, 'critical');
        END IF;
    END $$;
    $$
);

-- 3. Error spike alert: runs every 15 minutes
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

-- 4. Crash rate alert: runs every hour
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
            IF crash_rate > 1.0 THEN
                INSERT INTO alert_notifications (type, message, severity)
                VALUES ('crash_rate', 'Crash rate is ' || crash_rate || '% in the last hour', 'critical');
            END IF;
        END IF;
    END $$;
    $$
);
