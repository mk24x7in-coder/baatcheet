'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const { io: ioClient } = require('socket.io-client');
const { createServer } = require('../src/app');

function waitForEvent(socket, event, timeoutMs = 4000) {
  return new Promise((resolve, reject) => {
    const timer = setTimeout(() => reject(new Error(`Timeout waiting for ${event}`)), timeoutMs);
    socket.once(event, (data) => {
      clearTimeout(timer);
      resolve(data);
    });
  });
}

function emitAck(socket, event, payload) {
  return new Promise((resolve, reject) => {
    const timer = setTimeout(() => reject(new Error(`Ack timeout for ${event}`)), 4000);
    socket.emit(event, payload, (res) => {
      clearTimeout(timer);
      resolve(res);
    });
  });
}

test('BaatCheet end-to-end REST API + Socket.IO Voice Room + WebRTC signaling', async () => {
  const { server, io } = createServer({ dbPath: ':memory:', seed: true });
  await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
  const port = server.address().port;
  const baseUrl = `http://127.0.0.1:${port}`;

  const api = async (path, { method = 'GET', token, body } = {}) => {
    const headers = { 'Content-Type': 'application/json' };
    if (token) headers.Authorization = `Bearer ${token}`;
    const res = await fetch(`${baseUrl}${path}`, {
      method,
      headers,
      body: body ? JSON.stringify(body) : undefined,
    });
    const data = await res.json();
    return { status: res.status, data };
  };

  let hostSocket;
  let listenerSocket;

  try {
    // 1. Health & meta
    const health = await api('/api/health');
    assert.equal(health.status, 200);
    assert.equal(health.data.status, 'ok');
    assert.ok(Array.isArray(health.data.iceServers));

    // 2. Register two fresh users
    const hostReg = await api('/api/auth/register', {
      method: 'POST',
      body: { username: 'host_kavi', displayName: 'Kavi Host', password: 'password123', language: 'hi' },
    });
    assert.equal(hostReg.status, 201);
    const hostToken = hostReg.data.token;
    const hostUser = hostReg.data.user;
    assert.equal(hostUser.coins, 500);

    const listenerReg = await api('/api/auth/register', {
      method: 'POST',
      body: { username: 'dost_rahul', displayName: 'Rahul Dost', password: 'password123', language: 'hi' },
    });
    assert.equal(listenerReg.status, 201);
    const listenerToken = listenerReg.data.token;
    const listenerUser = listenerReg.data.user;

    // 3. Social Feed: create post, filter, like, share, comment
    const createdPost = await api('/api/posts', {
      method: 'POST',
      token: hostToken,
      body: { content: 'Dosti ka matlab sirf saath chalna nahi hota ✨', topic: 'Dosti', language: 'hi', themeKey: 'saffron' },
    });
    assert.equal(createdPost.status, 201);
    const postId = createdPost.data.post.id;

    const liked = await api(`/api/posts/${postId}/like`, { method: 'POST', token: listenerToken });
    assert.equal(liked.data.isLiked, true);
    assert.equal(liked.data.likesCount, 1);

    const shared = await api(`/api/posts/${postId}/share`, { method: 'POST' });
    assert.equal(shared.data.sharesCount, 1);

    const commented = await api(`/api/posts/${postId}/comments`, {
      method: 'POST',
      token: listenerToken,
      body: { body: 'Bilkul sahi kaha bhai!' },
    });
    assert.equal(commented.status, 201);
    assert.equal(commented.data.commentsCount, 1);

    // 4. Follow toggle
    const follow = await api(`/api/users/${hostUser.id}/follow`, { method: 'POST', token: listenerToken });
    assert.equal(follow.data.isFollowing, true);
    assert.equal(follow.data.followersCount, 1);

    // 5. Daily bonus claim (+100 coins) & double-claim rejection
    const daily = await api('/api/wallet/claim-daily', { method: 'POST', token: listenerToken });
    assert.equal(daily.status, 200);
    assert.equal(daily.data.coins, 600);
    const dailyAgain = await api('/api/wallet/claim-daily', { method: 'POST', token: listenerToken });
    assert.equal(dailyAgain.status, 409);

    // 6. Create Voice Chat Room
    const createdRoom = await api('/api/rooms', {
      method: 'POST',
      token: hostToken,
      body: { title: 'Test Shayari Adda', description: 'Live WebRTC voice test', topic: 'Shayari', language: 'hi', themeKey: 'midnight' },
    });
    assert.equal(createdRoom.status, 201);
    const roomId = createdRoom.data.room.id;

    // 7. Connect Socket.IO clients for Host & Listener
    hostSocket = ioClient(baseUrl, { auth: { token: hostToken }, transports: ['websocket'] });
    listenerSocket = ioClient(baseUrl, { auth: { token: listenerToken }, transports: ['websocket'] });
    await Promise.all([waitForEvent(hostSocket, 'connect'), waitForEvent(listenerSocket, 'connect')]);

    // Host joins -> automatically gets Seat 0
    const hostJoin = await emitAck(hostSocket, 'room:join', { roomId });
    assert.equal(hostJoin.ok, true);
    assert.equal(hostJoin.room.seats[0].user.id, hostUser.id);

    // Listener joins -> sees host as peer for WebRTC
    const peerJoinedPromise = waitForEvent(hostSocket, 'webrtc:peer-joined');
    const listenerJoin = await emitAck(listenerSocket, 'room:join', { roomId });
    assert.equal(listenerJoin.ok, true);
    assert.equal(listenerJoin.peers.length, 1);
    assert.equal(listenerJoin.peers[0].socketId, hostSocket.id);
    const peerJoined = await peerJoinedPromise;
    assert.equal(peerJoined.socketId, listenerSocket.id);

    // 8. Raise hand & host approve onto speaker seat
    const raiseAck = await emitAck(listenerSocket, 'seat:request', { roomId });
    assert.equal(raiseAck.ok, true);
    const approvedEventPromise = waitForEvent(listenerSocket, 'seat:approved');
    const approveAck = await emitAck(hostSocket, 'seat:approve', { roomId, userId: listenerUser.id });
    assert.equal(approveAck.ok, true);
    const approvedEvent = await approvedEventPromise;
    assert.equal(approvedEvent.seatIndex, 1);

    // 9. Lock seat 2 as host; listener cannot take locked seat
    const lockAck = await emitAck(hostSocket, 'seat:lock', { roomId, seatIndex: 2 });
    assert.equal(lockAck.isLocked, true);
    const takeLocked = await emitAck(listenerSocket, 'seat:take', { roomId, seatIndex: 2 });
    assert.ok(takeLocked.error);

    // 10. Host force-mutes listener on seat 1
    const forcedPromise = waitForEvent(listenerSocket, 'mic:forced');
    const muteAck = await emitAck(hostSocket, 'mic:toggle', { roomId, userId: listenerUser.id, isMuted: true });
    assert.equal(muteAck.isMuted, true);
    const forced = await forcedPromise;
    assert.equal(forced.isMuted, true);

    // 11. WebRTC Offer / Answer / ICE relay
    const offerPromise = waitForEvent(hostSocket, 'webrtc:offer');
    listenerSocket.emit('webrtc:offer', { targetSocketId: hostSocket.id, sdp: { type: 'offer', sdp: 'fake-offer' }, roomId });
    const receivedOffer = await offerPromise;
    assert.equal(receivedOffer.fromSocketId, listenerSocket.id);
    assert.equal(receivedOffer.sdp.sdp, 'fake-offer');

    const answerPromise = waitForEvent(listenerSocket, 'webrtc:answer');
    hostSocket.emit('webrtc:answer', { targetSocketId: listenerSocket.id, sdp: { type: 'answer', sdp: 'fake-answer' }, roomId });
    const receivedAnswer = await answerPromise;
    assert.equal(receivedAnswer.fromSocketId, hostSocket.id);

    const icePromise = waitForEvent(hostSocket, 'webrtc:ice-candidate');
    listenerSocket.emit('webrtc:ice-candidate', { targetSocketId: hostSocket.id, candidate: { candidate: 'candidate:1' }, roomId });
    const receivedIce = await icePromise;
    assert.equal(receivedIce.candidate.candidate, 'candidate:1');

    // 12. Live chat + in-room gift coin transfer & broadcast
    const chatPromise = waitForEvent(hostSocket, 'chat:message');
    const chatAck = await emitAck(listenerSocket, 'chat:message', { roomId, body: 'Namaste sabko! 🎤' });
    assert.equal(chatAck.ok, true);
    const chatMsg = await chatPromise;
    assert.equal(chatMsg.body, 'Namaste sabko! 🎤');

    const giftBroadcastPromise = waitForEvent(hostSocket, 'gift:received');
    const giftRes = await api('/api/wallet/gifts/send', {
      method: 'POST',
      token: listenerToken,
      body: { giftId: 'gift_chai', receiverId: hostUser.id, roomId, quantity: 2 },
    });
    assert.equal(giftRes.status, 201);
    assert.equal(giftRes.data.coins, 560); // 600 - (20 * 2)
    const giftEvent = await giftBroadcastPromise;
    assert.equal(giftEvent.totalCoins, 40);
    assert.equal(giftEvent.gift.name, 'Cutting Chai');

    const hostMe = await api('/api/auth/me', { token: hostToken });
    assert.equal(hostMe.data.user.coins, 540); // 500 + 40

    // 13. Emoji reaction broadcast
    const reactionPromise = waitForEvent(hostSocket, 'room:reaction');
    listenerSocket.emit('room:reaction', { roomId, emoji: '🔥' });
    const reaction = await reactionPromise;
    assert.equal(reaction.emoji, '🔥');
  } finally {
    hostSocket?.disconnect();
    listenerSocket?.disconnect();
    await new Promise((resolve) => io.close(resolve));
    await new Promise((resolve) => server.close(resolve));
  }
});
