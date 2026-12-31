package services.career.tables.CommandReceiptTable

import services.system.tables.TableInitializer

object CommandReceiptTableInitializer extends TableInitializer(
  """CREATE TABLE command_receipts (
     |  owner_id TEXT NOT NULL REFERENCES accounts(user_id),
     |  request_id TEXT NOT NULL,
     |  fingerprint TEXT NOT NULL,
     |  response TEXT NOT NULL,
     |  operation TEXT,
     |  format INTEGER NOT NULL DEFAULT 1,
     |  created_ms BIGINT,
     |  issue_day INTEGER CHECK(issue_day >= 0),
     |  PRIMARY KEY (owner_id,request_id)
     |)""".stripMargin,
  "CREATE INDEX receipt_expiry ON command_receipts(issue_day,owner_id,request_id) WHERE issue_day IS NOT NULL")
