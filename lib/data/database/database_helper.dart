import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

class DatabaseHelper {
  DatabaseHelper._();

  static final DatabaseHelper instance = DatabaseHelper._();

  static const String databaseName = 'hydrotrack.db';
  static const int databaseVersion = 2;

  Database? _database;

  Future<Database> get database => getDatabase();

  Future<Database> getDatabase({String? path, bool inMemory = false}) async {
    if (_database != null) {
      return _database!;
    }

    final String databasePath = inMemory
        ? inMemoryDatabasePath
        : path ?? await _defaultDatabasePath();

    _database = await openDatabase(
      databasePath,
      version: databaseVersion,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );

    return _database!;
  }

  Future<String> _defaultDatabasePath() async {
    final String databasesPath = await getDatabasesPath();
    return join(databasesPath, databaseName);
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
CREATE TABLE users (
  id            INTEGER PRIMARY KEY AUTOINCREMENT,
  username      TEXT NOT NULL UNIQUE COLLATE NOCASE,
  password_hash TEXT NOT NULL,
  salt          TEXT NOT NULL,
  display_name  TEXT,
  unit          TEXT NOT NULL DEFAULT 'ml'
                CHECK (unit  IN ('ml','oz')),
  theme         TEXT NOT NULL DEFAULT 'system'
                CHECK (theme IN ('system','light','dark')),
  tier          TEXT NOT NULL DEFAULT 'free'
                CHECK (tier  IN ('free','plus')),
  tier_sig      TEXT,
  created_at    TEXT NOT NULL
)''');

    await db.execute('''
CREATE TABLE goal_settings (
  user_id      INTEGER PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
  base_goal_ml INTEGER NOT NULL DEFAULT 2000
               CHECK (base_goal_ml BETWEEN 500 AND 10000)
)''');

    await db.execute('''
CREATE TABLE intake_logs (
  id        INTEGER PRIMARY KEY AUTOINCREMENT,
  user_id   INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  date      TEXT NOT NULL,
  volume_ml INTEGER NOT NULL CHECK (volume_ml > 0),
  logged_at TEXT NOT NULL,
  source    TEXT NOT NULL
            CHECK (source IN ('quick','hold','custom','notification'))
)''');
    await db.execute(
      'CREATE INDEX idx_intake_user_date ON intake_logs(user_id, date)',
    );

    await db.execute('''
CREATE TABLE daily_records (
  id                INTEGER PRIMARY KEY AUTOINCREMENT,
  user_id           INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  date              TEXT NOT NULL,
  total_ml          INTEGER NOT NULL DEFAULT 0 CHECK (total_ml >= 0),
  effective_goal_ml INTEGER NOT NULL
                    CHECK (effective_goal_ml BETWEEN 500 AND 10000),
  goal_reached_at   TEXT,
  goal_met          INTEGER NOT NULL DEFAULT 0 CHECK (goal_met IN (0,1)),
  UNIQUE (user_id, date)
)''');

    await db.execute('''
CREATE TABLE goal_adjustments (
  id               INTEGER PRIMARY KEY AUTOINCREMENT,
  user_id          INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  date             TEXT NOT NULL,
  exercise_on      INTEGER NOT NULL DEFAULT 0 CHECK (exercise_on IN (0,1)),
  exercise_minutes INTEGER DEFAULT 0,
  hot_weather_on   INTEGER NOT NULL DEFAULT 0 CHECK (hot_weather_on IN (0,1)),
  UNIQUE (user_id, date),
  CHECK (exercise_on = 0 OR COALESCE(exercise_minutes, 0) > 0)
)''');

    await db.execute('''
CREATE TABLE reminders (
  id      INTEGER PRIMARY KEY AUTOINCREMENT,
  user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  time    TEXT NOT NULL CHECK (time GLOB '[0-2][0-9]:[0-5][0-9]'),
  enabled INTEGER NOT NULL DEFAULT 1 CHECK (enabled IN (0,1)),
  UNIQUE (user_id, time)
)''');

    await db.execute('''
CREATE TABLE reminder_settings (
  user_id         INTEGER PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
  mode            TEXT NOT NULL DEFAULT 'every'
                  CHECK (mode IN ('every','times')),
  interval_hours  INTEGER NOT NULL DEFAULT 2
                  CHECK (interval_hours BETWEEN 1 AND 4),
  active_start    TEXT NOT NULL DEFAULT '07:00'
                  CHECK (active_start GLOB '[0-2][0-9]:[0-5][0-9]'),
  active_end      TEXT NOT NULL DEFAULT '23:00'
                  CHECK (active_end GLOB '[0-2][0-9]:[0-5][0-9]'),
  morning_checkin INTEGER NOT NULL DEFAULT 1 CHECK (morning_checkin IN (0,1)),
  vibration_only  INTEGER NOT NULL DEFAULT 1 CHECK (vibration_only IN (0,1)),
  pause_at_goal   INTEGER NOT NULL DEFAULT 1 CHECK (pause_at_goal IN (0,1)),
  CHECK (active_start <> active_end)
)''');

    await db.execute('''
CREATE TABLE streaks (
  user_id             INTEGER PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
  current_streak      INTEGER NOT NULL DEFAULT 0 CHECK (current_streak >= 0),
  longest_streak      INTEGER NOT NULL DEFAULT 0 CHECK (longest_streak >= 0),
  last_evaluated_date TEXT
)''');

    await db.execute('''
CREATE TABLE badges (
  id   INTEGER PRIMARY KEY AUTOINCREMENT,
  days INTEGER NOT NULL UNIQUE CHECK (days IN (3,7,30)),
  name TEXT NOT NULL
)''');

    await db.execute('''
CREATE TABLE user_badges (
  id        INTEGER PRIMARY KEY AUTOINCREMENT,
  user_id   INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  badge_id  INTEGER NOT NULL REFERENCES badges(id) ON DELETE CASCADE,
  earned_at TEXT NOT NULL,
  UNIQUE (user_id, badge_id)
)''');

    await db.execute(
      "INSERT INTO badges (days, name) VALUES (3, '3-Day Streak')",
    );
    await db.execute(
      "INSERT INTO badges (days, name) VALUES (7, '7-Day Streak')",
    );
    await db.execute(
      "INSERT INTO badges (days, name) VALUES (30, '30-Day Streak')",
    );

    await db.execute('''
CREATE TRIGGER trg_user_defaults AFTER INSERT ON users
BEGIN
  INSERT INTO goal_settings (user_id)     VALUES (NEW.id);
  INSERT INTO reminder_settings (user_id) VALUES (NEW.id);
  INSERT INTO streaks (user_id)           VALUES (NEW.id);
END''');
    await _createReminderDelivery(db);
  }

  Future<void> _createReminderDelivery(Database db) => db.execute('''
CREATE TABLE reminder_delivery (
  slot       INTEGER PRIMARY KEY CHECK (slot = 1),
  user_id    INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  bonus_date TEXT NOT NULL,
  bonus_ml   INTEGER NOT NULL DEFAULT 0,
  drink_reply_id TEXT,
  goal_reply_id  TEXT
)''');

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) await _createReminderDelivery(db);
  }

  Future<void> close() async {
    await _database?.close();
    _database = null;
  }

  Future<void> resetDatabase({bool inMemory = false, String? path}) async {
    await close();
    if (inMemory) {
      await getDatabase(inMemory: true);
      return;
    }

    final String databasePath = path ?? await _defaultDatabasePath();
    await deleteDatabase(databasePath);
  }
}
