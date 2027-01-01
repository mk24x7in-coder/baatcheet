'use strict';

const express = require('express');
const { z } = require('zod');
const { getDb, formatUserPublic, formatUserPrivate } = require('../db');
const { requireAuth, optionalAuth } = require('../auth');

const router = express.Router();

const updateProfileSchema = z.object({
  displayName: z.string().trim().min(2).max(40).optional(),
  bio: z.string().trim().max(160).optional(),
  language: z.string().trim().min(2).max(5).optional(),
  avatarColor: z.string().regex(/^#[0-9A-Fa-f]{6}$/).optional(),
});

router.get('/', optionalAuth, (req, res) => {
  const db = getDb();
  const q = String(req.query.q || '').trim().toLowerCase();
  const rows = q
    ? db
        .prepare(
          'SELECT * FROM users WHERE LOWER(username) LIKE ? OR LOWER(display_name) LIKE ? ORDER BY created_at DESC LIMIT 30'
        )
        .all(`%${q}%`, `%${q}%`)
    : db.prepare('SELECT * FROM users ORDER BY created_at DESC LIMIT 30').all();

  return res.json({
    users: rows.map((u) => formatUserPublic(u, req.userId || null, db)),
  });
});

router.get('/:id', optionalAuth, (req, res) => {
  const db = getDb();
  const row = db
    .prepare('SELECT * FROM users WHERE id = ? OR username = ?')
    .get(req.params.id, req.params.id.toLowerCase());
  if (!row) {
    return res.status(404).json({ error: 'User nahi mila' });
  }
  const user =
    req.userId && req.userId === row.id
      ? formatUserPrivate(row, db)
      : formatUserPublic(row, req.userId || null, db);

  const giftRows = db
    .prepare(`
      SELECT g.id, g.name, g.hindi_name, g.emoji, SUM(gt.quantity) AS count
      FROM gift_transactions gt
      JOIN gifts g ON g.id = gt.gift_id
      WHERE gt.receiver_id = ?
      GROUP BY g.id
      ORDER BY count DESC
    `)
    .all(row.id);

  return res.json({ user, receivedGifts: giftRows });
});

router.patch('/me', requireAuth, (req, res) => {
  const parsed = updateProfileSchema.safeParse(req.body);
  if (!parsed.success) {
    return res.status(400).json({ error: parsed.error.issues[0].message });
  }
  const { displayName, bio, language, avatarColor } = parsed.data;
  const db = getDb();

  db.prepare(`
    UPDATE users
    SET display_name = COALESCE(?, display_name),
        bio = COALESCE(?, bio),
        language = COALESCE(?, language),
        avatar_color = COALESCE(?, avatar_color)
    WHERE id = ?
  `).run(displayName ?? null, bio ?? null, language ?? null, avatarColor ?? null, req.userId);

  const updated = db.prepare('SELECT * FROM users WHERE id = ?').get(req.userId);
  return res.json({ user: formatUserPrivate(updated, db) });
});

router.post('/:id/follow', requireAuth, (req, res) => {
  const db = getDb();
  const target = db.prepare('SELECT * FROM users WHERE id = ?').get(req.params.id);
  if (!target) {
    return res.status(404).json({ error: 'User nahi mila' });
  }
  if (target.id === req.userId) {
    return res.status(400).json({ error: 'Khud ko follow nahi kar sakte' });
  }

  const existing = db
    .prepare('SELECT 1 FROM follows WHERE follower_id = ? AND following_id = ?')
    .get(req.userId, target.id);

  let isFollowing;
  if (existing) {
    db.prepare('DELETE FROM follows WHERE follower_id = ? AND following_id = ?').run(req.userId, target.id);
    isFollowing = false;
  } else {
    db.prepare('INSERT INTO follows (follower_id, following_id, created_at) VALUES (?, ?, ?)').run(
      req.userId,
      target.id,
      new Date().toISOString()
    );
    isFollowing = true;
  }

  const followersCount = db
    .prepare('SELECT COUNT(*) AS c FROM follows WHERE following_id = ?')
    .get(target.id).c;

  return res.json({ isFollowing, followersCount });
});

router.get('/:id/followers', optionalAuth, (req, res) => {
  const db = getDb();
  const rows = db
    .prepare(`
      SELECT u.* FROM follows f
      JOIN users u ON u.id = f.follower_id
      WHERE f.following_id = ?
      ORDER BY f.created_at DESC
    `)
    .all(req.params.id);
  return res.json({ users: rows.map((u) => formatUserPublic(u, req.userId || null, db)) });
});

router.get('/:id/following', optionalAuth, (req, res) => {
  const db = getDb();
  const rows = db
    .prepare(`
      SELECT u.* FROM follows f
      JOIN users u ON u.id = f.following_id
      WHERE f.follower_id = ?
      ORDER BY f.created_at DESC
    `)
    .all(req.params.id);
  return res.json({ users: rows.map((u) => formatUserPublic(u, req.userId || null, db)) });
});

module.exports = router;
