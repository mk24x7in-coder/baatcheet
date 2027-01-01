'use strict';

const fs = require('node:fs');
const path = require('node:path');
const { DatabaseSync } = require('node:sqlite');
const config = require('./config');

let dbInstance = null;

function initDb(customPath) {
  const dbPath = customPath || config.dbPath;
  if (dbPath !== ':memory:') {
    fs.mkdirSync(path.dirname(dbPath), { recursive: true });
  }
  const db = new DatabaseSync(dbPath);
  db.exec('PRAGMA journal_mode = WAL;');
  db.exec('PRAGMA foreign_keys = ON;');

  db.exec(`
    CREATE TABLE IF NOT EXISTS users (
      id TEXT PRIMARY KEY,
      username TEXT UNIQUE NOT NULL,
      display_name TEXT NOT NULL,
      phone TEXT UNIQUE,
      password_hash TEXT NOT NULL,
      bio TEXT NOT NULL DEFAULT '',
      language TEXT NOT NULL DEFAULT 'hi',
      avatar_color TEXT NOT NULL DEFAULT '#FF5722',
      coins INTEGER NOT NULL DEFAULT 500,
      last_daily_claim TEXT,
      is_verified INTEGER NOT NULL DEFAULT 0,
      created_at TEXT NOT NULL
    );

    CREATE TABLE IF NOT EXISTS follows (
      follower_id TEXT NOT NULL,
      following_id TEXT NOT NULL,
      created_at TEXT NOT NULL,
      PRIMARY KEY (follower_id, following_id),
      FOREIGN KEY (follower_id) REFERENCES users(id) ON DELETE CASCADE,
      FOREIGN KEY (following_id) REFERENCES users(id) ON DELETE CASCADE
    );

    CREATE TABLE IF NOT EXISTS posts (
      id TEXT PRIMARY KEY,
      author_id TEXT NOT NULL,
      content TEXT NOT NULL,
      topic TEXT NOT NULL DEFAULT 'Shayari',
      language TEXT NOT NULL DEFAULT 'hi',
      theme_key TEXT NOT NULL DEFAULT 'saffron',
      image_url TEXT,
      shares_count INTEGER NOT NULL DEFAULT 0,
      created_at TEXT NOT NULL,
      FOREIGN KEY (author_id) REFERENCES users(id) ON DELETE CASCADE
    );

    CREATE TABLE IF NOT EXISTS post_likes (
      post_id TEXT NOT NULL,
      user_id TEXT NOT NULL,
      created_at TEXT NOT NULL,
      PRIMARY KEY (post_id, user_id),
      FOREIGN KEY (post_id) REFERENCES posts(id) ON DELETE CASCADE,
      FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
    );

    CREATE TABLE IF NOT EXISTS post_comments (
      id TEXT PRIMARY KEY,
      post_id TEXT NOT NULL,
      author_id TEXT NOT NULL,
      body TEXT NOT NULL,
      created_at TEXT NOT NULL,
      FOREIGN KEY (post_id) REFERENCES posts(id) ON DELETE CASCADE,
      FOREIGN KEY (author_id) REFERENCES users(id) ON DELETE CASCADE
    );

    CREATE TABLE IF NOT EXISTS gifts (
      id TEXT PRIMARY KEY,
      name TEXT NOT NULL,
      hindi_name TEXT NOT NULL,
      emoji TEXT NOT NULL,
      coin_cost INTEGER NOT NULL,
      sort_order INTEGER NOT NULL DEFAULT 0
    );

    CREATE TABLE IF NOT EXISTS gift_transactions (
      id TEXT PRIMARY KEY,
      gift_id TEXT NOT NULL,
      sender_id TEXT NOT NULL,
      receiver_id TEXT NOT NULL,
      room_id TEXT,
      quantity INTEGER NOT NULL DEFAULT 1,
      total_coins INTEGER NOT NULL,
      created_at TEXT NOT NULL,
      FOREIGN KEY (gift_id) REFERENCES gifts(id),
      FOREIGN KEY (sender_id) REFERENCES users(id) ON DELETE CASCADE,
      FOREIGN KEY (receiver_id) REFERENCES users(id) ON DELETE CASCADE
    );

    CREATE TABLE IF NOT EXISTS wallet_transactions (
      id TEXT PRIMARY KEY,
      user_id TEXT NOT NULL,
      type TEXT NOT NULL,
      amount INTEGER NOT NULL,
      description TEXT NOT NULL,
      created_at TEXT NOT NULL,
      FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
    );

    CREATE TABLE IF NOT EXISTS rooms (
      id TEXT PRIMARY KEY,
      title TEXT NOT NULL,
      description TEXT NOT NULL DEFAULT '',
      topic TEXT NOT NULL DEFAULT 'Dosti',
      language TEXT NOT NULL DEFAULT 'hi',
      theme_key TEXT NOT NULL DEFAULT 'midnight',
      host_id TEXT NOT NULL,
      max_seats INTEGER NOT NULL DEFAULT 8,
      is_live INTEGER NOT NULL DEFAULT 1,
      created_at TEXT NOT NULL,
      FOREIGN KEY (host_id) REFERENCES users(id) ON DELETE CASCADE
    );

    CREATE TABLE IF NOT EXISTS room_messages (
      id TEXT PRIMARY KEY,
      room_id TEXT NOT NULL,
      user_id TEXT NOT NULL,
      body TEXT NOT NULL,
      kind TEXT NOT NULL DEFAULT 'text',
      created_at TEXT NOT NULL,
      FOREIGN KEY (room_id) REFERENCES rooms(id) ON DELETE CASCADE,
      FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
    );
  `);

  dbInstance = db;
  return db;
}

function getDb() {
  if (!dbInstance) {
    return initDb();
  }
  return dbInstance;
}

function formatUserPublic(row, viewerId = null, db = getDb()) {
  if (!row) return null;
  const followersCount = db
    .prepare('SELECT COUNT(*) AS c FROM follows WHERE following_id = ?')
    .get(row.id).c;
  const followingCount = db
    .prepare('SELECT COUNT(*) AS c FROM follows WHERE follower_id = ?')
    .get(row.id).c;
  const postsCount = db
    .prepare('SELECT COUNT(*) AS c FROM posts WHERE author_id = ?')
    .get(row.id).c;
  const giftsReceived = db
    .prepare('SELECT COALESCE(SUM(quantity), 0) AS c FROM gift_transactions WHERE receiver_id = ?')
    .get(row.id).c;

  let isFollowing = false;
  if (viewerId && viewerId !== row.id) {
    const f = db
      .prepare('SELECT 1 FROM follows WHERE follower_id = ? AND following_id = ?')
      .get(viewerId, row.id);
    isFollowing = Boolean(f);
  }

  return {
    id: row.id,
    username: row.username,
    displayName: row.display_name,
    bio: row.bio,
    language: row.language,
    avatarColor: row.avatar_color,
    isVerified: Boolean(row.is_verified),
    followersCount,
    followingCount,
    postsCount,
    giftsReceived,
    isFollowing,
    createdAt: row.created_at,
  };
}

function formatUserPrivate(row, db = getDb()) {
  if (!row) return null;
  return {
    ...formatUserPublic(row, row.id, db),
    phone: row.phone,
    coins: row.coins,
    lastDailyClaim: row.last_daily_claim,
  };
}

module.exports = {
  initDb,
  getDb,
  formatUserPublic,
  formatUserPrivate,
};
