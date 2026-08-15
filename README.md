# Postgres Demo

> Learn PostgreSQL by running a real Blog API — indexes, full-text search, EXPLAIN ANALYZE, CTEs, window functions, and ACID transactions.

## What you'll learn

- **Generated columns** — `TSVECTOR` maintained automatically from title + body
- **B-tree vs GIN indexes** — when to use each, and how to verify with EXPLAIN ANALYZE
- **Full-text search** — `@@`, `to_tsquery`, `ts_rank` without any external search engine
- **Array operators** — `@>` (contains), `&&` (overlaps) on `TEXT[]` columns
- **EXPLAIN ANALYZE** — read the actual query plan; spot seq scans and missing indexes
- **CTEs** — `WITH` clauses for readable, reusable subqueries
- **Window functions** — `ROW_NUMBER()`, `SUM() OVER (PARTITION BY ...)`
- **ACID transactions** — `BEGIN/COMMIT`, `ROLLBACK`, `SAVEPOINT`, isolation levels

## Architecture

```
  ┌──────────────────────────────────────────────────────────┐
  │  docker-compose                                          │
  │                                                          │
  │  ┌─────────────────────┐    ┌────────────────────────┐  │
  │  │  api (port 3000)    │    │  db                    │  │
  │  │  Bun + postgres.js  │───►│  postgres:16-alpine    │  │
  │  │                     │    │                        │  │
  │  │  GET /posts         │    │  tables:               │  │
  │  │  GET /posts?q=...   │    │    posts               │  │
  │  │  GET /posts?tag=... │    │    comments            │  │
  │  │  GET /posts/:id     │    │    audit_log           │  │
  │  │  POST /posts        │    │                        │  │
  │  │  GET /stats         │    │  indexes:              │  │
  │  └─────────────────────┘    │    GIN (search_vec)    │  │
  │                             │    GIN (tags)          │  │
  │                             │    B-tree (created_at) │  │
  │                             │    partial (published) │  │
  │                             └────────────────────────┘  │
  └──────────────────────────────────────────────────────────┘
```

## Schema

```sql
posts
  id          SERIAL PRIMARY KEY
  title       TEXT
  body        TEXT
  author      TEXT
  tags        TEXT[]      -- array column, indexed with GIN
  published   BOOLEAN
  search_vec  TSVECTOR    -- GENERATED ALWAYS AS (to_tsvector('english', title || body))
  created_at  TIMESTAMPTZ
  updated_at  TIMESTAMPTZ

comments
  id, post_id (FK → posts), author, body, created_at

audit_log
  id, action, target, actor, created_at
```

## Index types

```
  B-tree index (default)          GIN index
  ───────────────────────         ────────────────────────────
  Shape: balanced tree            Shape: inverted index
  Good for: =, <, >, BETWEEN,     Good for: full-text @@,
            ORDER BY, LIKE 'x%'             array @>, &&,
                                            JSONB @>
  Bad for: array/text contains    Bad for: range queries,
                                           ORDER BY

  idx_posts_created_at            idx_posts_search  (tsvector)
  B-tree on (created_at DESC)     GIN on search_vec

  idx_posts_published_at          idx_posts_tags
  PARTIAL B-tree (published=true) GIN on tags TEXT[]
```

## EXPLAIN ANALYZE — how to read it

```sql
EXPLAIN ANALYZE
SELECT title FROM posts WHERE search_vec @@ to_tsquery('english', 'postgres');

-- Output:
Bitmap Heap Scan on posts  (cost=8.00..12.01 rows=1 width=32) (actual time=0.05..0.06 rows=4 loops=1)
  Recheck Cond: (search_vec @@ to_tsquery('english'::regconfig, 'postgres'))
  ->  Bitmap Index Scan on idx_posts_search  (cost=0.00..8.00 rows=1 width=0)
            Index Cond: (search_vec @@ ...)
Planning Time: 0.3 ms
Execution Time: 0.1 ms
```

- **Index Scan** = good, used the GIN index
- **Seq Scan** = may be fine for tiny tables, bad for large ones — add an index
- `cost=X..Y` = estimated; `actual time=X..Y` = real; large gaps → stale stats → run `ANALYZE`
- `rows=N` estimated vs `rows=N` actual — large gaps → wrong statistics

## Setup

### Prerequisites

[Docker](https://docs.docker.com/get-docker/) with Compose v2

### Run

```bash
docker compose up --build
```

Postgres starts, runs `sql/01–03` automatically (schema → seed → indexes), then the API starts.

## Try It

```bash
# All published posts
curl http://localhost:3000/posts | jq .

# Full-text search (uses GIN index on search_vec)
curl "http://localhost:3000/posts?q=postgres" | jq .
curl "http://localhost:3000/posts?q=index+performance" | jq .

# Tag filter (uses GIN index on tags array)
curl "http://localhost:3000/posts?tag=docker" | jq .

# Post with comments
curl http://localhost:3000/posts/1 | jq .

# Top commenter per post (CTE query)
curl http://localhost:3000/stats | jq .

# Create a post
curl -X POST http://localhost:3000/posts \
  -H "Content-Type: application/json" \
  -d '{"title":"My post","body":"Postgres arrays are underrated.","author":"alice","tags":["postgres","tips"]}'
```

## Run SQL examples directly

```bash
# Connect to postgres
docker compose exec db psql -U postgres -d blog

# Run query examples (EXPLAIN ANALYZE, CTEs, window functions)
docker compose exec db psql -U postgres -d blog -f /docker-entrypoint-initdb.d/04_queries.sql

# Run transaction examples
docker compose exec db psql -U postgres -d blog -f /docker-entrypoint-initdb.d/05_transactions.sql

# Explore interactively
\dt              -- list tables
\di              -- list indexes
\d posts         -- describe posts table (shows generated column)
EXPLAIN ANALYZE SELECT ...
```

## What to explore next

- **JSONB** — store and query arbitrary JSON: `data->>'key'`, `data @> '{"role":"admin"}'`, GIN index
- **pg_trgm** — trigram similarity for fuzzy search: `SIMILARITY(title, 'postgress')` (typo-tolerant)
- **Partitioning** — split large tables by range (e.g. `created_at`) or list (e.g. `region`)
- **Logical replication** — stream changes to a replica or to Kafka via `pg_logical`
- **Connection pooling** — PgBouncer in front of Postgres; most apps need it at scale
- **`pgvector`** — store and query embeddings for AI/semantic search
