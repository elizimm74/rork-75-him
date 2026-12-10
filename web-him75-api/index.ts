import { DurableObject } from "cloudflare:workers";

const CORS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Methods": "GET, POST, DELETE, OPTIONS",
  "Access-Control-Allow-Headers": "Authorization, Content-Type",
};
const json = (b: unknown, s = 200) => Response.json(b, { status: s, headers: CORS });

interface Env { HUB: DurableObjectNamespace<Hub>; COMMUNITY: DurableObjectNamespace<Community> }

const ALPHABET = "ABCDEFGHJKMNPQRSTUVWXYZ23456789";
function makeCode(): string {
  const b = crypto.getRandomValues(new Uint8Array(6));
  return Array.from(b, (x) => ALPHABET[x % ALPHABET.length]).join("");
}

export class Hub extends DurableObject {
  private sql: SqlStorage;
  constructor(state: DurableObjectState, env: unknown) {
    super(state, env as never);
    this.sql = state.storage.sql;
    this.sql.exec(`CREATE TABLE IF NOT EXISTS users(id TEXT PRIMARY KEY, name TEXT, code TEXT UNIQUE, snap TEXT, updated INTEGER);
      CREATE TABLE IF NOT EXISTS links(a TEXT, b TEXT, PRIMARY KEY(a,b));`);
  }

  register(id: string, name: string) {
    const clean = name.trim().slice(0, 40) || "Friend";
    const row = this.sql.exec("SELECT code FROM users WHERE id=?", id).toArray()[0];
    if (row) {
      this.sql.exec("UPDATE users SET name=? WHERE id=?", clean, id);
      return { code: row.code as string };
    }
    let code = makeCode();
    while (this.sql.exec("SELECT 1 FROM users WHERE code=?", code).toArray().length) code = makeCode();
    this.sql.exec("INSERT INTO users(id,name,code,snap,updated) VALUES(?,?,?,?,?)", id, clean, code, "{}", Date.now());
    return { code };
  }

  snapshot(id: string, snap: unknown) {
    const s = JSON.stringify(snap ?? {}).slice(0, 4000);
    this.sql.exec("UPDATE users SET snap=?, updated=? WHERE id=?", s, Date.now(), id);
  }

  addFriend(id: string, code: string): { ok: boolean; error?: string } {
    const f = this.sql.exec("SELECT id FROM users WHERE code=?", code.trim().toUpperCase()).toArray()[0];
    if (!f) return { ok: false, error: "No one has that code." };
    const fid = f.id as string;
    if (fid === id) return { ok: false, error: "That's your own code." };
    this.sql.exec("INSERT OR IGNORE INTO links(a,b) VALUES(?,?)", id, fid);
    this.sql.exec("INSERT OR IGNORE INTO links(a,b) VALUES(?,?)", fid, id);
    return { ok: true };
  }

  friends(id: string) {
    return this.sql
      .exec(`SELECT u.id, u.name, u.snap, u.updated FROM links l JOIN users u ON u.id=l.b WHERE l.a=?`, id)
      .toArray()
      .map((r) => ({ id: r.id, name: r.name, updated: r.updated, snapshot: JSON.parse(r.snap as string) }));
  }

  remove(id: string) {
    this.sql.exec("DELETE FROM links WHERE a=? OR b=?", id, id);
    this.sql.exec("DELETE FROM users WHERE id=?", id);
  }
}


const CHANNELS = ["general", "gym", "food", "wins", "accountability"];
const KINDS = ["fire", "muscle", "heart", "clap"];
const ACTIVE_WINDOW = 5 * 60 * 1000;

