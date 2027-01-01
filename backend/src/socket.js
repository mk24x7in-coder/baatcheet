'use strict';

const crypto = require('node:crypto');
const { verifyToken } = require('./auth');
const { getDb } = require('./db');
const config = require('./config');
const roomManager = require('./roomManager');

const ALLOWED_REACTIONS = new Set(['❤️', '🔥', '👏', '😂', '🙏', '🎉', '🌹', '💯']);

function attachSocketHandlers(io) {
  // Authenticate every socket connection via JWT token
  io.use((socket, next) => {
    const token =
      socket.handshake.auth?.token ||
      (socket.handshake.headers?.authorization || '').replace(/^Bearer\s+/i, '').trim();
    if (!token) {
      return next(new Error('Authentication token required'));
    }
    const userId = verifyToken(token);
    if (!userId) {
      return next(new Error('Invalid authentication token'));
    }
    const user = getDb().prepare('SELECT * FROM users WHERE id = ?').get(userId);
    if (!user) {
      return next(new Error('User not found'));
    }
    socket.userId = user.id;
    socket.userRow = user;
    return next();
  });

  io.on('connection', (socket) => {
    const refreshUser = () => getDb().prepare('SELECT * FROM users WHERE id = ?').get(socket.userId) || socket.userRow;

    const emitRoomState = (roomId) => {
      const snapshot = roomManager.buildRoomSnapshot(roomId);
      if (snapshot) {
        io.to(roomId).emit('room:state', snapshot);
      }
      io.emit('rooms:updated', {
        roomId,
        ...roomManager.getLiveCounts(roomId),
      });
    };

    const saveAndBroadcastSystemMsg = (roomId, userRow, body) => {
      const db = getDb();
      const id = `rm_${crypto.randomUUID()}`;
      const createdAt = new Date().toISOString();
      db.prepare(`
        INSERT INTO room_messages (id, room_id, user_id, body, kind, created_at)
        VALUES (?, ?, ?, ?, 'system', ?)
      `).run(id, roomId, userRow.id, body, createdAt);

      io.to(roomId).emit('chat:message', {
        id,
        roomId,
        body,
        kind: 'system',
        createdAt,
        user: {
          id: userRow.id,
          username: userRow.username,
          displayName: userRow.display_name,
          avatarColor: userRow.avatar_color,
          isVerified: Boolean(userRow.is_verified),
        },
      });
    };

    // ---- Room Join / Leave ----
    socket.on('room:join', ({ roomId } = {}, ack) => {
      try {
        if (!roomId) return ack?.({ error: 'roomId is required' });
        const userRow = refreshUser();
        const state = roomManager.joinRoom(roomId, socket.id, userRow);
        if (!state) return ack?.({ error: 'Room not found' });

        socket.join(roomId);
        socket.currentRoomId = roomId;

        const snapshot = roomManager.buildRoomSnapshot(roomId);
        // Send ICE servers + existing peer list for WebRTC audio mesh
        const existingPeers = Array.from(state.participants.values())
          .filter((p) => p.socketId !== socket.id)
          .map((p) => ({
            socketId: p.socketId,
            userId: p.user.id,
            displayName: p.user.displayName,
            seatIndex: p.seatIndex,
          }));

        socket.emit('webrtc:config', {
          iceServers: config.iceServers,
          peers: existingPeers,
        });

        socket.to(roomId).emit('webrtc:peer-joined', {
          socketId: socket.id,
          userId: userRow.id,
          displayName: userRow.display_name,
        });

        emitRoomState(roomId);
        saveAndBroadcastSystemMsg(roomId, userRow, `${userRow.display_name} room mein aaye 🎉`);
        return ack?.({ ok: true, room: snapshot, iceServers: config.iceServers, peers: existingPeers });
      } catch (err) {
        return ack?.({ error: err.message });
      }
    });

    socket.on('room:leave', ({ roomId } = {}, ack) => {
      const targetRoomId = roomId || socket.currentRoomId;
      if (targetRoomId) {
        const res = roomManager.leaveRoom(targetRoomId, socket.id);
        socket.leave(targetRoomId);
        if (res) {
          socket.to(targetRoomId).emit('webrtc:peer-left', {
            socketId: socket.id,
            userId: res.participant.user.id,
          });
          emitRoomState(targetRoomId);
        }
        if (socket.currentRoomId === targetRoomId) socket.currentRoomId = null;
      }
      return ack?.({ ok: true });
    });

    // ---- Seat Management (Raise Hand, Take, Approve, Reject, Leave, Kick, Lock) ----
    socket.on('seat:request', ({ roomId } = {}, ack) => {
      const rId = roomId || socket.currentRoomId;
      const res = roomManager.requestSeat(rId, socket.id);
      if (res.error) return ack?.({ error: res.error });
      emitRoomState(rId);
      io.to(rId).emit('seat:raised', { userId: socket.userId, roomId: rId });
      return ack?.({ ok: true });
    });

    socket.on('seat:withdraw', ({ roomId } = {}, ack) => {
      const rId = roomId || socket.currentRoomId;
      const res = roomManager.withdrawSeatRequest(rId, socket.id);
      if (res.error) return ack?.({ error: res.error });
      emitRoomState(rId);
      return ack?.({ ok: true });
    });

    socket.on('seat:take', ({ roomId, seatIndex } = {}, ack) => {
      const rId = roomId || socket.currentRoomId;
      const res = roomManager.takeOpenSeat(rId, socket.id, Number(seatIndex));
      if (res.error) return ack?.({ error: res.error });
      emitRoomState(rId);
      return ack?.({ ok: true, seat: res.seat });
    });

    socket.on('seat:approve', ({ roomId, userId, seatIndex = null } = {}, ack) => {
      const rId = roomId || socket.currentRoomId;
      const res = roomManager.approveSeat(
        rId,
        socket.userId,
        userId,
        seatIndex === null ? null : Number(seatIndex)
      );
      if (res.error) return ack?.({ error: res.error });
      io.to(res.target.socketId).emit('seat:approved', {
        roomId: rId,
        seatIndex: res.seat.seatIndex,
      });
      emitRoomState(rId);
      return ack?.({ ok: true, seat: res.seat });
    });

    socket.on('seat:reject', ({ roomId, userId } = {}, ack) => {
      const rId = roomId || socket.currentRoomId;
      const res = roomManager.rejectSeat(rId, socket.userId, userId);
      if (res.error) return ack?.({ error: res.error });
      emitRoomState(rId);
      return ack?.({ ok: true });
    });

    socket.on('seat:leave', ({ roomId } = {}, ack) => {
      const rId = roomId || socket.currentRoomId;
      const res = roomManager.leaveSeat(rId, socket.id);
      if (res.error) return ack?.({ error: res.error });
      emitRoomState(rId);
      return ack?.({ ok: true });
    });

    socket.on('seat:kick', ({ roomId, seatIndex } = {}, ack) => {
      const rId = roomId || socket.currentRoomId;
      const res = roomManager.kickFromSeat(rId, socket.userId, Number(seatIndex));
      if (res.error) return ack?.({ error: res.error });
      if (res.kickedSocketId) {
        io.to(res.kickedSocketId).emit('seat:kicked', { roomId: rId });
      }
      emitRoomState(rId);
      return ack?.({ ok: true });
    });

    socket.on('seat:lock', ({ roomId, seatIndex } = {}, ack) => {
      const rId = roomId || socket.currentRoomId;
      const res = roomManager.toggleSeatLock(rId, socket.userId, Number(seatIndex));
      if (res.error) return ack?.({ error: res.error });
      emitRoomState(rId);
      return ack?.({ ok: true, isLocked: res.seat.isLocked });
    });

    // ---- Mic Mute & Speaking Indicators ----
    socket.on('mic:toggle', ({ roomId, userId, isMuted } = {}, ack) => {
      const rId = roomId || socket.currentRoomId;
      const targetUserId = userId || socket.userId;
      const res = roomManager.setMute(rId, socket.userId, targetUserId, isMuted);
      if (res.error) return ack?.({ error: res.error });
      if (targetUserId !== socket.userId && res.seat.socketId) {
        io.to(res.seat.socketId).emit('mic:forced', { roomId: rId, isMuted: res.seat.isMuted });
      }
      emitRoomState(rId);
      return ack?.({ ok: true, isMuted: res.seat.isMuted });
    });

    socket.on('mic:speaking', ({ roomId, isSpeaking } = {}) => {
      const rId = roomId || socket.currentRoomId;
      const seat = roomManager.setSpeaking(rId, socket.userId, isSpeaking);
      if (seat) {
        io.to(rId).emit('mic:speaking', {
          userId: socket.userId,
          seatIndex: seat.seatIndex,
          isSpeaking: seat.isSpeaking,
        });
      }
    });

    // ---- Live Room Chat & Floating Emoji Reactions ----
    socket.on('chat:message', ({ roomId, body } = {}, ack) => {
      const rId = roomId || socket.currentRoomId;
      const text = String(body || '').trim();
      if (!rId || !text) return ack?.({ error: 'Message cannot be empty' });
      if (text.length > 400) return ack?.({ error: 'Message too long (max 400 chars)' });

      const userRow = refreshUser();
      const id = `rm_${crypto.randomUUID()}`;
      const createdAt = new Date().toISOString();
      getDb().prepare(`
        INSERT INTO room_messages (id, room_id, user_id, body, kind, created_at)
        VALUES (?, ?, ?, ?, 'text', ?)
      `).run(id, rId, userRow.id, text, createdAt);

      const message = {
        id,
        roomId: rId,
        body: text,
        kind: 'text',
        createdAt,
        user: {
          id: userRow.id,
          username: userRow.username,
          displayName: userRow.display_name,
          avatarColor: userRow.avatar_color,
          isVerified: Boolean(userRow.is_verified),
        },
      };
      io.to(rId).emit('chat:message', message);
      return ack?.({ ok: true, message });
    });

    socket.on('room:reaction', ({ roomId, emoji } = {}) => {
      const rId = roomId || socket.currentRoomId;
      if (!rId || !ALLOWED_REACTIONS.has(emoji)) return;
      const userRow = refreshUser();
      io.to(rId).emit('room:reaction', {
        id: crypto.randomUUID(),
        roomId: rId,
        emoji,
        userId: userRow.id,
        displayName: userRow.display_name,
        createdAt: new Date().toISOString(),
      });
    });

    // ---- WebRTC Audio Signaling Relay ----
    socket.on('webrtc:offer', ({ targetSocketId, sdp, roomId } = {}) => {
      if (!targetSocketId || !sdp) return;
      io.to(targetSocketId).emit('webrtc:offer', {
        fromSocketId: socket.id,
        fromUserId: socket.userId,
        roomId: roomId || socket.currentRoomId,
        sdp,
      });
    });

    socket.on('webrtc:answer', ({ targetSocketId, sdp, roomId } = {}) => {
      if (!targetSocketId || !sdp) return;
      io.to(targetSocketId).emit('webrtc:answer', {
        fromSocketId: socket.id,
        fromUserId: socket.userId,
        roomId: roomId || socket.currentRoomId,
        sdp,
      });
    });

    socket.on('webrtc:ice-candidate', ({ targetSocketId, candidate, roomId } = {}) => {
      if (!targetSocketId || !candidate) return;
      io.to(targetSocketId).emit('webrtc:ice-candidate', {
        fromSocketId: socket.id,
        fromUserId: socket.userId,
        roomId: roomId || socket.currentRoomId,
        candidate,
      });
    });

    socket.on('disconnect', () => {
      const leftRooms = roomManager.leaveAllRooms(socket.id);
      for (const { roomId, participant } of leftRooms) {
        socket.to(roomId).emit('webrtc:peer-left', {
          socketId: socket.id,
          userId: participant.user.id,
        });
        emitRoomState(roomId);
      }
    });
  });
}

module.exports = { attachSocketHandlers };
