import postgres from "postgres"

const PORT = parseInt(process.env.PORT ?? "3000")
const sql = postgres(process.env.DATABASE_URL ?? "postgres://postgres:postgres@localhost:5432/blog")

function json(data: unknown, status = 200): Response {
  return new Response(JSON.stringify(data, null, 2), {
    status,
    headers: { "Content-Type": "application/json" },
  })
}

const server = Bun.serve({
  port: PORT,
  async fetch(req) {
    const url = new URL(req.url)
    const { pathname } = url
    const method = req.method

    if (method === "GET" && pathname === "/health") {
      await sql`SELECT 1`
      return json({ status: "ok" })
    }

    // GET /posts?q=search+term&tag=postgres
    if (method === "GET" && pathname === "/posts") {
      const q = url.searchParams.get("q")
      const tag = url.searchParams.get("tag")

      const posts = q
        ? await sql`
            SELECT id, title, author, tags, published, created_at,
                   ts_rank(search_vec, to_tsquery('english', ${q})) AS rank
            FROM posts
            WHERE published = true
              AND search_vec @@ to_tsquery('english', ${q})
            ORDER BY rank DESC`
        : tag
        ? await sql`
            SELECT id, title, author, tags, created_at
            FROM posts
            WHERE published = true AND tags @> ARRAY[${tag}]::TEXT[]
            ORDER BY created_at DESC`
        : await sql`
            SELECT id, title, author, tags, created_at
            FROM posts
            WHERE published = true
            ORDER BY created_at DESC`

      return json(posts)
    }

    // GET /posts/:id — post + comments
    const matchPost = pathname.match(/^\/posts\/(\d+)$/)
    if (method === "GET" && matchPost) {
      const id = parseInt(matchPost[1])
      const [post] = await sql`SELECT * FROM posts WHERE id = ${id}`
      if (!post) return json({ error: "not found" }, 404)
      const comments = await sql`
        SELECT * FROM comments WHERE post_id = ${id} ORDER BY created_at`
      return json({ ...post, comments })
    }

    // POST /posts
    if (method === "POST" && pathname === "/posts") {
      const body = await req.json() as { title: string; body?: string; author: string; tags?: string[] }
      const [post] = await sql`
        INSERT INTO posts (title, body, author, tags)
        VALUES (${body.title}, ${body.body ?? ""}, ${body.author}, ${body.tags ?? []})
        RETURNING *`
      return json(post, 201)
    }

    // GET /stats — top commenter per post (CTE demo)
    if (method === "GET" && pathname === "/stats") {
      const stats = await sql`
        WITH comment_counts AS (
          SELECT post_id, author, COUNT(*) AS cnt
          FROM comments GROUP BY post_id, author
        ),
        ranked AS (
          SELECT *, ROW_NUMBER() OVER (PARTITION BY post_id ORDER BY cnt DESC) AS rn
          FROM comment_counts
        )
        SELECT p.title, r.author AS top_commenter, r.cnt::int AS comment_count
        FROM ranked r JOIN posts p ON p.id = r.post_id
        WHERE r.rn = 1 ORDER BY r.cnt DESC`
      return json(stats)
    }

    return json({ error: "not found" }, 404)
  },
})

console.log(`Blog API running on http://localhost:${PORT}`)
console.log(`  GET /posts              — all published posts`)
console.log(`  GET /posts?q=postgres   — full-text search (GIN index)`)
console.log(`  GET /posts?tag=docker   — tag filter (GIN array index)`)
console.log(`  GET /posts/:id          — post with comments`)
console.log(`  POST /posts             — create post`)
console.log(`  GET /stats              — top commenter per post (CTE)`)
