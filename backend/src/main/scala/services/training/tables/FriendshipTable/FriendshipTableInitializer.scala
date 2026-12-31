package services.training.tables.FriendshipTable

import services.system.tables.TableInitializer

object FriendshipTableInitializer extends TableInitializer(
  """CREATE TABLE friendships (
     |  career_id TEXT NOT NULL,
     |  low_id INTEGER NOT NULL,
     |  high_id INTEGER NOT NULL,
     |  level INTEGER NOT NULL CHECK (level BETWEEN 0 AND 100),
     |  PRIMARY KEY (career_id,low_id,high_id),
     |  CHECK (low_id < high_id),
     |  FOREIGN KEY (career_id,low_id) REFERENCES runners(career_id,runner_id) ON DELETE CASCADE,
     |  FOREIGN KEY (career_id,high_id) REFERENCES runners(career_id,runner_id) ON DELETE CASCADE
     |)""".stripMargin)