export class Community extends DurableObject {
  private sql: SqlStorage;
  constructor(state: DurableObjectState, env: unknown) {
    super(state, env as never);
    this.sql = state.storage.sql;
    this.sql.exec(`CREATE TABLE IF NOT EXISTS messages(id INTEGER PRIMARY KEY AUTOINCREMENT, channel TEXT, user_id TEXT, name TEXT, text TEXT, image_id TEXT, reply_to INTEGER, created INTEGER, deleted INTEGER DEFAULT 0, hidden INTEGER DEFAULT 0);
      CREATE INDEX IF NOT EXISTS idx_messages_channel ON messages(channel, id);
      CREATE TABLE IF NOT EXISTS images(id TEXT PRIMARY KEY, user_id TEXT, mime TEXT, data BLOB, created INTEGER);
      CREATE TABLE IF NOT EXISTS reactions(message_id INTEGER, user_id TEXT, kind TEXT, PRIMARY KEY(message_id, user_id, kind));
      CREATE TABLE IF NOT EXISTS reports(message_id INTEGER, reporter TEXT, reason TEXT, created INTEGER, PRIMARY KEY(message_id, reporter));
      CREATE TABLE IF NOT EXISTS blocks(user_id TEXT, blocked TEXT, PRIMARY KEY(user_id, blocked));
      CREATE TABLE IF NOT EXISTS seen(user_id TEXT PRIMARY KEY, at INTEGER);
      CREATE TABLE IF NOT EXISTS rate(user_id TEXT PRIMARY KEY, at INTEGER);
      CREATE TABLE IF NOT EXISTS locks(user_id TEXT, date TEXT, name TEXT, day INTEGER, done INTEGER, total INTEGER, updated INTEGER, PRIMARY KEY(user_id, date));
      CREATE TABLE IF NOT EXISTS posts(id INTEGER PRIMARY KEY AUTOINCREMENT, channel TEXT, user_id TEXT, name TEXT, title TEXT, body TEXT, image_id TEXT, created INTEGER, deleted INTEGER DEFAULT 0, hidden INTEGER DEFAULT 0);
      CREATE TABLE IF NOT EXISTS comments(id INTEGER PRIMARY KEY AUTOINCREMENT, post_id INTEGER, user_id TEXT, name TEXT, text TEXT, parent_id INTEGER, created INTEGER, deleted INTEGER DEFAULT 0, hidden INTEGER DEFAULT 0);
      CREATE INDEX IF NOT EXISTS idx_comments_post ON comments(post_id, id);
      CREATE TABLE IF NOT EXISTS votes(kind TEXT, target_id INTEGER, user_id TEXT, PRIMARY KEY(kind, target_id, user_id));
      CREATE TABLE IF NOT EXISTS squads(code TEXT PRIMARY KEY, name TEXT, kind TEXT, owner TEXT, created INTEGER);
      CREATE TABLE IF NOT EXISTS squad_members(code TEXT, user_id TEXT, name TEXT, joined INTEGER, PRIMARY KEY(code, user_id));
      CREATE INDEX IF NOT EXISTS idx_squad_members_user ON squad_members(user_id);
      CREATE TABLE IF NOT EXISTS reports2(kind TEXT, target_id INTEGER, reporter TEXT, reason TEXT, created INTEGER, PRIMARY KEY(kind, target_id, reporter));`);
  }

  private rate(uid: string): string | null {
    const now = Date.now();
    const last = this.sql.exec("SELECT at FROM rate WHERE user_id=?", uid).toArray()[0];
    if (last && now - (last.at as number) < 1000) return "Slow down a little.";
    this.sql.exec("INSERT OR REPLACE INTO rate(user_id, at) VALUES(?,?)", uid, now);
    return null;
  }

  private postRow(uid: string, r: Record<string, SqlStorageValue>) {
    const id = r.id as number;
    const score = this.sql.exec("SELECT COUNT(*) c FROM votes WHERE kind='p' AND target_id=?", id).toArray()[0].c as number;
    const mine = this.sql.exec("SELECT 1 FROM votes WHERE kind='p' AND target_id=? AND user_id=?", id, uid).toArray().length > 0;
    const cc = this.sql.exec("SELECT COUNT(*) c FROM comments WHERE post_id=? AND deleted=0 AND hidden=0", id).toArray()[0].c as number;
    return {
      id, channel: r.channel, userId: r.user_id, name: r.name, title: r.title, body: r.body,
      imageId: r.image_id ?? null, created: r.created, score, myVote: mine, commentCount: cc,
    };
  }

  posts(uid: string, sort: string, channel: string, q: string, before: number) {
    this.sql.exec("INSERT OR REPLACE INTO seen(user_id, at) VALUES(?,?)", uid, Date.now());
    const like = "%" + q.trim().slice(0, 60).replace(/[%_]/g, "") + "%";
    const rows = this.sql.exec(
      `SELECT p.*, (SELECT COUNT(*) FROM votes v WHERE v.kind='p' AND v.target_id=p.id) AS sc FROM posts p
       WHERE p.deleted=0 AND p.hidden=0 AND (?='' OR p.channel=?)
         AND (?='%%' OR p.title LIKE ? OR p.body LIKE ?)
         AND p.user_id NOT IN (SELECT blocked FROM blocks WHERE user_id=?)
         AND (?=0 OR p.id<?)
       ORDER BY ${sort === "top" ? "sc DESC, p.id DESC" : "p.id DESC"} LIMIT 60`,
      channel, channel, like, like, like, uid, before, before,
    ).toArray();
    return { posts: rows.map((r) => this.postRow(uid, r)) };
  }

