package services.race.tables.RaceInputChunkTable

import services.system.tables.TableInitializer

object RaceInputChunkTableInitializer extends TableInitializer(
  """CREATE TABLE race_input_chunks (
     |  career_id TEXT NOT NULL,
     |  attempt_id TEXT NOT NULL,
     |  from_tick INTEGER NOT NULL CHECK (from_tick >= 0),
     |  until_tick INTEGER NOT NULL CHECK (until_tick > from_tick),
     |  format INTEGER NOT NULL,
     |  inputs TEXT NOT NULL,
     |  PRIMARY KEY (career_id,attempt_id,from_tick),
     |  FOREIGN KEY (career_id,attempt_id) REFERENCES race_attempts(career_id,id) ON DELETE CASCADE
     |)""".stripMargin)
