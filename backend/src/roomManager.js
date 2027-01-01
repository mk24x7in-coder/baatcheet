'use strict';

const { getDb, formatUserPublic } = require('./db');

/**
 * In-memory real-time room state synchronized with SQLite `rooms` & `room_messages`.
 * Each room has:
 *   - seats: Array(maxSeats) of null | { seatIndex, user, socketId, isMuted, isSpeaking, isLocked }
 *   - participants: Map<socketId, { socketId, user, seatIndex, joinedAt }>
 *   - raisedHands: Map<userId, { user, socketId, requestedAt }>
 *   - lockedSeats: Set<number>
 */
class RoomManager {
  constructor() {
    this.rooms = new Map();
  }

  ensureRoom(roomId) {
    if (this.rooms.has(roomId)) return this.rooms.get(roomId);
    const db = getDb();
    const row = db.prepare('SELECT * FROM rooms WHERE id = ?').get(roomId);
    if (!row) return null;

    const maxSeats = row.max_seats || 8;
    const state = {
      id: row.id,
      hostId: row.host_id,
      maxSeats,
      seats: Array.from({ length: maxSeats }, (_, i) => ({
        seatIndex: i,
        user: null,
        socketId: null,
        isMuted: true,
        isSpeaking: false,
        isLocked: false,
      })),
      participants: new Map(),
      raisedHands: new Map(),
    };
    this.rooms.set(roomId, state);
    return state;
  }

  getRoomRow(roomId) {
    return getDb().prepare('SELECT * FROM rooms WHERE id = ?').get(roomId);
  }

  getRecentMessages(roomId, limit = 50) {
    const db = getDb();
    const rows = db
      .prepare(`
        SELECT m.*, u.username, u.display_name, u.avatar_color, u.is_verified
        FROM room_messages m
        JOIN users u ON u.id = m.user_id
        WHERE m.room_id = ?
        ORDER BY m.created_at DESC
        LIMIT ?
      `)
      .all(roomId, limit)
      .reverse();

    return rows.map((r) => ({
      id: r.id,
      roomId: r.room_id,
      body: r.body,
      kind: r.kind,
      createdAt: r.created_at,
      user: {
        id: r.user_id,
        username: r.username,
        displayName: r.display_name,
        avatarColor: r.avatar_color,
        isVerified: Boolean(r.is_verified),
      },
    }));
  }

  joinRoom(roomId, socketId, userRow) {
    const state = this.ensureRoom(roomId);
    if (!state) return null;

    const publicUser = {
      id: userRow.id,
      username: userRow.username,
      displayName: userRow.display_name,
      avatarColor: userRow.avatar_color,
      language: userRow.language,
      isVerified: Boolean(userRow.is_verified),
    };

    // If same user had a stale socket in this room, remove it first
    for (const [sid, p] of state.participants.entries()) {
      if (p.user.id === userRow.id && sid !== socketId) {
        this._vacateSocketFromSeat(state, sid);
        state.participants.delete(sid);
      }
    }

    let seatIndex = null;
    // Automatically seat the host in seat 0 when they join
    if (userRow.id === state.hostId) {
      const seat0 = state.seats[0];
      if (!seat0.user || seat0.user.id === userRow.id) {
        seat0.user = publicUser;
        seat0.socketId = socketId;
        seat0.isLocked = false;
        seat0.isMuted = false;
        seat0.isSpeaking = false;
        seatIndex = 0;
      }
    }

    state.participants.set(socketId, {
      socketId,
      user: publicUser,
      seatIndex,
      joinedAt: new Date().toISOString(),
    });

    return state;
  }

  leaveRoom(roomId, socketId) {
    const state = this.rooms.get(roomId);
    if (!state) return null;

    const participant = state.participants.get(socketId);
    if (!participant) return null;

    this._vacateSocketFromSeat(state, socketId);
    state.raisedHands.delete(participant.user.id);
    state.participants.delete(socketId);

    return { state, participant };
  }

  leaveAllRooms(socketId) {
    const left = [];
    for (const roomId of this.rooms.keys()) {
      const res = this.leaveRoom(roomId, socketId);
      if (res) {
        left.push({ roomId, ...res });
      }
    }
    return left;
  }

  _vacateSocketFromSeat(state, socketId) {
    for (const seat of state.seats) {
      if (seat.socketId === socketId) {
        seat.user = null;
        seat.socketId = null;
        seat.isMuted = true;
        seat.isSpeaking = false;
      }
    }
  }