  createPost(uid: string, name: string, channel: string, title: string, body: string, imageId: string | null) {
    if (!CHANNELS.includes(channel)) return { error: "Unknown channel." };
    const t = title.trim().slice(0, 120);
    if (!t) return { error: "Add a title." };
    if (imageId && !this.sql.exec("SELECT 1 FROM images WHERE id=? AND user_id=?", imageId, uid).toArray().length) return { error: "Photo not found." };
    const e = this.rate(uid);
    if (e) return { error: e };
    const cur = this.sql.exec(
      "INSERT INTO posts(channel,user_id,name,title,body,image_id,created) VALUES(?,?,?,?,?,?,?) RETURNING id",
      channel, uid, name, t, body.trim().slice(0, 4000), imageId, Date.now(),
    ).toArray()[0];
    return { id: cur.id as number };
  }

  postDetail(uid: string, id: number) {
    const r = this.sql.exec("SELECT * FROM posts WHERE id=? AND deleted=0 AND hidden=0", id).toArray()[0];
    if (!r) return { error: "Post not found." };
    const rows = this.sql.exec(
      `SELECT * FROM comments WHERE post_id=? AND hidden=0
         AND user_id NOT IN (SELECT blocked FROM blocks WHERE user_id=?) ORDER BY id ASC LIMIT 300`, id, uid,
    ).toArray();
    const comments = rows.map((c) => {
      const cid = c.id as number;
      const score = this.sql.exec("SELECT COUNT(*) c FROM votes WHERE kind='c' AND target_id=?", cid).toArray()[0].c as number;
      const mine = this.sql.exec("SELECT 1 FROM votes WHERE kind='c' AND target_id=? AND user_id=?", cid, uid).toArray().length > 0;
      let replyName: string | null = null;
      if (c.parent_id) {
        const p = this.sql.exec("SELECT name FROM comments WHERE id=?", c.parent_id).toArray()[0];
        replyName = (p?.name as string) ?? null;
      }
      return {
        id: cid, postId: id, userId: c.user_id, name: c.name, text: c.deleted ? "" : c.text, deleted: !!c.deleted,
        parentId: c.parent_id ?? null, replyName, created: c.created, score, myVote: mine,
      };
    });
    return { post: this.postRow(uid, r), comments };
  }

  createComment(uid: string, name: string, postId: number, text: string, parentId: number | null) {
    const t = text.trim().slice(0, 1000);
    if (!t) return { error: "Write something first." };
    if (!this.sql.exec("SELECT 1 FROM posts WHERE id=? AND deleted=0", postId).toArray().length) return { error: "Post not found." };
    if (parentId && !this.sql.exec("SELECT 1 FROM comments WHERE id=? AND post_id=?", parentId, postId).toArray().length) parentId = null;
    const e = this.rate(uid);
    if (e) return { error: e };
    const cur = this.sql.exec(
      "INSERT INTO comments(post_id,user_id,name,text,parent_id,created) VALUES(?,?,?,?,?,?) RETURNING id",
      postId, uid, name, t, parentId, Date.now(),
    ).toArray()[0];
    return { id: cur.id as number };
  }

  vote(uid: string, kind: string, id: number) {
    if (kind !== "p" && kind !== "c") return { ok: false };
    const has = this.sql.exec("SELECT 1 FROM votes WHERE kind=? AND target_id=? AND user_id=?", kind, id, uid).toArray().length;
    if (has) this.sql.exec("DELETE FROM votes WHERE kind=? AND target_id=? AND user_id=?", kind, id, uid);
    else this.sql.exec("INSERT INTO votes(kind,target_id,user_id) VALUES(?,?,?)", kind, id, uid);
    return { ok: true };
  }

  removePost(uid: string, id: number) {
    const m = this.sql.exec("SELECT image_id FROM posts WHERE id=? AND user_id=?", id, uid).toArray()[0];
    if (!m) return { ok: false };
    this.sql.exec("UPDATE posts SET deleted=1, body='' WHERE id=?", id);
    if (m.image_id) this.sql.exec("DELETE FROM images WHERE id=?", m.image_id);
    return { ok: true };
  }

