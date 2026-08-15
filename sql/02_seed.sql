INSERT INTO posts (title, body, author, tags, published) VALUES
  ('Getting started with PostgreSQL',
   'PostgreSQL is a powerful open-source relational database. It supports ACID transactions, full-text search, JSON, and arrays natively. Unlike MySQL, Postgres treats NULL correctly and has a rich type system.',
   'alice', ARRAY['postgres', 'database', 'beginner'], true),

  ('Understanding indexes in Postgres',
   'An index is a data structure that speeds up lookups at the cost of write overhead and storage. B-tree indexes work for equality and range queries. GIN indexes work for full-text search and array containment. EXPLAIN ANALYZE shows whether your query uses an index.',
   'bob', ARRAY['postgres', 'performance', 'indexes'], true),

  ('Docker and Postgres in development',
   'Running Postgres in Docker is the fastest way to get a local database. Use named volumes so data persists across container restarts. The healthcheck ensures your app waits for Postgres to be ready.',
   'alice', ARRAY['postgres', 'docker', 'devops'], true),

  ('MVCC: how Postgres handles concurrency',
   'Multi-Version Concurrency Control means readers never block writers and writers never block readers. Each transaction sees a consistent snapshot. Vacuum reclaims dead row versions.',
   'carol', ARRAY['postgres', 'internals', 'concurrency'], true),

  ('Draft post: query optimisation tips',
   'Work in progress. Will cover EXPLAIN ANALYZE output, seq scan vs index scan, statistics, and vacuum.',
   'bob', ARRAY['postgres', 'performance'], false);

INSERT INTO comments (post_id, author, body) VALUES
  (1, 'dave',  'Great intro! One thing to add: pg_dump for backups.'),
  (1, 'eve',   'Does this work on Windows?'),
  (1, 'alice', 'Yes, use WSL2 or Docker.'),
  (2, 'dave',  'BRIN indexes are also useful for time-series data.'),
  (2, 'carol', 'What about partial indexes?'),
  (3, 'frank', 'Named volumes are key — burned myself losing data with anonymous volumes.'),
  (3, 'eve',   'Great tip on healthchecks. depends_on condition: service_healthy is the right way.'),
  (4, 'alice', 'This is why I love Postgres — no lock contention on reads.'),
  (4, 'dave',  'Autovacuum timing is tricky in high-write workloads.');
