-- Run these with: docker compose exec db psql -U postgres -d blog

-- ── ACID transaction: publish post + audit log atomically ─────────────────────
-- Either both succeed or neither does.
-- If the INSERT fails, the UPDATE is also rolled back.
BEGIN;
  UPDATE posts
  SET published = true, updated_at = NOW()
  WHERE id = 5;  -- the draft post

  INSERT INTO audit_log (action, target, actor)
  VALUES ('publish', 'post:5', 'bob');
COMMIT;

-- Verify both happened
SELECT id, title, published FROM posts WHERE id = 5;
SELECT * FROM audit_log ORDER BY created_at DESC LIMIT 1;

-- ── Rollback on error ─────────────────────────────────────────────────────────
-- Simulate a failure mid-transaction: the whole thing rolls back
BEGIN;
  UPDATE posts SET title = 'Changed title' WHERE id = 1;
  -- Pretend something went wrong:
ROLLBACK;

-- Title is unchanged
SELECT id, title FROM posts WHERE id = 1;

-- ── SAVEPOINT: partial rollback ───────────────────────────────────────────────
-- Rollback to a savepoint without aborting the whole transaction
BEGIN;
  INSERT INTO comments (post_id, author, body) VALUES (1, 'test', 'first comment');
  SAVEPOINT before_second;
  INSERT INTO comments (post_id, author, body) VALUES (1, 'test', 'second comment');
  ROLLBACK TO SAVEPOINT before_second;  -- undo only the second insert
COMMIT;  -- first comment is committed, second is not

SELECT * FROM comments WHERE author = 'test';

-- ── Read committed vs repeatable read ────────────────────────────────────────
-- Default: READ COMMITTED — each statement sees the latest committed data
-- REPEATABLE READ — entire transaction sees the same snapshot
-- SERIALIZABLE — strongest: detects anomalies even across transactions

-- Open two psql sessions to see the difference:
-- Session 1:
BEGIN ISOLATION LEVEL REPEATABLE READ;
  SELECT COUNT(*) FROM posts;  -- see N rows
  -- (Session 2 inserts a post here)
  SELECT COUNT(*) FROM posts;  -- still N rows (snapshot frozen at BEGIN)
ROLLBACK;
