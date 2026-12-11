-- An Idempotency-Key replays only the request it was first used for: the API stores a SHA-256 of
-- method + path + body and refuses a replay whose request differs. Rows written before this
-- migration keep NULL and are matched on method only.
ALTER TABLE tracking.idempotency ADD COLUMN IF NOT EXISTS request_hash text;
