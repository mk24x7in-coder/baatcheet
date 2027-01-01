'use strict';

const crypto = require('node:crypto');
const express = require('express');
const { z } = require('zod');
const { getDb, formatUserPublic } = require('../db');
const { requireAuth, optionalAuth } = require('../auth');

const router = express.Router();

const createPostSchema = z.object({
  content: z.string().trim().min(2).max(1000),
  topic: z.string().trim().min(1).max(30).default('Shayari'),
  language: z.string().trim().min(2).max(5).default('hi'),
  themeKey: z.string().trim().min(1).max(20).default('saffron'),
  imageUrl: z.string().url().optional().or(z.literal('')),
});

const commentSchema = z.object({
  body: z.string().trim().min(1).max(400),
});

function formatPost(row, viewerId, db) {
  const authorRow = db.prepare('SELECT * FROM users WHERE id = ?').get(row.author_id);
  const likesCount = db.prepare('SELECT COUNT(*) AS c FROM post_likes WHERE post_id = ?').get(row.id).c;
  const commentsCount = db.prepare('SELECT COUNT(*) AS c FROM post_comments WHERE post_id = ?').get(row.id).c;
  const isLiked = viewerId
    ? Boolean(db.prepare('SELECT 1 FROM post_likes WHERE post_id = ? AND user_id = ?').get(row.id, viewerId))
    : false;

  return {
    id: row.id,
    content: row.content,
    topic: row.topic,
    language: row.language,
    themeKey: row.theme_key,
    imageUrl: row.image_url || null,
    likesCount,
    commentsCount,
    sharesCount: row.shares_count,
    isLiked,
    createdAt: row.created_at,
    author: formatUserPublic(authorRow, viewerId, db),
  };
}

router.get('/', optionalAuth, (req, res) => {
  const db = getDb();
  const { language, topic, authorId, mode = 'trending', q } = req.query;

  const clauses = [];
  const params = [];

  if (language && language !== 'all') {
    clauses.push('p.language = ?');
    params.push(language);
  }
  if (topic && topic !== 'All') {
    clauses.push('LOWER(p.topic) = LOWER(?)');
    params.push(topic);
  }
  if (authorId) {
    clauses.push('p.author_id = ?');
    params.push(authorId);
  }
  if (q && String(q).trim()) {
    clauses.push('LOWER(p.content) LIKE ?');
    params.push(`%${String(q).trim().toLowerCase()}%`);
  }
  if (mode === 'following' && req.userId) {
    clauses.push('p.author_id IN (SELECT following_id FROM follows WHERE follower_id = ?)');
    params.push(req.userId);
  }

  const where = clauses.length > 0 ? `WHERE ${clauses.join(' AND ')}` : '';
  const rows = db
    .prepare(`SELECT p.* FROM posts p ${where} ORDER BY p.created_at DESC LIMIT 60`)
    .all(...params);

  const posts = rows.map((r) => formatPost(r, req.userId || null, db));
  return res.json({ posts });
});

router.post('/', requireAuth, (req, res) => {
  const parsed = createPostSchema.safeParse(req.body);
  if (!parsed.success) {
    return res.status(400).json({ error: parsed.error.issues[0].message });
  }
  const { content, topic, language, themeKey, imageUrl } = parsed.data;
  const db = getDb();
  const id = `p_${crypto.randomUUID()}`;
  const createdAt = new Date().toISOString();

  db.prepare(`
    INSERT INTO posts (id, author_id, content, topic, language, theme_key, image_url, shares_count, created_at)
    VALUES (?, ?, ?, ?, ?, ?, ?, 0, ?)
  `).run(id, req.userId, content, topic, language, themeKey, imageUrl || null, createdAt);

  const row = db.prepare('SELECT * FROM posts WHERE id = ?').get(id);
  return res.status(201).json({ post: formatPost(row, req.userId, db) });
});

