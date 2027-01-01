'use strict';

const { initDb, getDb } = require('./db');
const { hashPassword } = require('./auth');

const DEFAULT_GIFTS = [
  { id: 'gift_rose', name: 'Rose', hindi_name: 'गुलाब', emoji: '🌹', coin_cost: 10, sort_order: 1 },
  { id: 'gift_chai', name: 'Cutting Chai', hindi_name: 'चाय', emoji: '☕', coin_cost: 20, sort_order: 2 },
  { id: 'gift_diya', name: 'Shubh Diya', hindi_name: 'दीया', emoji: '🪔', coin_cost: 50, sort_order: 3 },
  { id: 'gift_peacock', name: 'Mayur', hindi_name: 'मोर', emoji: '🦚', coin_cost: 100, sort_order: 4 },
  { id: 'gift_crown', name: 'Royal Crown', hindi_name: 'ताज', emoji: '👑', coin_cost: 250, sort_order: 5 },
  { id: 'gift_rocket', name: 'Mega Rocket', hindi_name: 'रॉकेट', emoji: '🚀', coin_cost: 500, sort_order: 6 },
];

function seedDatabase(db = getDb()) {
  const now = Date.now();
  const ts = (offsetMinutes) => new Date(now - offsetMinutes * 60_000).toISOString();

  // Always upsert gift catalog
  const upsertGift = db.prepare(`
    INSERT INTO gifts (id, name, hindi_name, emoji, coin_cost, sort_order)
    VALUES (?, ?, ?, ?, ?, ?)
    ON CONFLICT(id) DO UPDATE SET
      name = excluded.name,
      hindi_name = excluded.hindi_name,
      emoji = excluded.emoji,
      coin_cost = excluded.coin_cost,
      sort_order = excluded.sort_order
  `);
  for (const g of DEFAULT_GIFTS) {
    upsertGift.run(g.id, g.name, g.hindi_name, g.emoji, g.coin_cost, g.sort_order);
  }

  const userCount = db.prepare('SELECT COUNT(*) AS c FROM users').get().c;
  if (userCount > 0) {
    return { seeded: false, reason: 'already_populated' };
  }

  const demoPassword = hashPassword('demo1234');
  const users = [
    ['u_aarav', 'aarav_shayari', 'Aarav Sharma', '9800000001', 'Dil ki baat, lafzon ke saath ✨ | Roz shaam Voice Adda', 'hi', '#FF5722', 1200, 1, ts(5000)],
    ['u_priya', 'priya_kavyitri', 'Priya Verma', '9800000002', 'Kahaniyan, chai aur raat ki baatein ☕', 'hi', '#E91E63', 980, 1, ts(4800)],
    ['u_rohan', 'rohan_punjab', 'Rohan Gill', '9800000003', 'Punjabi beats & full masti 🎶', 'pa', '#7C3AED', 850, 0, ts(4200)],
    ['u_sneha', 'sneha_marathi', 'Sneha Kulkarni', '9800000004', 'मराठी कविता आणि भक्ती रंग 🙏', 'mr', '#0D9488', 760, 1, ts(3900)],
    ['u_vikram', 'vikram_cricket', 'Vikram Yadav', '9800000005', 'Match analysis & comedy nights 🏏😂', 'hi', '#2563EB', 640, 0, ts(3500)],
    ['u_ananya', 'ananya_music', 'Ananya Roy', '9800000006', 'Acoustic singing & late night jamming 🎸', 'bn', '#D97706', 1100, 1, ts(3100)],
  ];

  const insertUser = db.prepare(`
    INSERT INTO users (id, username, display_name, phone, password_hash, bio, language, avatar_color, coins, is_verified, created_at)
    VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
  `);
  for (const u of users) {
    insertUser.run(u[0], u[1], u[2], u[3], demoPassword, u[4], u[5], u[6], u[7], u[8], u[9]);
  }

  // Initial follows
  const follows = [
    ['u_aarav', 'u_priya'], ['u_aarav', 'u_ananya'], ['u_priya', 'u_aarav'],
    ['u_rohan', 'u_aarav'], ['u_sneha', 'u_priya'], ['u_vikram', 'u_rohan'],
    ['u_ananya', 'u_aarav'], ['u_ananya', 'u_sneha'],
  ];
  const insertFollow = db.prepare('INSERT INTO follows (follower_id, following_id, created_at) VALUES (?, ?, ?)');
  for (const [f, t] of follows) {
    insertFollow.run(f, t, ts(2000));
  }

  // Seed regional feed posts
  const posts = [
    ['p_1', 'u_aarav', 'वक़्त ने सिखाया है चुप रहना वरना,\nहम भी महफ़िलों की जान हुआ करते थे।\n\n❤️ agar baat dil ko chhoo gayi ho toh share karo!', 'Shayari', 'hi', 'saffron', 42, ts(40)],
    ['p_2', 'u_sneha', 'सकाळची पहिली प्रार्थना:\n"सर्वे भवन्तु सुखिनः, सर्वे सन्तु निरामयाः।"\nआपला आजचा दिवस आनंदात जावो! 🙏✨', 'Bhakti', 'mr', 'gold', 67, ts(95)],
    ['p_3', 'u_rohan', 'ਯਾਰੀ ਹੋਵੇ ਤਾਂ ਐਸੀ ਹੋਵੇ,\nਜੋ ਔਖੇ ਵੇਲੇ ਵੀ ਸਾਥ ਨਾ ਛੱਡੇ! 💪🔥\nTag karo apne pakke dost ko!', 'Dosti', 'pa', 'violet', 51, ts(140)],
    ['p_4', 'u_priya', 'बारिश की बूँदें, अदरक वाली चाय,\nऔर पुरानी किताबों की खुशबू —\nकभी-कभी ज़िन्दगी बस इतनी सी होती है। ☕📖', 'Kahaniyan', 'hi', 'rose', 88, ts(190)],
    ['p_5', 'u_vikram', 'Boss: "Late kyun aaye?"\nMe: "Sir, raaste mein ek board tha — Ahead: Slow Down!" 😂\nAb toh promotion pakka hai!', 'Comedy', 'hi', 'teal', 124, ts(250)],
    ['p_6', 'u_ananya', 'জীবন মানেই आगे বেড়ে চলা —\nযেখানেই থেমে থাকো, আবার নতুন করে শুরু করো।\nAaj raat 9 baje live singing room mein milte hain! 🎸✨', 'Music', 'bn', 'indigo', 39, ts(310)],
    ['p_7', 'u_aarav', 'कोशिश करने वालों की कभी हार नहीं होती,\nहर सुबह एक नया मौका लेकर आती है।\nगुड मॉर्निंग दोस्तों! 🌅', 'Motivation', 'hi', 'emerald', 75, ts(400)],
    ['p_8', 'u_vikram', 'Aaj ke match mein kaun jeetega?\nComment mein apni team ka naam likho aur 8 PM wale Cricket Voice Adda mein aao! 🏏🔥', 'Cricket', 'hi', 'sunset', 93, ts(480)],
  ];
  const insertPost = db.prepare(`
    INSERT INTO posts (id, author_id, content, topic, language, theme_key, shares_count, created_at)
    VALUES (?, ?, ?, ?, ?, ?, ?, ?)
  `);
  for (const p of posts) {
    insertPost.run(p[0], p[1], p[2], p[3], p[4], p[5], p[6], p[7]);
  }

  // Seed likes
  const likes = [
    ['p_1', 'u_priya'], ['p_1', 'u_rohan'], ['p_1', 'u_ananya'], ['p_1', 'u_sneha'],
    ['p_2', 'u_aarav'], ['p_2', 'u_ananya'], ['p_2', 'u_priya'],
    ['p_3', 'u_vikram'], ['p_3', 'u_aarav'],
    ['p_4', 'u_aarav'], ['p_4', 'u_sneha'], ['p_4', 'u_ananya'], ['p_4', 'u_vikram'],
    ['p_5', 'u_aarav'], ['p_5', 'u_rohan'], ['p_5', 'u_priya'],
    ['p_6', 'u_aarav'], ['p_6', 'u_priya'],
    ['p_7', 'u_sneha'], ['p_7', 'u_rohan'],
    ['p_8', 'u_rohan'], ['p_8', 'u_aarav'],
  ];
  const insertLike = db.prepare('INSERT INTO post_likes (post_id, user_id, created_at) VALUES (?, ?, ?)');
  for (const [pid, uid] of likes) {
    insertLike.run(pid, uid, ts(30));
  }

  // Seed comments
  const comments = [
    ['c_1', 'p_1', 'u_priya', 'Wah wah! Kya khoob likha hai Aarav ji 🔥', ts(35)],
    ['c_2', 'p_1', 'u_ananya', 'Dil jeet liya bhai ❤️', ts(22)],
    ['c_3', 'p_4', 'u_aarav', 'Ek cup chai idhar bhi bhej do ☕😄', ts(150)],
    ['c_4', 'p_5', 'u_rohan', 'Hahaha ekdum solid jawaab 😂', ts(200)],
    ['c_5', 'p_8', 'u_rohan', 'AAJ TOH DHAMAKA HOGA! 🏏', ts(380)],
  ];
  const insertComment = db.prepare('INSERT INTO post_comments (id, post_id, author_id, body, created_at) VALUES (?, ?, ?, ?, ?)');
  for (const c of comments) {
    insertComment.run(c[0], c[1], c[2], c[3], c[4]);
  }

  // Seed live Voice Chat Rooms
  const rooms = [
    ['r_shayari_night', 'Shaam-e-Shayari & Dosti 🌙', 'Aao milkar shayari sunate hain, dil ki baat karte hain! Sabka swagat hai.', 'Shayari', 'hi', 'midnight', 'u_aarav', 8, 1, ts(60)],
    ['r_punjabi_adda', 'Punjabi Masti & Gana Adda 🎶', 'Non-stop Punjabi beats, jokes aur doston ke saath gupshup!', 'Music', 'pa', 'violet', 'u_rohan', 8, 1, ts(45)],
    ['r_bhakti_sangam', 'Subah Bhakti & Prarthana 🙏', 'Bhajan, shlok aur positive baatein — dil ko sukoon.', 'Bhakti', 'mr', 'saffron', 'u_sneha', 8, 1, ts(90)],
    ['r_cricket_talk', 'Cricket Chai & Live Charcha 🏏', 'Match predictions, classic moments aur comedy commentary!', 'Cricket', 'hi', 'ocean', 'u_vikram', 8, 1, ts(20)],
  ];
  const insertRoom = db.prepare(`
    INSERT INTO rooms (id, title, description, topic, language, theme_key, host_id, max_seats, is_live, created_at)
    VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
  `);
  for (const r of rooms) {
    insertRoom.run(r[0], r[1], r[2], r[3], r[4], r[5], r[6], r[7], r[8], r[9]);
  }

  // Seed room chat messages
  const msgs = [
    ['rm_1', 'r_shayari_night', 'u_aarav', 'Swagat hai sabka! Haath uthao aur seat par aao shayari sunane 🎤', 'text', ts(55)],
    ['rm_2', 'r_shayari_night', 'u_priya', 'Namaste dosto! Chai ready hai ☕', 'text', ts(50)],
    ['rm_3', 'r_punjabi_adda', 'u_rohan', 'Sat Sri Akal ji! Aaj kis gana sunna hai?', 'text', ts(40)],
    ['rm_4', 'r_bhakti_sangam', 'u_sneha', 'सर्वांचे मनापासून स्वागत! 🙏', 'text', ts(80)],
  ];
  const insertMsg = db.prepare(`
    INSERT INTO room_messages (id, room_id, user_id, body, kind, created_at)
    VALUES (?, ?, ?, ?, ?, ?)
  `);
  for (const m of msgs) {
    insertMsg.run(m[0], m[1], m[2], m[3], m[4], m[5]);
  }

  // Seed initial wallet bonus entries
  const insertWallet = db.prepare(`
    INSERT INTO wallet_transactions (id, user_id, type, amount, description, created_at)
    VALUES (?, ?, ?, ?, ?, ?)
  `);
  for (const u of users) {
    insertWallet.run(`wt_init_${u[0]}`, u[0], 'bonus', u[7], 'Welcome bonus coins 🎉', u[9]);
  }

  return { seeded: true, users: users.length, posts: posts.length, rooms: rooms.length };
}

if (require.main === module) {
  const db = initDb();
  const result = seedDatabase(db);
  console.log('Seed result:', result);
}

module.exports = { seedDatabase, DEFAULT_GIFTS };
