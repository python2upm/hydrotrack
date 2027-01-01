-- HydroTrack database schema (SQLite / sqflite)  |  schema version 2
-- NOTE for Flutter: foreign keys are OFF by default in SQLite.
-- In sqflite call:  onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON')

PRAGMA foreign_keys = ON;

-- 1. USERS -------------------------------------------------------------
CREATE TABLE users (
  id            INTEGER PRIMARY KEY AUTOINCREMENT,
  username      TEXT NOT NULL UNIQUE COLLATE NOCASE,
  password_hash TEXT NOT NULL,                 -- salted hash, never the real password
  salt          TEXT NOT NULL,
  display_name  TEXT,                          -- optional; app shows username if NULL
  unit          TEXT NOT NULL DEFAULT 'ml'     CHECK (unit  IN ('ml','oz')),   -- display only
  theme         TEXT NOT NULL DEFAULT 'system' CHECK (theme IN ('system','light','dark')),
  tier          TEXT NOT NULL DEFAULT 'free'   CHECK (tier  IN ('free','plus')),
  tier_sig      TEXT,                          -- optional anti-tamper signature of tier
  created_at    TEXT NOT NULL                  -- ISO 8601
);

-- 2. GOAL SETTINGS (one row per user) ------------------------------------
CREATE TABLE goal_settings (
  user_id      INTEGER PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
  base_goal_ml INTEGER NOT NULL DEFAULT 2000 CHECK (base_goal_ml BETWEEN 500 AND 10000)
);

-- 3. INTAKE LOGS (every drink) -------------------------------------------
CREATE TABLE intake_logs (
  id        INTEGER PRIMARY KEY AUTOINCREMENT,
  user_id   INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  date      TEXT NOT NULL,                     -- yyyy-MM-dd (local date)
  volume_ml INTEGER NOT NULL CHECK (volume_ml > 0),
  logged_at TEXT NOT NULL,                     -- ISO 8601 timestamp (editable)
  source    TEXT NOT NULL CHECK (source IN ('quick','hold','custom','notification'))
);
CREATE INDEX idx_intake_user_date ON intake_logs(user_id, date);

-- 4. DAILY RECORDS (one row per user per day) ------------------------------
CREATE TABLE daily_records (
  id                INTEGER PRIMARY KEY AUTOINCREMENT,
  user_id           INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  date              TEXT NOT NULL,
  total_ml          INTEGER NOT NULL DEFAULT 0 CHECK (total_ml >= 0),
  effective_goal_ml INTEGER NOT NULL CHECK (effective_goal_ml BETWEEN 500 AND 10000),
  goal_reached_at   TEXT,                      -- time the day's total first reached the goal
  goal_met          INTEGER NOT NULL DEFAULT 0 CHECK (goal_met IN (0,1)),
  UNIQUE (user_id, date)
);

-- 5. GOAL ADJUSTMENTS (Smart Goal, HydroTrack+, per day) -------------------
CREATE TABLE goal_adjustments (
  id               INTEGER PRIMARY KEY AUTOINCREMENT,
  user_id          INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  date             TEXT NOT NULL,
  exercise_on      INTEGER NOT NULL DEFAULT 0 CHECK (exercise_on IN (0,1)),
  exercise_minutes INTEGER DEFAULT 0,
  hot_weather_on   INTEGER NOT NULL DEFAULT 0 CHECK (hot_weather_on IN (0,1)),
  UNIQUE (user_id, date),
  CHECK (exercise_on = 0 OR COALESCE(exercise_minutes, 0) > 0)
);

-- 6. REMINDERS (specific times) ------------------------------------------
CREATE TABLE reminders (
  id      INTEGER PRIMARY KEY AUTOINCREMENT,
  user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  time    TEXT NOT NULL CHECK (time GLOB '[0-2][0-9]:[0-5][0-9]'),   -- HH:mm
  enabled INTEGER NOT NULL DEFAULT 1 CHECK (enabled IN (0,1)),
  UNIQUE (user_id, time)
);

-- 7. REMINDER SETTINGS (one row per user) --------------------------------
CREATE TABLE reminder_settings (
  user_id         INTEGER PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
  mode            TEXT NOT NULL DEFAULT 'every' CHECK (mode IN ('every','times')),
  interval_hours  INTEGER NOT NULL DEFAULT 2 CHECK (interval_hours BETWEEN 1 AND 4),
  active_start    TEXT NOT NULL DEFAULT '07:00' CHECK (active_start GLOB '[0-2][0-9]:[0-5][0-9]'),
  active_end      TEXT NOT NULL DEFAULT '23:00' CHECK (active_end   GLOB '[0-2][0-9]:[0-5][0-9]'),
  morning_checkin INTEGER NOT NULL DEFAULT 1 CHECK (morning_checkin IN (0,1)),
  vibration_only  INTEGER NOT NULL DEFAULT 1 CHECK (vibration_only  IN (0,1)),
  pause_at_goal   INTEGER NOT NULL DEFAULT 1 CHECK (pause_at_goal   IN (0,1)),
  CHECK (active_start <> active_end)           -- FR-8.2
);

-- One device can deliver reminders for only one local account at a time.
CREATE TABLE reminder_delivery (
  slot       INTEGER PRIMARY KEY CHECK (slot = 1),
  user_id    INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  bonus_date TEXT NOT NULL,
  bonus_ml   INTEGER NOT NULL DEFAULT 0,
  drink_reply_id TEXT,
  goal_reply_id  TEXT
);

-- 8. STREAKS (one row per user) ------------------------------------------
CREATE TABLE streaks (
  user_id             INTEGER PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
  current_streak      INTEGER NOT NULL DEFAULT 0 CHECK (current_streak >= 0),
  longest_streak      INTEGER NOT NULL DEFAULT 0 CHECK (longest_streak >= 0),
  last_evaluated_date TEXT
);

-- 9. BADGES (fixed list) -------------------------------------------------
CREATE TABLE badges (
  id   INTEGER PRIMARY KEY AUTOINCREMENT,
  days INTEGER NOT NULL UNIQUE CHECK (days IN (3,7,30)),
  name TEXT NOT NULL
);

-- 10. USER BADGES (who earned what; once only) ---------------------------
CREATE TABLE user_badges (
  id        INTEGER PRIMARY KEY AUTOINCREMENT,
  user_id   INTEGER NOT NULL REFERENCES users(id)  ON DELETE CASCADE,
  badge_id  INTEGER NOT NULL REFERENCES badges(id) ON DELETE CASCADE,
  earned_at TEXT NOT NULL,
  UNIQUE (user_id, badge_id)                   -- FR-6.2: no duplicate badges
);

-- SEED DATA ----------------------------------------------------------------
INSERT INTO badges (days, name) VALUES
  (3,  '3-Day Streak'),
  (7,  '7-Day Streak'),
  (30, '30-Day Streak');

-- Auto-create default rows whenever a user registers
CREATE TRIGGER trg_user_defaults AFTER INSERT ON users
BEGIN
  INSERT INTO goal_settings (user_id)     VALUES (NEW.id);
  INSERT INTO reminder_settings (user_id) VALUES (NEW.id);
  INSERT INTO streaks (user_id)           VALUES (NEW.id);
END;

PRAGMA user_version = 2;
