package services.career.tables.RunnerTable

import services.system.tables.TableInitializer

object RunnerTableInitializer extends TableInitializer(
  """CREATE TABLE runners (
     |  career_id TEXT NOT NULL REFERENCES careers(id) ON DELETE CASCADE,
     |  runner_id INTEGER NOT NULL,
     |  character_id INTEGER NOT NULL,
     |  profile_id INTEGER NOT NULL,
     |  state TEXT NOT NULL,
     |  state_format INTEGER NOT NULL DEFAULT 1,
     |  PRIMARY KEY (career_id,runner_id),
     |  UNIQUE (career_id,character_id),
     |  CHECK (profile_id / 100 = character_id)
     |)""".stripMargin)
