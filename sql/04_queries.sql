-- Run these with: docker compose exec db psql -U postgres -d blog -f /sql/04_queries.sql
-- Or paste them one by one in psql to see each result.

-- ── Full-text search ──────────────────────────────────────────────────────────
-- @@ operator: does the document match the query?
-- ts_rank: how well does it match? (higher = more relevant)
-- Uses idx_posts_search (GIN) — no seq scan
SELECT
  title,
  author,
  ts_rank(search_vec, query) AS rank
FROM posts, to_tsquery('english', 'index & postgres') AS query
WHERE published = true
  AND search_vec @@ query
ORDER BY rank DESC;

-- ── Array containment ────────────────────────────────────────────────────────
-- @>  means "contains all of"
-- &&  means "overlaps with (any of)"
-- Uses idx_posts_tags (GIN)
SELECT title, tags
FROM posts
WHERE tags @> ARRAY['postgres', 'performance'];

SELECT title, tags
FROM posts
WHERE tags && ARRAY['docker', 'devops'];

-- ── EXPLAIN ANALYZE ──────────────────────────────────────────────────────────
-- Actual execution plan with real timings.
-- Look for: Index Scan (good) vs Seq Scan (may be fine for small tables)
-- Rows= shows estimated vs actual rows — large gaps mean stale statistics (run ANALYZE)
EXPLAIN ANALYZE
SELECT title, author
FROM posts
WHERE search_vec @@ to_tsquery('english', 'postgres');

EXPLAIN ANALYZE
SELECT title FROM posts WHERE published = true ORDER BY created_at DESC LIMIT 10;

-- ── CTE: top commenter per post ───────────────────────────────────────────────
-- WITH creates a named subquery — runs once, referenced multiple times
WITH comment_counts AS (
  SELECT post_id, author, COUNT(*) AS cnt
  FROM comments
  GROUP BY post_id, author
),
ranked AS (
  SELECT *,
    ROW_NUMBER() OVER (PARTITION BY post_id ORDER BY cnt DESC) AS rn
  FROM comment_counts
)
SELECT
  p.title,
  r.author   AS top_commenter,
  r.cnt      AS comment_count
FROM ranked r
JOIN posts p ON p.id = r.post_id
WHERE r.rn = 1
ORDER BY r.cnt DESC;

-- ── Window function: running comment total per post ───────────────────────────
-- SUM(...) OVER (...) computes a cumulative total within each post partition
SELECT
  p.title,
  DATE_TRUNC('day', c.created_at)::DATE                                        AS day,
  COUNT(*)                                                                       AS daily_comments,
  SUM(COUNT(*)) OVER (
    PARTITION BY c.post_id
    ORDER BY DATE_TRUNC('day', c.created_at)
  )                                                                              AS running_total
FROM comments c
JOIN posts p ON p.id = c.post_id
GROUP BY p.title, c.post_id, DATE_TRUNC('day', c.created_at)
ORDER BY p.title, day;
