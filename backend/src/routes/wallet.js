'use strict';

const crypto = require('node:crypto');
const express = require('express');
const { z } = require('zod');
const config = require('../config');
const { getDb } = require('../db');
const { requireAuth } = require('../auth');

const router = express.Router();

const sendGiftSchema = z.object({
  giftId: z.string().min(1),
  receiverId: z.string().min(1),
  roomId: z.string().optional(),
  quantity: z.number().int().min(1).max(20).default(1),
});

router.get('/gifts', (_req, res) => {
  const db = getDb();
  const rows = db.prepare('SELECT * FROM gifts ORDER BY sort_order ASC').all();
  return res.json({
    gifts: rows.map((g) => ({
      id: g.id,
      name: g.name,
      hindiName: g.hindi_name,
      emoji: g.emoji,
      coinCost: g.coin_cost,
    })),
  });
});

router.get('/', requireAuth, (req, res) => {
  const db = getDb();
  const user = db.prepare('SELECT coins, last_daily_claim FROM users WHERE id = ?').get(req.userId);
  const transactions = db
    .prepare('SELECT * FROM wallet_transactions WHERE user_id = ? ORDER BY created_at DESC LIMIT 40')
    .all(req.userId)
    .map((t) => ({
      id: t.id,
      type: t.type,
      amount: t.amount,
      description: t.description,
      createdAt: t.created_at,
    }));

  const today = new Date().toISOString().slice(0, 10);
  const canClaimDaily = !user.last_daily_claim || !user.last_daily_claim.startsWith(today);

  return res.json({
    coins: user.coins,
    canClaimDaily,
    dailyBonusAmount: config.dailyBonusCoins,
    transactions,
  });
});

router.post('/claim-daily', requireAuth, (req, res) => {
  const db = getDb();
  const today = new Date().toISOString().slice(0, 10);
  const user = db.prepare('SELECT coins, last_daily_claim FROM users WHERE id = ?').get(req.userId);

  if (user.last_daily_claim && user.last_daily_claim.startsWith(today)) {
    return res.status(409).json({ error: 'Aaj ka daily bonus pehle hi mil chuka hai! Kal phir aana 😊' });
  }

  const now = new Date().toISOString();
  db.exec('BEGIN IMMEDIATE');
  try {
    db.prepare('UPDATE users SET coins = coins + ?, last_daily_claim = ? WHERE id = ?').run(
      config.dailyBonusCoins,
      now,
      req.userId
    );
    db.prepare(`
      INSERT INTO wallet_transactions (id, user_id, type, amount, description, created_at)
      VALUES (?, ?, 'daily_bonus', ?, 'Daily check-in bonus ✨', ?)
    `).run(`wt_${crypto.randomUUID()}`, req.userId, config.dailyBonusCoins, now);
    db.exec('COMMIT');
  } catch (err) {
    db.exec('ROLLBACK');
    throw err;
  }

  const updated = db.prepare('SELECT coins FROM users WHERE id = ?').get(req.userId);
  return res.json({ coins: updated.coins, claimed: config.dailyBonusCoins });
});

router.post('/gifts/send', requireAuth, (req, res) => {
  const parsed = sendGiftSchema.safeParse(req.body);
  if (!parsed.success) {
    return res.status(400).json({ error: parsed.error.issues[0].message });
  }
  const { giftId, receiverId, roomId, quantity } = parsed.data;
  if (receiverId === req.userId) {
    return res.status(400).json({ error: 'Khud ko gift nahi bhej sakte 😄' });
  }

  const db = getDb();
  const gift = db.prepare('SELECT * FROM gifts WHERE id = ?').get(giftId);
  if (!gift) return res.status(404).json({ error: 'Gift nahi mila' });

  const receiver = db.prepare('SELECT * FROM users WHERE id = ?').get(receiverId);
  if (!receiver) return res.status(404).json({ error: 'User nahi mila' });

  const totalCoins = gift.coin_cost * quantity;
  const now = new Date().toISOString();
  const txId = `gt_${crypto.randomUUID()}`;

  db.exec('BEGIN IMMEDIATE');
  try {
    const sender = db.prepare('SELECT coins, display_name, username, avatar_color FROM users WHERE id = ?').get(req.userId);
    if (sender.coins < totalCoins) {
      db.exec('ROLLBACK');
      return res.status(400).json({ error: 'Coins kam hain! Daily bonus claim karo.' });
    }

    db.prepare('UPDATE users SET coins = coins - ? WHERE id = ?').run(totalCoins, req.userId);
    db.prepare('UPDATE users SET coins = coins + ? WHERE id = ?').run(totalCoins, receiverId);

    db.prepare(`
      INSERT INTO gift_transactions (id, gift_id, sender_id, receiver_id, room_id, quantity, total_coins, created_at)
      VALUES (?, ?, ?, ?, ?, ?, ?, ?)
    `).run(txId, gift.id, req.userId, receiverId, roomId || null, quantity, totalCoins, now);

    db.prepare(`
      INSERT INTO wallet_transactions (id, user_id, type, amount, description, created_at)
      VALUES (?, ?, 'gift_sent', ?, ?, ?)
    `).run(
      `wt_${crypto.randomUUID()}`,
      req.userId,
      -totalCoins,
      `${gift.emoji} ${gift.name} x${quantity} → ${receiver.display_name}`,
      now
    );

    db.prepare(`
      INSERT INTO wallet_transactions (id, user_id, type, amount, description, created_at)
      VALUES (?, ?, 'gift_received', ?, ?, ?)
    `).run(
      `wt_${crypto.randomUUID()}`,
      receiverId,
      totalCoins,
      `${gift.emoji} ${gift.name} x${quantity} ← ${sender.display_name}`,
      now
    );

    db.exec('COMMIT');
  } catch (err) {
    db.exec('ROLLBACK');
    throw err;
  }

  const senderUpdated = db.prepare('SELECT coins FROM users WHERE id = ?').get(req.userId);
  const giftEvent = {
    id: txId,
    roomId: roomId || null,
    quantity,
    totalCoins,
    createdAt: now,
    gift: {
      id: gift.id,
      name: gift.name,
      hindiName: gift.hindi_name,
      emoji: gift.emoji,
      coinCost: gift.coin_cost,
    },
    sender: {
      id: req.user.id,
      username: req.user.username,
      displayName: req.user.display_name,
      avatarColor: req.user.avatar_color,
    },
    receiver: {
      id: receiver.id,
      username: receiver.username,
      displayName: receiver.display_name,
      avatarColor: receiver.avatar_color,
    },
  };

  // Broadcast live gift celebration into the voice room!
  const io = req.app.get('io');
  if (io && roomId) {
    io.to(roomId).emit('gift:received', giftEvent);
    const msgId = `rm_${crypto.randomUUID()}`;
    const body = `${req.user.display_name} ne ${receiver.display_name} ko ${gift.emoji} ${gift.name}${quantity > 1 ? ` x${quantity}` : ''} bheja!`;
    db.prepare(`
      INSERT INTO room_messages (id, room_id, user_id, body, kind, created_at)
      VALUES (?, ?, ?, ?, 'gift', ?)
    `).run(msgId, roomId, req.userId, body, now);

    io.to(roomId).emit('chat:message', {
      id: msgId,
      roomId,
      body,
      kind: 'gift',
      createdAt: now,
      user: giftEvent.sender,
    });
  }

  return res.status(201).json({
    coins: senderUpdated.coins,
    giftEvent,
  });
});

module.exports = router;