  removeComment(uid: string, id: number) {
    if (!this.sql.exec("SELECT 1 FROM comments WHERE id=? AND user_id=?", id, uid).toArray().length) return { ok: false };
    this.sql.exec("UPDATE comments SET deleted=1, text='' WHERE id=?", id);
    return { ok: true };
  }

  reportItem(uid: string, kind: string, id: number, reason: string) {
    const table = kind === "p" ? "posts" : kind === "c" ? "comments" : "";
    if (!table) return { ok: false };
    const m = this.sql.exec(`SELECT user_id FROM ${table} WHERE id=?`, id).toArray()[0];
    if (!m || m.user_id === uid) return { ok: false };
    this.sql.exec("INSERT OR IGNORE INTO reports2(kind,target_id,reporter,reason,created) VALUES(?,?,?,?,?)", kind, id, uid, reason.slice(0, 60), Date.now());
    const n = this.sql.exec("SELECT COUNT(*) c FROM reports2 WHERE kind=? AND target_id=?", kind, id).toArray()[0].c as number;
    if (n >= 3) this.sql.exec(`UPDATE ${table} SET hidden=1 WHERE id=?`, id);
    return { ok: true };
  }

  messages(uid: string, channel: string, before: number, limit: number, after = 0) {
    if (!CHANNELS.includes(channel)) return { error: "Unknown channel." };
    const now = Date.now();
    this.sql.exec("INSERT OR REPLACE INTO seen(user_id, at) VALUES(?,?)", uid, now);
    const lim = Math.min(Math.max(limit || 50, 1), 100);
    const rows = this.sql
      .exec(
        `SELECT id, channel, user_id, name, text, image_id, reply_to, created FROM messages
         WHERE channel=? AND deleted=0 AND hidden=0
           AND user_id NOT IN (SELECT blocked FROM blocks WHERE user_id=?)
           AND (?=0 OR id<?) AND id>?
         ORDER BY id DESC LIMIT ?`,
        channel, uid, before, before, after, lim,
      )
      .toArray()
      .reverse();
    const reactions = new Map<number, { counts: Record<string, number>; mine: string[] }>();
    if (rows.length) {
      const ids = rows.map((r) => r.id as number);
      const marks = ids.map(() => "?").join(",");
      for (const r of this.sql
        .exec(
          `SELECT message_id m, kind k, COUNT(*) c, SUM(user_id=?) mine FROM reactions WHERE message_id IN (${marks}) GROUP BY message_id, kind`,
          uid, ...ids,
        )
        .toArray()) {
        const e = reactions.get(r.m as number) ?? { counts: {}, mine: [] };
        e.counts[r.k as string] = r.c as number;
        if ((r.mine as number) > 0) e.mine.push(r.k as string);
        reactions.set(r.m as number, e);
      }
    }
    const messages = rows.map((r) => {
      let replyName: string | null = null;
      let replyText: string | null = null;
      if (r.reply_to) {
        const q = this.sql.exec("SELECT name, text, image_id, deleted FROM messages WHERE id=?", r.reply_to).toArray()[0];
        if (q && !q.deleted) {
          replyName = q.name as string;
          replyText = ((q.text as string) || (q.image_id ? "Photo" : "")).slice(0, 80);
        } else {
          replyName = "Message";
          replyText = "Deleted";
        }
      }
      const re = reactions.get(r.id as number);
      return {
        id: r.id, channel: r.channel, userId: r.user_id, name: r.name, text: r.text,
        imageId: r.image_id ?? null, replyTo: r.reply_to ?? null, replyName, replyText,
        created: r.created, reactions: re?.counts ?? {}, mine: re?.mine ?? [],
      };
    });
    const active = this.sql.exec("SELECT COUNT(*) c FROM seen WHERE at>?", now - ACTIVE_WINDOW).toArray()[0].c as number;
    return { messages, active, hasMore: rows.length === lim };
  }

  post(uid: string, name: string, channel: string, text: string, imageId: string | null, replyTo: number | null) {
    if (!CHANNELS.includes(channel)) return { error: "Unknown channel." };
    const clean = text.trim().slice(0, 1000);
    if (!clean && !imageId) return { error: "Write something first." };
    const now = Date.now();
    const last = this.sql.exec("SELECT at FROM rate WHERE user_id=?", uid).toArray()[0];
    if (last && now - (last.at as number) < 1000) return { error: "Slow down a little." };
    if (imageId) {
      const img = this.sql.exec("SELECT 1 FROM images WHERE id=? AND user_id=?", imageId, uid).toArray();
      if (!img.length) return { error: "Photo not found." };
    }
    if (replyTo) {
      const q = this.sql.exec("SELECT 1 FROM messages WHERE id=? AND channel=?", replyTo, channel).toArray();
      if (!q.length) replyTo = null;
    }
    this.sql.exec("INSERT OR REPLACE INTO rate(user_id, at) VALUES(?,?)", uid, now);
    const cur = this.sql.exec(
      "INSERT INTO messages(channel, user_id, name, text, image_id, reply_to, created) VALUES(?,?,?,?,?,?,?) RETURNING id",
      channel, uid, name, clean, imageId, replyTo, now,
    ).toArray()[0];
    return { id: cur.id as number };
  }

