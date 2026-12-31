package services.account.tables.SessionTable

import services.system.tables.TableInitializer

object SessionTableInitializer extends TableInitializer(
  """CREATE TABLE sessions (
     |  token_hash TEXT PRIMARY KEY,
     |  user_id TEXT NOT NULL REFERENCES accounts(user_id) ON DELETE CASCADE,
     |  expires BIGINT NOT NULL
     |)""".stripMargin,
  "CREATE INDEX session_expiry ON sessions(expires,token_hash)")
