package services.system.tables.SchemaHistoryTable

import services.system.tables.TableInitializer

object SchemaHistoryTableInitializer extends TableInitializer(
  """CREATE TABLE schema_history (
     |  version INTEGER PRIMARY KEY,
     |  checksum TEXT NOT NULL
     |)""".stripMargin)
