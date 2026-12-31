package services.account.tables.AccountTable

import services.system.tables.TableInitializer

object AccountTableInitializer extends TableInitializer(
  """CREATE TABLE accounts (
     |  user_id TEXT PRIMARY KEY,
     |  name TEXT NOT NULL UNIQUE,
     |  salt TEXT NOT NULL,
     |  digest TEXT NOT NULL
     |)""".stripMargin)
