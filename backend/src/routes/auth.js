'use strict';

const crypto = require('node:crypto');
const express = require('express');
const { z } = require('zod');
const config = require('../config');
const { getDb, formatUserPrivate } = require('../db');
const { hashPassword, verifyPassword, signToken, requireAuth } = require('../auth');

const router = express.Router();

const AVATAR_COLORS = ['#FF5722', '#E91E63', '#7C3AED', '#0D9488', '#2563EB', '#D97706', '#059669'];

const registerSchema = z.object({
  username: z.string().trim().min(3).max(24).regex(/^[a-zA-Z0-9_]+$/),
  displayName: z.string().trim().min(2).max(40),
  password: z.string().min(6).max(64),
  phone: z.string().trim().min(8).max(15).optional(),
  language: z.string().trim().min(2).max(5).default('hi'),
  bio: z.string().trim().max(160).default(''),
});

const loginSchema = z.object({
  username: z.string().trim().min(1),
  password: z.string().min(1),
});

router.post('/register', (req, res) => {
  const parsed = registerSchema.safeParse(req.body);
  if (!parsed.success) {
    return res.status(400).json({ error: parsed.error.issues[0].message });
  }
  const { username, displayName, password, phone, language, bio } = parsed.data;
  const db = getDb();
  const normalizedUsername = username.toLowerCase();

  const existing = db.prepare('SELECT id FROM users WHERE username = ?').get(normalizedUsername);
  if (existing) {
    return res.status(409).json({ error: 'Username pehle se liya ja chuka hai' });
  }
  if (phone) {
    const existingPhone = db.prepare('SELECT id FROM users WHERE phone = ?').get(phone);
    if (existingPhone) {
      return res.status(409).json({ error: 'Yeh phone number pehle se registered hai' });
    }
  }

  const id = `u_${crypto.randomUUID()}`;
  const createdAt = new Date().toISOString();
  const color = AVATAR_COLORS[Math.floor(Math.random() * AVATAR_COLORS.length)];
  const passwordHash = hashPassword(password);

  db.prepare(`
    INSERT INTO users (id, username, display_name, phone, password_hash, bio, language, avatar_color, coins, created_at)
    VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
  `).run(id, normalizedUsername, displayName, phone || null, passwordHash, bio, language, color, config.defaultSignupCoins, createdAt);

  db.prepare(`
    INSERT INTO wallet_transactions (id, user_id, type, amount, description, created_at)
    VALUES (?, ?, 'bonus', ?, 'Welcome bonus coins 🎉', ?)
  `).run(`wt_${crypto.randomUUID()}`, id, config.defaultSignupCoins, createdAt);

  const user = db.prepare('SELECT * FROM users WHERE id = ?').get(id);
  const token = signToken(id);
  return res.status(201).json({ token, user: formatUserPrivate(user, db) });
});

router.post('/login', (req, res) => {
  const parsed = loginSchema.safeParse(req.body);
  if (!parsed.success) {
    return res.status(400).json({ error: 'Username aur password dono zaroori hain' });
  }
  const { username, password } = parsed.data;
  const db = getDb();
  const lookup = username.toLowerCase();
  const user = db
    .prepare('SELECT * FROM users WHERE username = ? OR phone = ?')
    .get(lookup, username);

  if (!user || !verifyPassword(password, user.password_hash)) {
    return res.status(401).json({ error: 'Galat username ya password' });
  }
  const token = signToken(user.id);
  return res.json({ token, user: formatUserPrivate(user, db) });
});

// Quick demo login so testers can immediately explore rooms & feed
router.post('/demo', (req, res) => {
  const db = getDb();
  const preferred = String(req.body?.username || 'aarav_shayari').toLowerCase();
  const user =
    db.prepare('SELECT * FROM users WHERE username = ?').get(preferred) ||
    db.prepare('SELECT * FROM users ORDER BY created_at ASC LIMIT 1').get();
  if (!user) {
    return res.status(404).json({ error: 'Demo accounts not seeded yet' });
  }
  const token = signToken(user.id);
  return res.json({ token, user: formatUserPrivate(user, db) });
});

router.get('/me', requireAuth, (req, res) => {
  return res.json({ user: formatUserPrivate(req.user) });
});

module.exports = router;