  _vacateUserFromSeat(state, userId) {
    for (const seat of state.seats) {
      if (seat.user && seat.user.id === userId) {
        const oldSocketId = seat.socketId;
        seat.user = null;
        seat.socketId = null;
        seat.isMuted = true;
        seat.isSpeaking = false;
        return oldSocketId;
      }
    }
    return null;
  }

  getParticipantByUserId(state, userId) {
    for (const p of state.participants.values()) {
      if (p.user.id === userId) return p;
    }
    return null;
  }

  findUserSeat(state, userId) {
    return state.seats.find((s) => s.user && s.user.id === userId) || null;
  }

  requestSeat(roomId, socketId) {
    const state = this.ensureRoom(roomId);
    if (!state) return { error: 'Room not found' };
    const p = state.participants.get(socketId);
    if (!p) return { error: 'Join the room first' };
    if (this.findUserSeat(state, p.user.id)) {
      return { error: 'Already on a seat' };
    }
    state.raisedHands.set(p.user.id, {
      user: p.user,
      socketId,
      requestedAt: new Date().toISOString(),
    });
    return { state };
  }

  withdrawSeatRequest(roomId, socketId) {
    const state = this.ensureRoom(roomId);
    if (!state) return { error: 'Room not found' };
    const p = state.participants.get(socketId);
    if (p) state.raisedHands.delete(p.user.id);
    return { state };
  }

  takeOpenSeat(roomId, socketId, seatIndex) {
    const state = this.ensureRoom(roomId);
    if (!state) return { error: 'Room not found' };
    const p = state.participants.get(socketId);
    if (!p) return { error: 'Join the room first' };
    const seat = state.seats[seatIndex];
    if (!seat) return { error: 'Invalid seat index' };
    if (seat.isLocked && p.user.id !== state.hostId) {
      return { error: 'This seat is locked by the host' };
    }
    if (seat.user && seat.user.id !== p.user.id) {
      return { error: 'Seat is already occupied' };
    }

    // Move from previous seat if any
    this._vacateUserFromSeat(state, p.user.id);
    seat.user = p.user;
    seat.socketId = p.socketId;
    seat.isMuted = false;
    seat.isSpeaking = false;
    p.seatIndex = seatIndex;
    state.raisedHands.delete(p.user.id);

    return { state, seat };
  }

  approveSeat(roomId, actorUserId, targetUserId, preferredSeatIndex = null) {
    const state = this.ensureRoom(roomId);
    if (!state) return { error: 'Room not found' };
    if (actorUserId !== state.hostId) {
      return { error: 'Only the host can approve speakers' };
    }
    const target = this.getParticipantByUserId(state, targetUserId);
    if (!target) return { error: 'User is no longer in the room' };

    let seat = null;
    if (preferredSeatIndex !== null && state.seats[preferredSeatIndex] && !state.seats[preferredSeatIndex].user) {
      seat = state.seats[preferredSeatIndex];
    } else {
      seat = state.seats.find((s) => !s.user && !s.isLocked) || state.seats.find((s) => !s.user);
    }
    if (!seat) return { error: 'All speaker seats are full' };

    this._vacateUserFromSeat(state, targetUserId);
    seat.user = target.user;
    seat.socketId = target.socketId;
    seat.isLocked = false;
    seat.isMuted = false;
    seat.isSpeaking = false;
    target.seatIndex = seat.seatIndex;
    state.raisedHands.delete(targetUserId);

    return { state, seat, target };
  }

  rejectSeat(roomId, actorUserId, targetUserId) {
    const state = this.ensureRoom(roomId);
    if (!state) return { error: 'Room not found' };
    if (actorUserId !== state.hostId) {
      return { error: 'Only the host can reject requests' };
    }
    state.raisedHands.delete(targetUserId);
    return { state };
  }

  leaveSeat(roomId, socketId) {
    const state = this.ensureRoom(roomId);
    if (!state) return { error: 'Room not found' };
    const p = state.participants.get(socketId);
    if (!p) return { error: 'Participant not found' };
    this._vacateSocketFromSeat(state, socketId);
    p.seatIndex = null;
    return { state, participant: p };
  }