router.delete('/:id', requireAuth, (req, res) => {
  const db = getDb();
  const post = db.prepare('SELECT * FROM posts WHERE id = ?').get(req.params.id);
  if (!post) return res.status(404).json({ error: 'Post nahi mili' });
  if (post.author_id !== req.userId) {
    return res.status(403).json({ error: 'Sirf apni post delete kar sakte hain' });
  }
  db.prepare('DELETE FROM posts WHERE id = ?').run(post.id);
  return res.json({ ok: true });
});

router.post('/:id/like', requireAuth, (req, res) => {
  const db = getDb();
  const post = db.prepare('SELECT id FROM posts WHERE id = ?').get(req.params.id);
  if (!post) return res.status(404).json({ error: 'Post nahi mili' });

  const existing = db
    .prepare('SELECT 1 FROM post_likes WHERE post_id = ? AND user_id = ?')
    .get(post.id, req.userId);

  let isLiked;
  if (existing) {
    db.prepare('DELETE FROM post_likes WHERE post_id = ? AND user_id = ?').run(post.id, req.userId);
    isLiked = false;
  } else {
    db.prepare('INSERT INTO post_likes (post_id, user_id, created_at) VALUES (?, ?, ?)').run(
      post.id,
      req.userId,
      new Date().toISOString()
    );
    isLiked = true;
  }

  const likesCount = db.prepare('SELECT COUNT(*) AS c FROM post_likes WHERE post_id = ?').get(post.id).c;
  return res.json({ isLiked, likesCount });
});

router.post('/:id/share', optionalAuth, (req, res) => {
  const db = getDb();
  const post = db.prepare('SELECT id FROM posts WHERE id = ?').get(req.params.id);
  if (!post) return res.status(404).json({ error: 'Post nahi mili' });

  db.prepare('UPDATE posts SET shares_count = shares_count + 1 WHERE id = ?').run(post.id);
  const updated = db.prepare('SELECT shares_count FROM posts WHERE id = ?').get(post.id);
  return res.json({ sharesCount: updated.shares_count });
});

router.get('/:id/comments', optionalAuth, (req, res) => {
  const db = getDb();
  const rows = db
    .prepare(`
      SELECT c.*, u.username, u.display_name, u.avatar_color, u.is_verified
      FROM post_comments c
      JOIN users u ON u.id = c.author_id
      WHERE c.post_id = ?
      ORDER BY c.created_at ASC
    `)
    .all(req.params.id);

  return res.json({
    comments: rows.map((r) => ({
      id: r.id,
      postId: r.post_id,
      body: r.body,
      createdAt: r.created_at,
      author: {
        id: r.author_id,
        username: r.username,
        displayName: r.display_name,
        avatarColor: r.avatar_color,
        isVerified: Boolean(r.is_verified),
      },
    })),
  });
});

router.post('/:id/comments', requireAuth, (req, res) => {
  const parsed = commentSchema.safeParse(req.body);
  if (!parsed.success) {
    return res.status(400).json({ error: parsed.error.issues[0].message });
  }
  const db = getDb();
  const post = db.prepare('SELECT id FROM posts WHERE id = ?').get(req.params.id);
  if (!post) return res.status(404).json({ error: 'Post nahi mili' });

  const id = `c_${crypto.randomUUID()}`;
  const createdAt = new Date().toISOString();
  db.prepare('INSERT INTO post_comments (id, post_id, author_id, body, created_at) VALUES (?, ?, ?, ?, ?)').run(
    id,
    post.id,
    req.userId,
    parsed.data.body,
    createdAt
  );

  const commentsCount = db
    .prepare('SELECT COUNT(*) AS c FROM post_comments WHERE post_id = ?')
    .get(post.id).c;

  return res.status(201).json({
    comment: {
      id,
      postId: post.id,
      body: parsed.data.body,
      createdAt,
      author: {
        id: req.user.id,
        username: req.user.username,
        displayName: req.user.display_name,
        avatarColor: req.user.avatar_color,
        isVerified: Boolean(req.user.is_verified),
      },
    },
    commentsCount,
  });
});

module.exports = router;
