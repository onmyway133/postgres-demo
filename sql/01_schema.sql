-- Blog schema: posts with full-text search vector, comments, array tags

CREATE TABLE posts (
  id         SERIAL PRIMARY KEY,
  title      TEXT        NOT NULL,
  body       TEXT        NOT NULL DEFAULT '',
  author     TEXT        NOT NULL,
  tags       TEXT[]      NOT NULL DEFAULT '{}',
  published  BOOLEAN     NOT NULL DEFAULT false,
  -- Generated column: maintained automatically by Postgres, searchable with @@
  search_vec TSVECTOR    GENERATED ALWAYS AS (
               to_tsvector('english', title || ' ' || coalesce(body, ''))
             ) STORED,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE comments (
  id         SERIAL PRIMARY KEY,
  post_id    INTEGER     NOT NULL REFERENCES posts(id) ON DELETE CASCADE,
  author     TEXT        NOT NULL,
  body       TEXT        NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Audit log for transaction demo
CREATE TABLE audit_log (
  id         SERIAL PRIMARY KEY,
  action     TEXT        NOT NULL,
  target     TEXT        NOT NULL,
  actor      TEXT        NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