  lock(uid: string, name: string, date: string, day: number, done: number, total: number) {
    if (!/^\d{4}-\d{2}-\d{2}$/.test(date)) return { ok: false };
    const d = Math.min(Math.max(Math.floor(day) || 1, 1), 75);
    const t = Math.min(Math.max(Math.floor(total) || 0, 0), 20);
    const n = Math.min(Math.max(Math.floor(done) || 0, 0), t);
    this.sql.exec("DELETE FROM locks WHERE date < ?", new Date(Date.now() - 100 * 86400000).toISOString().slice(0, 10));
    this.sql.exec("INSERT OR REPLACE INTO locks(user_id,date,name,day,done,total,updated) VALUES(?,?,?,?,?,?,?)", uid, date, name, d, n, t, Date.now());
    this.sql.exec("UPDATE squad_members SET name=? WHERE user_id=?", name, uid);
    return { ok: true };
  }

  createSquad(uid: string, name: string, groupName: string, kind: string) {
    if (kind !== "squad" && kind !== "duo") return { error: "Unknown type." };
    const n = this.sql.exec("SELECT COUNT(*) c FROM squad_members WHERE user_id=?", uid).toArray()[0].c as number;
    if (n >= 6) return { error: "You're in the maximum number of groups. Leave one first." };
    const title = groupName.trim().slice(0, 30) || (kind === "duo" ? "Duo" : "My squad");
    let code = makeCode();
    while (this.sql.exec("SELECT 1 FROM squads WHERE code=?", code).toArray().length) code = makeCode();
    const now = Date.now();
    this.sql.exec("INSERT INTO squads(code,name,kind,owner,created) VALUES(?,?,?,?,?)", code, title, kind, uid, now);
    this.sql.exec("INSERT INTO squad_members(code,user_id,name,joined) VALUES(?,?,?,?)", code, uid, name, now);
    return { code };
  }

  joinSquad(uid: string, name: string, code: string) {
    const c = code.trim().toUpperCase();
    const sq = this.sql.exec("SELECT code, kind FROM squads WHERE code=?", c).toArray()[0];
    if (!sq) return { error: "No squad or duo has that code." };
    if (this.sql.exec("SELECT 1 FROM squad_members WHERE code=? AND user_id=?", c, uid).toArray().length) return { error: "You're already in this one." };
    const n = this.sql.exec("SELECT COUNT(*) c FROM squad_members WHERE code=?", c).toArray()[0].c as number;
    if (sq.kind === "duo" && n >= 2) return { error: "This duo is already full." };
    if (n >= 25) return { error: "This squad is full." };
    const mine = this.sql.exec("SELECT COUNT(*) c FROM squad_members WHERE user_id=?", uid).toArray()[0].c as number;
    if (mine >= 6) return { error: "You're in the maximum number of groups. Leave one first." };
    this.sql.exec("INSERT INTO squad_members(code,user_id,name,joined) VALUES(?,?,?,?)", c, uid, name, Date.now());
    return { code: c };
  }

  leaveSquad(uid: string, code: string) {
    const c = code.trim().toUpperCase();
    this.sql.exec("DELETE FROM squad_members WHERE code=? AND user_id=?", c, uid);
    this.sql.exec("DELETE FROM squads WHERE code=? AND NOT EXISTS (SELECT 1 FROM squad_members WHERE code=?)", c, c);
    return { ok: true };
  }

