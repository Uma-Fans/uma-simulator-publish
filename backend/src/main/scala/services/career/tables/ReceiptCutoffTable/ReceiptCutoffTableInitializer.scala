package services.career.tables.ReceiptCutoffTable

import services.system.tables.TableInitializer

object ReceiptCutoffTableInitializer extends TableInitializer(
  """CREATE TABLE receipt_cutoff (
     |  singleton INTEGER PRIMARY KEY CHECK(singleton = 1),
     |  first_open_day INTEGER NOT NULL CHECK(first_open_day >= 0)
     |)""".stripMargin,
  "INSERT INTO receipt_cutoff(singleton,first_open_day) VALUES(1,0)")
