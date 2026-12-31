package services.career.tables.CareerTable

import services.system.tables.TableInitializer

object CareerTableInitializer extends TableInitializer(
  """CREATE TABLE careers (
     |  id TEXT PRIMARY KEY,
     |  owner_id TEXT NOT NULL REFERENCES accounts(user_id),
     |  revision INTEGER NOT NULL CHECK (revision >= 0),
     |  state TEXT NOT NULL,
     |  modified BIGINT NOT NULL,
     |  trainee_profile INTEGER NOT NULL DEFAULT 0,
     |  turn_no INTEGER NOT NULL DEFAULT 1,
     |  career_status TEXT NOT NULL DEFAULT 'Exploring',
     |  state_format INTEGER NOT NULL DEFAULT 1
     |)""".stripMargin,
  "CREATE INDEX career_owner ON careers(owner_id, modified)")