  mySquads(uid: string, date: string) {
    const groups = this.sql.exec(
      "SELECT s.code, s.name, s.kind, s.owner FROM squads s JOIN squad_members m ON m.code=s.code WHERE m.user_id=? ORDER BY m.joined", uid).toArray();
    return {
      groups: groups.map((g) => {
        const members = this.sql.exec("SELECT user_id, name FROM squad_members WHERE code=? ORDER BY joined", g.code).toArray().map((m) => {
          const today = this.sql.exec("SELECT day, done, total FROM locks WHERE user_id=? AND date=?", m.user_id, date).toArray()[0];
          const lockedDays = this.sql.exec("SELECT COUNT(*) c FROM locks WHERE user_id=? AND total>0 AND done>=total", m.user_id).toArray()[0].c as number;
          const latest = this.sql.exec("SELECT day FROM locks WHERE user_id=? ORDER BY date DESC LIMIT 1", m.user_id).toArray()[0];
          return {
            userId: m.user_id, name: m.name,
            day: (today?.day ?? latest?.day ?? 0) as number,
            done: (today?.done ?? 0) as number, total: (today?.total ?? 0) as number, lockedDays,
          };
        });
        return { code: g.code, name: g.name, kind: g.kind, owner: g.owner, members };
      }),
    };
  }

  locked(uid: string, date: string) {
    const rows = this.sql.exec(
      `SELECT user_id, name, day, done, total FROM locks WHERE date=? AND user_id NOT IN (SELECT blocked FROM blocks WHERE user_id=?)
       ORDER BY (total>0 AND done=total) DESC, done DESC, updated DESC LIMIT 60`, date, uid).toArray();
    return { members: rows.map((r) => ({ userId: r.user_id, name: r.name, day: r.day, done: r.done, total: r.total })) };
  }

  saveImage(uid: string, mime: string, data: ArrayBuffer) {
    const day = Date.now() - 86400000;
    const n = this.sql.exec("SELECT COUNT(*) c FROM images WHERE user_id=? AND created>?", uid, day).toArray()[0].c as number;
    if (n >= 30) return { error: "Daily photo limit reached." };
    const id = crypto.randomUUID().replaceAll("-", "");
    this.sql.exec("INSERT INTO images(id, user_id, mime, data, created) VALUES(?,?,?,?,?)", id, uid, mime, data, Date.now());
    return { id };
  }

  image(id: string) {
    const r = this.sql.exec("SELECT mime, data FROM images WHERE id=?", id).toArray()[0];
    if (!r) return null;
    return { mime: r.mime as string, data: r.data as ArrayBuffer };
  }

  react(uid: string, messageId: number, kind: string) {
    if (!KINDS.includes(kind)) return { ok: false };
    const has = this.sql.exec("SELECT 1 FROM reactions WHERE message_id=? AND user_id=? AND kind=?", messageId, uid, kind).toArray().length;
    if (has) this.sql.exec("DELETE FROM reactions WHERE message_id=? AND user_id=? AND kind=?", messageId, uid, kind);
    else this.sql.exec("INSERT INTO reactions(message_id, user_id, kind) VALUES(?,?,?)", messageId, uid, kind);
    return { ok: true };
  }

  remove(uid: string, id: number) {
    const m = this.sql.exec("SELECT image_id FROM messages WHERE id=? AND user_id=?", id, uid).toArray()[0];
    if (!m) return { ok: false };
    this.sql.exec("UPDATE messages SET deleted=1, text='' WHERE id=?", id);
    if (m.image_id) this.sql.exec("DELETE FROM images WHERE id=?", m.image_id);
    return { ok: true };
  }

  report(uid: string, id: number, reason: string) {
    const m = this.sql.exec("SELECT user_id FROM messages WHERE id=?", id).toArray()[0];
    if (!m || m.user_id === uid) return { ok: false };
    this.sql.exec("INSERT OR IGNORE INTO reports(message_id, reporter, reason, created) VALUES(?,?,?,?)", id, uid, reason.slice(0, 60), Date.now());
    const n = this.sql.exec("SELECT COUNT(*) c FROM reports WHERE message_id=?", id).toArray()[0].c as number;
    if (n >= 3) this.sql.exec("UPDATE messages SET hidden=1 WHERE id=?", id);
    return { ok: true };
  }

  block(uid: string, blocked: string) {
    if (blocked === uid) return { ok: false };
    this.sql.exec("INSERT OR IGNORE INTO blocks(user_id, blocked) VALUES(?,?)", uid, blocked);
    return { ok: true };
  }

  unblockAll(uid: string) {
    this.sql.exec("DELETE FROM blocks WHERE user_id=?", uid);
    return { ok: true };
  }

