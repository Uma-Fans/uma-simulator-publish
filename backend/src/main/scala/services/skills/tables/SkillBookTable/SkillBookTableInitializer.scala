package services.skills.tables.SkillBookTable

import services.system.tables.TableInitializer

object SkillBookTableInitializer extends TableInitializer(
  """CREATE TABLE skill_books (
     |  career_id TEXT NOT NULL,
     |  runner_id INTEGER NOT NULL,
     |  book TEXT NOT NULL,
     |  state_format INTEGER NOT NULL DEFAULT 1,
     |  PRIMARY KEY (career_id,runner_id),
     |  FOREIGN KEY (career_id,runner_id) REFERENCES runners(career_id,runner_id) ON DELETE CASCADE
     |)""".stripMargin)
