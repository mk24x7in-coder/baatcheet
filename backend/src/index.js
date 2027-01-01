'use strict';

const config = require('./config');
const { createServer } = require('./app');

const { server } = createServer();

server.listen(config.port, '0.0.0.0', () => {
  console.log(`BaatCheet backend listening on http://0.0.0.0:${config.port}`);
  console.log(`Socket.IO + WebRTC signaling ready | DB: ${config.dbPath}`);
});