  kickFromSeat(roomId, actorUserId, seatIndex) {
    const state = this.ensureRoom(roomId);
    if (!state) return { error: 'Room not found' };
    if (actorUserId !== state.hostId) {
      return { error: 'Only the host can remove speakers' };
    }
    const seat = state.seats[seatIndex];
    if (!seat) return { error: 'Invalid seat index' };
    if (!seat.user) return { state };
    if (seat.user.id === state.hostId) {
      return { error: 'Host cannot be kicked from their own seat' };
    }
    const kickedSocketId = seat.socketId;
    const kickedUser = seat.user;
    const p = state.participants.get(kickedSocketId);
    if (p) p.seatIndex = null;
    seat.user = null;
    seat.socketId = null;
    seat.isMuted = true;
    seat.isSpeaking = false;
    return { state, kickedUser, kickedSocketId };
  }

  toggleSeatLock(roomId, actorUserId, seatIndex) {
    const state = this.ensureRoom(roomId);
    if (!state) return { error: 'Room not found' };
    if (actorUserId !== state.hostId) {
      return { error: 'Only the host can lock or unlock seats' };
    }
    const seat = state.seats[seatIndex];
    if (!seat) return { error: 'Invalid seat index' };
    if (seat.user && seat.user.id === state.hostId) {
      return { error: 'Cannot lock host seat while occupied' };
    }
    seat.isLocked = !seat.isLocked;
    return { state, seat };
  }

  setMute(roomId, actorUserId, targetUserId, isMuted) {
    const state = this.ensureRoom(roomId);
    if (!state) return { error: 'Room not found' };
    if (actorUserId !== targetUserId && actorUserId !== state.hostId) {
      return { error: 'Not allowed to change mute state' };
    }
    const seat = this.findUserSeat(state, targetUserId);
    if (!seat) return { error: 'User is not on a speaker seat' };
    seat.isMuted = Boolean(isMuted);
    if (seat.isMuted) seat.isSpeaking = false;
    return { state, seat };
  }

  setSpeaking(roomId, userId, isSpeaking) {
    const state = this.rooms.get(roomId);
    if (!state) return null;
    const seat = this.findUserSeat(state, userId);
    if (!seat) return null;
    seat.isSpeaking = Boolean(isSpeaking) && !seat.isMuted;
    return seat;
  }

  getActiveSpeakers(roomId) {
    const state = this.rooms.get(roomId);
    if (!state) return [];
    return state.seats
      .filter((s) => s.user && s.socketId)
      .map((s) => ({
        seatIndex: s.seatIndex,
        socketId: s.socketId,
        userId: s.user.id,
        isMuted: s.isMuted,
      }));
  }

  getLiveCounts(roomId) {
    const state = this.rooms.get(roomId);
    if (!state) return { participantCount: 0, speakerCount: 0 };
    return {
      participantCount: state.participants.size,
      speakerCount: state.seats.filter((s) => s.user !== null).length,
    };
  }

  buildRoomSummary(roomRow, viewerId = null) {
    const db = getDb();
    const hostRow = db.prepare('SELECT * FROM users WHERE id = ?').get(roomRow.host_id);
    const counts = this.getLiveCounts(roomRow.id);
    const state = this.rooms.get(roomRow.id);
    const activeAvatars = state
      ? state.seats.filter((s) => s.user).map((s) => s.user).slice(0, 4)
      : [];

    return {
      id: roomRow.id,
      title: roomRow.title,
      description: roomRow.description,
      topic: roomRow.topic,
      language: roomRow.language,
      themeKey: roomRow.theme_key,
      maxSeats: roomRow.max_seats,
      isLive: Boolean(roomRow.is_live),
      createdAt: roomRow.created_at,
      host: formatUserPublic(hostRow, viewerId, db),
      participantCount: counts.participantCount,
      speakerCount: counts.speakerCount,
      speakersPreview: activeAvatars,
    };
  }

  buildRoomSnapshot(roomId) {
    const row = this.getRoomRow(roomId);
    if (!row) return null;
    const state = this.ensureRoom(roomId);
    const summary = this.buildRoomSummary(row);

    return {
      ...summary,
      seats: state.seats.map((s) => ({
        seatIndex: s.seatIndex,
        user: s.user,
        socketId: s.socketId,
        isMuted: s.isMuted,
        isSpeaking: s.isSpeaking,
        isLocked: s.isLocked,
      })),
      raisedHands: Array.from(state.raisedHands.values()),
      listeners: Array.from(state.participants.values()).map((p) => ({
        socketId: p.socketId,
        user: p.user,
        seatIndex: p.seatIndex,
        joinedAt: p.joinedAt,
      })),
      messages: this.getRecentMessages(roomId, 40),
    };
  }
}

module.exports = new RoomManager();
