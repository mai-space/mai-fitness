-- schemaVersion 2
---
CREATE TRIGGER hub_del_custom_exercises AFTER DELETE ON "custom_exercises" BEGIN INSERT INTO hub_meta (collection, key, hlc, rev, dirty, node, deleted) VALUES ('custom_exercises', OLD.id, MAX(((CAST(strftime('%s','now') AS INTEGER) * 1000 + CAST(substr(strftime('%f','now'), 4) AS INTEGER)) << 16), (SELECT COALESCE(MAX(hlc), 0) FROM hub_meta) + 1), 0, 1, '', 1) ON CONFLICT(collection, key) DO UPDATE SET hlc = excluded.hlc, dirty = 1, node = '', deleted = 1; DELETE FROM hub_meta WHERE collection = 'custom_exercises' AND key = OLD.id AND rev = 0; END;
---
CREATE TRIGGER hub_del_personal_records AFTER DELETE ON "personal_records" BEGIN INSERT INTO hub_meta (collection, key, hlc, rev, dirty, node, deleted) VALUES ('personal_records', OLD.id, MAX(((CAST(strftime('%s','now') AS INTEGER) * 1000 + CAST(substr(strftime('%f','now'), 4) AS INTEGER)) << 16), (SELECT COALESCE(MAX(hlc), 0) FROM hub_meta) + 1), 0, 1, '', 1) ON CONFLICT(collection, key) DO UPDATE SET hlc = excluded.hlc, dirty = 1, node = '', deleted = 1; DELETE FROM hub_meta WHERE collection = 'personal_records' AND key = OLD.id AND rev = 0; END;
---
CREATE TRIGGER hub_del_profiles AFTER DELETE ON "profiles" BEGIN INSERT INTO hub_meta (collection, key, hlc, rev, dirty, node, deleted) VALUES ('profiles', OLD.id, MAX(((CAST(strftime('%s','now') AS INTEGER) * 1000 + CAST(substr(strftime('%f','now'), 4) AS INTEGER)) << 16), (SELECT COALESCE(MAX(hlc), 0) FROM hub_meta) + 1), 0, 1, '', 1) ON CONFLICT(collection, key) DO UPDATE SET hlc = excluded.hlc, dirty = 1, node = '', deleted = 1; DELETE FROM hub_meta WHERE collection = 'profiles' AND key = OLD.id AND rev = 0; END;
---
CREATE TRIGGER hub_del_routine_exercises AFTER DELETE ON "routine_exercises" BEGIN INSERT INTO hub_meta (collection, key, hlc, rev, dirty, node, deleted) VALUES ('routine_exercises', OLD.id, MAX(((CAST(strftime('%s','now') AS INTEGER) * 1000 + CAST(substr(strftime('%f','now'), 4) AS INTEGER)) << 16), (SELECT COALESCE(MAX(hlc), 0) FROM hub_meta) + 1), 0, 1, '', 1) ON CONFLICT(collection, key) DO UPDATE SET hlc = excluded.hlc, dirty = 1, node = '', deleted = 1; DELETE FROM hub_meta WHERE collection = 'routine_exercises' AND key = OLD.id AND rev = 0; END;
---
CREATE TRIGGER hub_del_routines AFTER DELETE ON "routines" BEGIN INSERT INTO hub_meta (collection, key, hlc, rev, dirty, node, deleted) VALUES ('routines', OLD.id, MAX(((CAST(strftime('%s','now') AS INTEGER) * 1000 + CAST(substr(strftime('%f','now'), 4) AS INTEGER)) << 16), (SELECT COALESCE(MAX(hlc), 0) FROM hub_meta) + 1), 0, 1, '', 1) ON CONFLICT(collection, key) DO UPDATE SET hlc = excluded.hlc, dirty = 1, node = '', deleted = 1; DELETE FROM hub_meta WHERE collection = 'routines' AND key = OLD.id AND rev = 0; END;
---
CREATE TRIGGER hub_del_unlocked_achievements AFTER DELETE ON "unlocked_achievements" BEGIN INSERT INTO hub_meta (collection, key, hlc, rev, dirty, node, deleted) VALUES ('unlocked_achievements', OLD.id, MAX(((CAST(strftime('%s','now') AS INTEGER) * 1000 + CAST(substr(strftime('%f','now'), 4) AS INTEGER)) << 16), (SELECT COALESCE(MAX(hlc), 0) FROM hub_meta) + 1), 0, 1, '', 1) ON CONFLICT(collection, key) DO UPDATE SET hlc = excluded.hlc, dirty = 1, node = '', deleted = 1; DELETE FROM hub_meta WHERE collection = 'unlocked_achievements' AND key = OLD.id AND rev = 0; END;
---
CREATE TRIGGER hub_del_workout_sets AFTER DELETE ON "workout_sets" BEGIN INSERT INTO hub_meta (collection, key, hlc, rev, dirty, node, deleted) VALUES ('workout_sets', OLD.id, MAX(((CAST(strftime('%s','now') AS INTEGER) * 1000 + CAST(substr(strftime('%f','now'), 4) AS INTEGER)) << 16), (SELECT COALESCE(MAX(hlc), 0) FROM hub_meta) + 1), 0, 1, '', 1) ON CONFLICT(collection, key) DO UPDATE SET hlc = excluded.hlc, dirty = 1, node = '', deleted = 1; DELETE FROM hub_meta WHERE collection = 'workout_sets' AND key = OLD.id AND rev = 0; END;
---
CREATE TRIGGER hub_del_workouts AFTER DELETE ON "workouts" BEGIN INSERT INTO hub_meta (collection, key, hlc, rev, dirty, node, deleted) VALUES ('workouts', OLD.id, MAX(((CAST(strftime('%s','now') AS INTEGER) * 1000 + CAST(substr(strftime('%f','now'), 4) AS INTEGER)) << 16), (SELECT COALESCE(MAX(hlc), 0) FROM hub_meta) + 1), 0, 1, '', 1) ON CONFLICT(collection, key) DO UPDATE SET hlc = excluded.hlc, dirty = 1, node = '', deleted = 1; DELETE FROM hub_meta WHERE collection = 'workouts' AND key = OLD.id AND rev = 0; END;
---
CREATE TRIGGER hub_ins_custom_exercises AFTER INSERT ON "custom_exercises" BEGIN INSERT INTO hub_meta (collection, key, hlc, rev, dirty, node, deleted) VALUES ('custom_exercises', NEW.id, MAX(((CAST(strftime('%s','now') AS INTEGER) * 1000 + CAST(substr(strftime('%f','now'), 4) AS INTEGER)) << 16), (SELECT COALESCE(MAX(hlc), 0) FROM hub_meta) + 1), 0, 1, '', 0) ON CONFLICT(collection, key) DO UPDATE SET hlc = excluded.hlc, dirty = 1, node = '', deleted = 0; END;
---
CREATE TRIGGER hub_ins_personal_records AFTER INSERT ON "personal_records" BEGIN INSERT INTO hub_meta (collection, key, hlc, rev, dirty, node, deleted) VALUES ('personal_records', NEW.id, MAX(((CAST(strftime('%s','now') AS INTEGER) * 1000 + CAST(substr(strftime('%f','now'), 4) AS INTEGER)) << 16), (SELECT COALESCE(MAX(hlc), 0) FROM hub_meta) + 1), 0, 1, '', 0) ON CONFLICT(collection, key) DO UPDATE SET hlc = excluded.hlc, dirty = 1, node = '', deleted = 0; END;
---
CREATE TRIGGER hub_ins_profiles AFTER INSERT ON "profiles" BEGIN INSERT INTO hub_meta (collection, key, hlc, rev, dirty, node, deleted) VALUES ('profiles', NEW.id, MAX(((CAST(strftime('%s','now') AS INTEGER) * 1000 + CAST(substr(strftime('%f','now'), 4) AS INTEGER)) << 16), (SELECT COALESCE(MAX(hlc), 0) FROM hub_meta) + 1), 0, 1, '', 0) ON CONFLICT(collection, key) DO UPDATE SET hlc = excluded.hlc, dirty = 1, node = '', deleted = 0; END;
---
CREATE TRIGGER hub_ins_routine_exercises AFTER INSERT ON "routine_exercises" BEGIN INSERT INTO hub_meta (collection, key, hlc, rev, dirty, node, deleted) VALUES ('routine_exercises', NEW.id, MAX(((CAST(strftime('%s','now') AS INTEGER) * 1000 + CAST(substr(strftime('%f','now'), 4) AS INTEGER)) << 16), (SELECT COALESCE(MAX(hlc), 0) FROM hub_meta) + 1), 0, 1, '', 0) ON CONFLICT(collection, key) DO UPDATE SET hlc = excluded.hlc, dirty = 1, node = '', deleted = 0; END;
---
CREATE TRIGGER hub_ins_routines AFTER INSERT ON "routines" BEGIN INSERT INTO hub_meta (collection, key, hlc, rev, dirty, node, deleted) VALUES ('routines', NEW.id, MAX(((CAST(strftime('%s','now') AS INTEGER) * 1000 + CAST(substr(strftime('%f','now'), 4) AS INTEGER)) << 16), (SELECT COALESCE(MAX(hlc), 0) FROM hub_meta) + 1), 0, 1, '', 0) ON CONFLICT(collection, key) DO UPDATE SET hlc = excluded.hlc, dirty = 1, node = '', deleted = 0; END;
---
CREATE TRIGGER hub_ins_unlocked_achievements AFTER INSERT ON "unlocked_achievements" BEGIN INSERT INTO hub_meta (collection, key, hlc, rev, dirty, node, deleted) VALUES ('unlocked_achievements', NEW.id, MAX(((CAST(strftime('%s','now') AS INTEGER) * 1000 + CAST(substr(strftime('%f','now'), 4) AS INTEGER)) << 16), (SELECT COALESCE(MAX(hlc), 0) FROM hub_meta) + 1), 0, 1, '', 0) ON CONFLICT(collection, key) DO UPDATE SET hlc = excluded.hlc, dirty = 1, node = '', deleted = 0; END;
---
CREATE TRIGGER hub_ins_workout_sets AFTER INSERT ON "workout_sets" BEGIN INSERT INTO hub_meta (collection, key, hlc, rev, dirty, node, deleted) VALUES ('workout_sets', NEW.id, MAX(((CAST(strftime('%s','now') AS INTEGER) * 1000 + CAST(substr(strftime('%f','now'), 4) AS INTEGER)) << 16), (SELECT COALESCE(MAX(hlc), 0) FROM hub_meta) + 1), 0, 1, '', 0) ON CONFLICT(collection, key) DO UPDATE SET hlc = excluded.hlc, dirty = 1, node = '', deleted = 0; END;
---
CREATE TRIGGER hub_ins_workouts AFTER INSERT ON "workouts" BEGIN INSERT INTO hub_meta (collection, key, hlc, rev, dirty, node, deleted) VALUES ('workouts', NEW.id, MAX(((CAST(strftime('%s','now') AS INTEGER) * 1000 + CAST(substr(strftime('%f','now'), 4) AS INTEGER)) << 16), (SELECT COALESCE(MAX(hlc), 0) FROM hub_meta) + 1), 0, 1, '', 0) ON CONFLICT(collection, key) DO UPDATE SET hlc = excluded.hlc, dirty = 1, node = '', deleted = 0; END;
---
CREATE TRIGGER hub_upd_custom_exercises AFTER UPDATE ON "custom_exercises" BEGIN INSERT INTO hub_meta (collection, key, hlc, rev, dirty, node, deleted) VALUES ('custom_exercises', NEW.id, MAX(((CAST(strftime('%s','now') AS INTEGER) * 1000 + CAST(substr(strftime('%f','now'), 4) AS INTEGER)) << 16), (SELECT COALESCE(MAX(hlc), 0) FROM hub_meta) + 1), 0, 1, '', 0) ON CONFLICT(collection, key) DO UPDATE SET hlc = excluded.hlc, dirty = 1, node = '', deleted = 0; END;
---
CREATE TRIGGER hub_upd_personal_records AFTER UPDATE ON "personal_records" BEGIN INSERT INTO hub_meta (collection, key, hlc, rev, dirty, node, deleted) VALUES ('personal_records', NEW.id, MAX(((CAST(strftime('%s','now') AS INTEGER) * 1000 + CAST(substr(strftime('%f','now'), 4) AS INTEGER)) << 16), (SELECT COALESCE(MAX(hlc), 0) FROM hub_meta) + 1), 0, 1, '', 0) ON CONFLICT(collection, key) DO UPDATE SET hlc = excluded.hlc, dirty = 1, node = '', deleted = 0; END;
---
CREATE TRIGGER hub_upd_profiles AFTER UPDATE ON "profiles" BEGIN INSERT INTO hub_meta (collection, key, hlc, rev, dirty, node, deleted) VALUES ('profiles', NEW.id, MAX(((CAST(strftime('%s','now') AS INTEGER) * 1000 + CAST(substr(strftime('%f','now'), 4) AS INTEGER)) << 16), (SELECT COALESCE(MAX(hlc), 0) FROM hub_meta) + 1), 0, 1, '', 0) ON CONFLICT(collection, key) DO UPDATE SET hlc = excluded.hlc, dirty = 1, node = '', deleted = 0; END;
---
CREATE TRIGGER hub_upd_routine_exercises AFTER UPDATE ON "routine_exercises" BEGIN INSERT INTO hub_meta (collection, key, hlc, rev, dirty, node, deleted) VALUES ('routine_exercises', NEW.id, MAX(((CAST(strftime('%s','now') AS INTEGER) * 1000 + CAST(substr(strftime('%f','now'), 4) AS INTEGER)) << 16), (SELECT COALESCE(MAX(hlc), 0) FROM hub_meta) + 1), 0, 1, '', 0) ON CONFLICT(collection, key) DO UPDATE SET hlc = excluded.hlc, dirty = 1, node = '', deleted = 0; END;
---
CREATE TRIGGER hub_upd_routines AFTER UPDATE ON "routines" BEGIN INSERT INTO hub_meta (collection, key, hlc, rev, dirty, node, deleted) VALUES ('routines', NEW.id, MAX(((CAST(strftime('%s','now') AS INTEGER) * 1000 + CAST(substr(strftime('%f','now'), 4) AS INTEGER)) << 16), (SELECT COALESCE(MAX(hlc), 0) FROM hub_meta) + 1), 0, 1, '', 0) ON CONFLICT(collection, key) DO UPDATE SET hlc = excluded.hlc, dirty = 1, node = '', deleted = 0; END;
---
CREATE TRIGGER hub_upd_unlocked_achievements AFTER UPDATE ON "unlocked_achievements" BEGIN INSERT INTO hub_meta (collection, key, hlc, rev, dirty, node, deleted) VALUES ('unlocked_achievements', NEW.id, MAX(((CAST(strftime('%s','now') AS INTEGER) * 1000 + CAST(substr(strftime('%f','now'), 4) AS INTEGER)) << 16), (SELECT COALESCE(MAX(hlc), 0) FROM hub_meta) + 1), 0, 1, '', 0) ON CONFLICT(collection, key) DO UPDATE SET hlc = excluded.hlc, dirty = 1, node = '', deleted = 0; END;
---
CREATE TRIGGER hub_upd_workout_sets AFTER UPDATE ON "workout_sets" BEGIN INSERT INTO hub_meta (collection, key, hlc, rev, dirty, node, deleted) VALUES ('workout_sets', NEW.id, MAX(((CAST(strftime('%s','now') AS INTEGER) * 1000 + CAST(substr(strftime('%f','now'), 4) AS INTEGER)) << 16), (SELECT COALESCE(MAX(hlc), 0) FROM hub_meta) + 1), 0, 1, '', 0) ON CONFLICT(collection, key) DO UPDATE SET hlc = excluded.hlc, dirty = 1, node = '', deleted = 0; END;
---
CREATE TRIGGER hub_upd_workouts AFTER UPDATE ON "workouts" BEGIN INSERT INTO hub_meta (collection, key, hlc, rev, dirty, node, deleted) VALUES ('workouts', NEW.id, MAX(((CAST(strftime('%s','now') AS INTEGER) * 1000 + CAST(substr(strftime('%f','now'), 4) AS INTEGER)) << 16), (SELECT COALESCE(MAX(hlc), 0) FROM hub_meta) + 1), 0, 1, '', 0) ON CONFLICT(collection, key) DO UPDATE SET hlc = excluded.hlc, dirty = 1, node = '', deleted = 0; END;
---
CREATE TABLE "custom_exercises" ("id" TEXT NOT NULL, "name" TEXT NOT NULL, "equipment" INTEGER NOT NULL, "tracking" INTEGER NOT NULL, "primary_muscle" INTEGER NOT NULL, "notes" TEXT NULL, "archived" INTEGER NOT NULL DEFAULT 0 CHECK ("archived" IN (0, 1)), "created_at" INTEGER NOT NULL, PRIMARY KEY ("id"));
---
CREATE TABLE "hub_kv" ("key" TEXT NOT NULL, "value" TEXT NOT NULL, PRIMARY KEY ("key"));
---
CREATE TABLE "hub_meta" ("collection" TEXT NOT NULL, "key" TEXT NOT NULL, "hlc" INTEGER NOT NULL DEFAULT 0, "rev" INTEGER NOT NULL DEFAULT 0, "dirty" INTEGER NOT NULL DEFAULT 1 CHECK ("dirty" IN (0, 1)), "node" TEXT NOT NULL DEFAULT '', "deleted" INTEGER NOT NULL DEFAULT 0 CHECK ("deleted" IN (0, 1)), "data" TEXT NULL, PRIMARY KEY ("collection", "key"));
---
CREATE TABLE "local_settings" ("key" TEXT NOT NULL, "value" TEXT NOT NULL, PRIMARY KEY ("key"));
---
CREATE TABLE "personal_records" ("id" TEXT NOT NULL, "exercise_id" TEXT NOT NULL, "workout_id" TEXT NOT NULL, "value" REAL NOT NULL, "previous" REAL NULL, "achieved_at" INTEGER NOT NULL, "profile_id" TEXT NULL, PRIMARY KEY ("id"));
---
CREATE TABLE "profiles" ("id" TEXT NOT NULL, "name" TEXT NOT NULL, "short" TEXT NOT NULL DEFAULT '', "color" TEXT NOT NULL DEFAULT '', "kind" TEXT NOT NULL DEFAULT 'adult', "birth_year" INTEGER NULL, "user_id" TEXT NULL, "managed_by" TEXT NOT NULL DEFAULT '[]', "extra" TEXT NOT NULL DEFAULT '{}', PRIMARY KEY ("id"));
---
CREATE TABLE "routine_exercises" ("id" TEXT NOT NULL, "routine_id" TEXT NOT NULL, "exercise_id" TEXT NOT NULL, "position" INTEGER NOT NULL DEFAULT 0, "sets" INTEGER NOT NULL DEFAULT 3, "rep_min" INTEGER NOT NULL DEFAULT 8, "rep_max" INTEGER NOT NULL DEFAULT 12, "target_seconds" INTEGER NULL, "rest_seconds" INTEGER NOT NULL DEFAULT 90, PRIMARY KEY ("id"));
---
CREATE TABLE "routines" ("id" TEXT NOT NULL, "name" TEXT NOT NULL, "sort_order" INTEGER NOT NULL DEFAULT 0, "archived" INTEGER NOT NULL DEFAULT 0 CHECK ("archived" IN (0, 1)), "created_at" INTEGER NOT NULL, "profile_id" TEXT NULL, PRIMARY KEY ("id"));
---
CREATE TABLE "unlocked_achievements" ("id" TEXT NOT NULL, "achievement_id" TEXT NULL, "profile_id" TEXT NULL, "unlocked_at" INTEGER NOT NULL, "seen" INTEGER NOT NULL DEFAULT 0 CHECK ("seen" IN (0, 1)), PRIMARY KEY ("id"));
---
CREATE TABLE "workout_sets" ("id" TEXT NOT NULL, "workout_id" TEXT NOT NULL, "exercise_id" TEXT NOT NULL, "exercise_order" INTEGER NOT NULL, "set_index" INTEGER NOT NULL, "weight_kg" REAL NULL, "reps" INTEGER NULL, "seconds" INTEGER NULL, "done" INTEGER NOT NULL DEFAULT 0 CHECK ("done" IN (0, 1)), "completed_at" INTEGER NULL, "rep_min" INTEGER NULL, "rep_max" INTEGER NULL, "rest_seconds" INTEGER NULL, PRIMARY KEY ("id"));
---
CREATE TABLE "workouts" ("id" TEXT NOT NULL, "routine_id" TEXT NULL, "name" TEXT NOT NULL, "started_at" INTEGER NOT NULL, "finished_at" INTEGER NULL, "note" TEXT NULL, "profile_id" TEXT NULL, PRIMARY KEY ("id"));
---
CREATE INDEX idx_hub_meta_dirty ON hub_meta (dirty, collection);
---
CREATE INDEX idx_hub_meta_hlc ON hub_meta (hlc);
---
CREATE INDEX idx_routine_exercises_routine ON routine_exercises (routine_id, position);
---
CREATE INDEX idx_workout_sets_exercise ON workout_sets (exercise_id, done);
---
CREATE INDEX idx_workout_sets_workout ON workout_sets (workout_id, exercise_order, set_index);
---
CREATE INDEX idx_workouts_profile ON workouts (profile_id, started_at);
---
CREATE INDEX idx_workouts_started ON workouts (started_at);
