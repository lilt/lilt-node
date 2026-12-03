// Starts a Prism mock server from spec/openapi-bundled.yaml unless one is already
// listening (CI starts it as a separate step). Prism validates every request against
// the spec and enforces the security scheme, so a wrong path, parameter, body or
// missing credential makes the SDK call fail.
const net = require('net');
const path = require('path');
const { spawn } = require('child_process');

const PORT = Number(process.env.PRISM_PORT || 4010);
const SPEC = path.join(__dirname, '..', 'spec', 'openapi-bundled.yaml');
const PRISM = '@stoplight/prism-cli@5.14.2';

function isListening() {
  return new Promise((resolve) => {
    const socket = net.connect(PORT, '127.0.0.1');
    socket.once('connect', () => { socket.destroy(); resolve(true); });
    socket.once('error', () => resolve(false));
  });
}

let child = null;

exports.mochaHooks = {
  async beforeAll() {
    this.timeout(180000);
    if (await isListening()) return;
    child = spawn('npx', ['--yes', PRISM, 'mock', SPEC, '-p', String(PORT)], { stdio: 'ignore' });
    const deadline = Date.now() + 170000;
    while (Date.now() < deadline) {
      if (await isListening()) return;
      await new Promise((r) => setTimeout(r, 500));
    }
    throw new Error('Prism mock server did not start on port ' + PORT);
  },
  afterAll() {
    if (child) child.kill();
  }
};
