-- B-tree: fast ORDER BY and range queries on timestamps
CREATE INDEX idx_posts_created_at ON posts (created_at DESC);

-- GIN: fast full-text search using the generated search_vec column
-- Without this, @@ forces a sequential scan of every row
CREATE INDEX idx_posts_search ON posts USING GIN (search_vec);

-- GIN: fast array containment (@>) and overlap (&&) queries on tags
-- Without this, tags @> ARRAY['postgres'] scans all rows
CREATE INDEX idx_posts_tags ON posts USING GIN (tags);

-- Partial index: only indexes published posts
-- Smaller than a full index; queries with WHERE published=true use it
CREATE INDEX idx_posts_published_at ON posts (created_at DESC)
  WHERE published = true;

-- Covering index: includes title so the query never touches the table
CREATE INDEX idx_comments_post_id ON comments (post_id, created_at DESC);
