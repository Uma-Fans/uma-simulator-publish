package services.training.tables.TrainingSessionTable

import services.system.tables.TableInitializer

object TrainingSessionTableInitializer extends TableInitializer(
  """CREATE TABLE training_sessions (
     |  career_id TEXT NOT NULL REFERENCES careers(id) ON DELETE CASCADE,
     |  id TEXT NOT NULL,
     |  turn INTEGER NOT NULL,
     |  state TEXT NOT NULL,
     |  layout_version INTEGER NOT NULL DEFAULT 1,
     |  PRIMARY KEY (career_id,id),
     |  UNIQUE (career_id,turn)
     |)""".stripMargin)
