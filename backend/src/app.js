'use strict';

const http = require('node:http');
const express = require('express');
const cors = require('cors');
const { Server } = require('socket.io');

const config = require('./config');
const { initDb, getDb } = require('./db');
const { seedDatabase } = require('./seed');
const { attachSocketHandlers } = require('./socket');

const authRoutes = require('./routes/auth');
const usersRoutes = require('./routes/users');
const postsRoutes = require('./routes/posts');
const walletRoutes = require('./routes/wallet');
const roomsRoutes = require('./routes/rooms');

function createServer({ dbPath = config.dbPath, seed = true } = {}) {
  const db = initDb(dbPath);
  if (seed) {
    seedDatabase(db);
  }

  const app = express();
  const server = http.createServer(app);
  const io = new Server(server, {
    cors: { origin: '*', methods: ['GET', 'POST', 'PATCH', 'DELETE'] },
    pingInterval: 15000,
    pingTimeout: 20000,
  });

  app.set('trust proxy', 1);
  app.set('io', io);
  app.use(cors({ origin: '*' }));
  app.use(express.json({ limit: '2mb' }));

  app.get('/', (_req, res) => {
    const roomsCount = getDb().prepare('SELECT COUNT(*) AS c FROM rooms WHERE is_live = 1').get().c;
    const postsCount = getDb().prepare('SELECT COUNT(*) AS c FROM posts').get().c;
    const usersCount = getDb().prepare('SELECT COUNT(*) AS c FROM users').get().c;
    res.json({
      app: 'BaatCheet (बातचीत) API & WebRTC Signaling Server',
      status: 'ok',
      stats: { roomsCount, postsCount, usersCount },
      endpoints: ['/api/health', '/api/meta', '/api/auth', '/api/users', '/api/posts', '/api/rooms', '/api/wallet'],
    });
  });

  app.get('/api/health', (_req, res) => {
    res.json({
      status: 'ok',
      uptimeSeconds: Math.round(process.uptime()),
      iceServers: config.iceServers,
    });
  });

  app.get('/api/meta', (_req, res) => {
    res.json({
      languages: config.languages,
      topics: config.topics,
      maxRoomSeats: config.maxRoomSeats,
      iceServers: config.iceServers,
    });
  });

  app.use('/api/auth', authRoutes);
  app.use('/api/users', usersRoutes);
  app.use('/api/posts', postsRoutes);
  app.use('/api/wallet', walletRoutes);
  app.use('/api/rooms', roomsRoutes);

  app.use((req, res) => {
    res.status(404).json({ error: `Route not found: ${req.method} ${req.path}` });
  });

  // eslint-disable-next-line no-unused-vars
  app.use((err, _req, res, _next) => {
    console.error('[Server Error]', err);
    res.status(500).json({ error: 'Internal server error' });
  });

  attachSocketHandlers(io);

  return { app, server, io, db };
}

module.exports = { createServer };