  deleteUser(uid: string) {
    this.sql.exec("DELETE FROM images WHERE user_id=?", uid);
    this.sql.exec("DELETE FROM reactions WHERE user_id=? OR message_id IN (SELECT id FROM messages WHERE user_id=?)", uid, uid);
    this.sql.exec("DELETE FROM messages WHERE user_id=?", uid);
    this.sql.exec("DELETE FROM votes WHERE user_id=? OR (kind='p' AND target_id IN (SELECT id FROM posts WHERE user_id=?)) OR (kind='c' AND target_id IN (SELECT id FROM comments WHERE user_id=?))", uid, uid, uid);
    this.sql.exec("DELETE FROM comments WHERE user_id=?", uid);
    this.sql.exec("DELETE FROM posts WHERE user_id=?", uid);
    this.sql.exec("DELETE FROM reports2 WHERE reporter=?", uid);
    this.sql.exec("DELETE FROM reports WHERE reporter=?", uid);
    this.sql.exec("DELETE FROM blocks WHERE user_id=? OR blocked=?", uid, uid);
    this.sql.exec("DELETE FROM seen WHERE user_id=?", uid);
    this.sql.exec("DELETE FROM rate WHERE user_id=?", uid);
    this.sql.exec("DELETE FROM locks WHERE user_id=?", uid);
    this.sql.exec("DELETE FROM squad_members WHERE user_id=?", uid);
    this.sql.exec("DELETE FROM squads WHERE NOT EXISTS (SELECT 1 FROM squad_members m WHERE m.code=squads.code)");
    return { ok: true };
  }
}

