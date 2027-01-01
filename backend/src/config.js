'use strict';

const path = require('node:path');

const LANGUAGES = [
  { code: 'hi', name: 'Hindi', nativeName: 'हिन्दी' },
  { code: 'mr', name: 'Marathi', nativeName: 'मराठी' },
  { code: 'pa', name: 'Punjabi', nativeName: 'ਪੰਜਾਬੀ' },
  { code: 'ta', name: 'Tamil', nativeName: 'தமிழ்' },
  { code: 'te', name: 'Telugu', nativeName: 'తెలుగు' },
  { code: 'bn', name: 'Bengali', nativeName: 'বাংলা' },
  { code: 'en', name: 'English', nativeName: 'English' },
];

const TOPICS = [
  'Shayari',
  'Bhakti',
  'Dosti',
  'Comedy',
  'Motivation',
  'Cricket',
  'Music',
  'Kahaniyan',
];

function buildIceServers() {
  const servers = [
    { urls: 'stun:stun.l.google.com:19302' },
    { urls: 'stun:stun1.l.google.com:19302' },
  ];
  if (process.env.TURN_URL) {
    const turn = { urls: process.env.TURN_URL };
    if (process.env.TURN_USERNAME) turn.username = process.env.TURN_USERNAME;
    if (process.env.TURN_CREDENTIAL) turn.credential = process.env.TURN_CREDENTIAL;
    servers.push(turn);
  }
  return servers;
}

const config = {
  port: Number(process.env.PORT || 3000),
  jwtSecret: process.env.JWT_SECRET || 'baatcheet-dev-secret-change-in-production',
  dbPath: process.env.DB_PATH || path.join(__dirname, '..', 'data', 'baatcheet.db'),
  dailyBonusCoins: Number(process.env.DAILY_BONUS_COINS || 100),
  defaultSignupCoins: Number(process.env.DEFAULT_SIGNUP_COINS || 500),
  maxRoomSeats: Number(process.env.MAX_ROOM_SEATS || 8),
  languages: LANGUAGES,
  topics: TOPICS,
  iceServers: buildIceServers(),
};

module.exports = config;
