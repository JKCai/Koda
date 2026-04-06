-- Level Challenge feature
-- Allows users to retake placement tests per-category once per week
-- Tracks which questions were used to ensure variety on retakes

-- Add last_test_date to category_levels for weekly cooldown
ALTER TABLE category_levels ADD COLUMN IF NOT EXISTS last_test_date TIMESTAMPTZ;

-- Add question_ids to placement_test_results to track which questions were used
ALTER TABLE placement_test_results ADD COLUMN IF NOT EXISTS question_ids TEXT[] DEFAULT '{}';

-- Add single-category flag to placement_test_results
ALTER TABLE placement_test_results ADD COLUMN IF NOT EXISTS category TEXT;