export default {
  async fetch(request: Request, env: Env): Promise<Response> {
    if (request.method === "OPTIONS") return new Response(null, { status: 204, headers: CORS });
    const url = new URL(request.url);
    if (url.pathname === "/ping") return json({ ok: true });
    const community = env.COMMUNITY.get(env.COMMUNITY.idFromName("main"));

    // Photos load from plain image URLs, so reading one needs no sign-in. Ids are random and unguessable.
    const imgMatch = url.pathname.match(/^\/c\/images\/([a-f0-9]{32})$/);
    if (imgMatch && request.method === "GET") {
      const img = await community.image(imgMatch[1]);
      if (!img) return json({ error: "not_found" }, 404);
      return new Response(img.data, {
        headers: { ...CORS, "Content-Type": img.mime, "Cache-Control": "public, max-age=31536000, immutable" },
      });
    }

    // No accounts: the app sends a random per-phone id (kept secret on the phone). Signed-in users still work.
    const device = request.headers.get("X-Device-Id") || "";
    const id = request.headers.get("X-Rork-User-Id") || (/^[a-f0-9]{64}$/.test(device) ? "d_" + device : null);
    if (!id) return json({ error: "unauthorized" }, 401);
    let deviceName = "";
    try { deviceName = decodeURIComponent(request.headers.get("X-Device-Name") || ""); } catch { /* ignore */ }
    const name = request.headers.get("X-Rork-User-Name") || deviceName || (request.headers.get("X-Rork-User-Email") || "").split("@")[0];
    const hub = env.HUB.get(env.HUB.idFromName("main"));
    const shortName = (name || "").trim().split(/\s+/)[0].slice(0, 24) || "Member";

    if (url.pathname === "/c/images" && request.method === "POST") {
      const mime = (request.headers.get("Content-Type") || "").split(";")[0];
      if (!["image/jpeg", "image/png", "image/webp"].includes(mime)) return json({ error: "Unsupported photo type." }, 415);
      const buf = await request.arrayBuffer();
      if (buf.byteLength === 0 || buf.byteLength > 1_500_000) return json({ error: "Photo is too large." }, 413);
      const r = await community.saveImage(id, mime, buf);
      return json(r, "error" in r ? 429 : 200);
    }

    const body = request.method === "POST" ? await request.json().catch(() => ({})) as Record<string, unknown> : {};

    if (url.pathname === "/me" && request.method === "POST") {
      return json(await hub.register(id, String(body.name ?? name)));
    }
    if (url.pathname === "/me" && request.method === "DELETE") {
      await hub.remove(id);
      return json({ ok: true });
    }
    if (url.pathname === "/snapshot" && request.method === "POST") {
      await hub.snapshot(id, body.snapshot);
      return json({ ok: true });
    }
    if (url.pathname === "/friends" && request.method === "POST") {
      const r = await hub.addFriend(id, String(body.code ?? ""));
      return json(r, r.ok ? 200 : 400);
    }
    if (url.pathname === "/friends" && request.method === "GET") {
      return json({ friends: await hub.friends(id) });
    }
    if (url.pathname === "/c/messages" && request.method === "GET") {
      const r = await community.messages(
        id, url.searchParams.get("channel") ?? "general",
        Number(url.searchParams.get("before") ?? 0) || 0, Number(url.searchParams.get("limit") ?? 50) || 50,
        Number(url.searchParams.get("after") ?? 0) || 0,
      );
      return json(r, "error" in r ? 400 : 200);
    }
    if (url.pathname === "/c/messages" && request.method === "POST") {
      const r = await community.post(
        id, shortName, String(body.channel ?? ""), String(body.text ?? ""),
        body.imageId ? String(body.imageId) : null, body.replyTo ? Number(body.replyTo) : null,
      );
      return json(r, "error" in r ? 400 : 200);
    }
    const del = url.pathname.match(/^\/c\/messages\/(\d+)$/);
    if (del && request.method === "DELETE") return json(await community.remove(id, Number(del[1])));
    if (url.pathname === "/c/posts" && request.method === "GET") {
      const s = url.searchParams;
      return json(await community.posts(id, s.get("sort") === "top" ? "top" : "new", s.get("channel") ?? "", s.get("q") ?? "", Number(s.get("before") ?? 0) || 0));
    }
    if (url.pathname === "/c/posts" && request.method === "POST") {
      const r = await community.createPost(id, shortName, String(body.channel ?? "general"), String(body.title ?? ""), String(body.body ?? ""), body.imageId ? String(body.imageId) : null);
      return json(r, "error" in r ? 400 : 200);
    }
    const pm = url.pathname.match(/^\/c\/posts\/(\d+)$/);
    if (pm && request.method === "GET") {
      const r = await community.postDetail(id, Number(pm[1]));
      return json(r, "error" in r ? 404 : 200);
    }
    if (pm && request.method === "DELETE") return json(await community.removePost(id, Number(pm[1])));
    if (url.pathname === "/c/comments" && request.method === "POST") {
      const r = await community.createComment(id, shortName, Number(body.postId), String(body.text ?? ""), body.parentId ? Number(body.parentId) : null);
      return json(r, "error" in r ? 400 : 200);
    }
    const cm = url.pathname.match(/^\/c\/comments\/(\d+)$/);
    if (cm && request.method === "DELETE") return json(await community.removeComment(id, Number(cm[1])));
    if (url.pathname === "/c/vote" && request.method === "POST") {
      return json(await community.vote(id, String(body.kind ?? ""), Number(body.id)));
    }
    if (url.pathname === "/c/report-item" && request.method === "POST") {
      return json(await community.reportItem(id, String(body.kind ?? ""), Number(body.id), String(body.reason ?? "")));
    }
    if (url.pathname === "/c/lock" && request.method === "POST") {
      return json(await community.lock(id, shortName, String(body.date ?? ""), Number(body.day), Number(body.done), Number(body.total)));
    }
    if (url.pathname === "/c/locked" && request.method === "GET") {
      return json(await community.locked(id, url.searchParams.get("date") ?? ""));
    }
    if (url.pathname === "/c/squads" && request.method === "GET") {
      return json(await community.mySquads(id, url.searchParams.get("date") ?? ""));
    }
    if (url.pathname === "/c/squads" && request.method === "POST") {
      const r = await community.createSquad(id, shortName, String(body.name ?? ""), String(body.kind ?? "squad"));
      return json(r, "error" in r ? 400 : 200);
    }
    if (url.pathname === "/c/squads/join" && request.method === "POST") {
      const r = await community.joinSquad(id, shortName, String(body.code ?? ""));
      return json(r, "error" in r ? 400 : 200);
    }
    if (url.pathname === "/c/squads/leave" && request.method === "POST") {
      return json(await community.leaveSquad(id, String(body.code ?? "")));
    }
    if (url.pathname === "/c/react" && request.method === "POST") {
      return json(await community.react(id, Number(body.messageId), String(body.kind ?? "")));
    }
    if (url.pathname === "/c/report" && request.method === "POST") {
      return json(await community.report(id, Number(body.messageId), String(body.reason ?? "")));
    }
    if (url.pathname === "/c/block" && request.method === "POST") {
      return json(await community.block(id, String(body.userId ?? "")));
    }
    if (url.pathname === "/c/blocks" && request.method === "DELETE") return json(await community.unblockAll(id));
    if (url.pathname === "/c/me" && request.method === "DELETE") return json(await community.deleteUser(id));
    return json({ error: "not_found" }, 404);
  },
} satisfies ExportedHandler<Env>;
