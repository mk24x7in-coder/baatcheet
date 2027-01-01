'use strict';

const crypto = require('node:crypto');
const express = require('express');
const { z } = require('zod');
const config = require('../config');
const { getDb } = require('../db');
const { requireAuth, optionalAuth } = require('../auth');
const roomManager = require('../roomManager');

const router = express.Router();

const createRoomSchema = z.object({
  title: z.string().trim().min(3).max(60),
  description: z.string().trim().max(200).default(''),
  topic: z.string().trim().min(1).max(30).default('Dosti'),
  language: z.string().trim().min(2).max(5).default('hi'),
  themeKey: z.string().trim().min(1).max(20).default('midnight'),
});

router.get('/', optionalAuth, (req, res) => {
  const db = getDb();
  const { language, topic, q } = req.query;

  const clauses = ['is_live = 1'];
  const params = [];
  if (language && language !== 'all') {
    clauses.push('language = ?');
    params.push(language);
  }
  if (topic && topic !== 'All') {
    clauses.push('LOWER(topic) = LOWER(?)');
    params.push(topic);
  }
  if (q && String(q).trim()) {
    clauses.push('(LOWER(title) LIKE ? OR LOWER(description) LIKE ?)');
    const like = `%${String(q).trim().toLowerCase()}%`;
    params.push(like, like);
  }

  const rows = db
    .prepare(`SELECT * FROM rooms WHERE ${clauses.join(' AND ')} ORDER BY created_at DESC LIMIT 40`)
    .all(...params);

  const rooms = rows
    .map((r) => roomManager.buildRoomSummary(r, req.userId || null))
    .sort((a, b) => b.participantCount - a.participantCount);

  return res.json({ rooms });
});

router.get('/:id', optionalAuth, (req, res) => {
  const snapshot = roomManager.buildRoomSnapshot(req.params.id);
  if (!snapshot) {
    return res.status(404).json({ error: 'Voice room nahi mila' });
  }
  return res.json({ room: snapshot, iceServers: config.iceServers });
});

router.post('/', requireAuth, (req, res) => {
  const parsed = createRoomSchema.safeParse(req.body);
  if (!parsed.success) {
    return res.status(400).json({ error: parsed.error.issues[0].message });
  }
  const { title, description, topic, language, themeKey } = parsed.data;
  const db = getDb();
  const id = `r_${crypto.randomUUID()}`;
  const createdAt = new Date().toISOString();

  db.prepare(`
    INSERT INTO rooms (id, title, description, topic, language, theme_key, host_id, max_seats, is_live, created_at)
    VALUES (?, ?, ?, ?, ?, ?, ?, ?, 1, ?)
  `).run(id, title, description, topic, language, themeKey, req.userId, config.maxRoomSeats, createdAt);

  roomManager.ensureRoom(id);
  const snapshot = roomManager.buildRoomSnapshot(id);

  const io = req.app.get('io');
  if (io) {
    io.emit('rooms:created', snapshot);
  }

  return res.status(201).json({ room: snapshot, iceServers: config.iceServers });
});

router.post('/:id/close', requireAuth, (req, res) => {
  const db = getDb();
  const room = db.prepare('SELECT * FROM rooms WHERE id = ?').get(req.params.id);
  if (!room) return res.status(404).json({ error: 'Room nahi mila' });
  if (room.host_id !== req.userId) {
    return res.status(403).json({ error: 'Sirf host hi room band kar sakta hai' });
  }

  db.prepare('UPDATE rooms SET is_live = 0 WHERE id = ?').run(room.id);
  const io = req.app.get('io');
  if (io) {
    io.to(room.id).emit('room:closed', { roomId: room.id });
  }
  return res.json({ ok: true });
});

module.exports = router;
