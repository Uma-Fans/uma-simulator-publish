package services.race.tables.RaceAttemptTable

import services.system.tables.TableInitializer

object RaceAttemptTableInitializer extends TableInitializer(
  """CREATE TABLE race_attempts (
     |  career_id TEXT NOT NULL REFERENCES careers(id) ON DELETE CASCADE,
     |  id TEXT NOT NULL,
     |  turn INTEGER NOT NULL,
     |  tick INTEGER NOT NULL,
     |  status TEXT NOT NULL CHECK (status IN ('Pending','Finished','Superseded')),
     |  state TEXT NOT NULL,
     |  controller TEXT,
     |  held_until BIGINT NOT NULL DEFAULT 0,
     |  state_format INTEGER NOT NULL DEFAULT 1,
     |  last_sequence INTEGER NOT NULL DEFAULT -1,
     |  result_json TEXT,
     |  result_format INTEGER NOT NULL DEFAULT 1,
     |  PRIMARY KEY (career_id,id)
     |)""".stripMargin,
  "CREATE UNIQUE INDEX one_pending_race ON race_attempts(career_id) WHERE status = 'Pending'")
