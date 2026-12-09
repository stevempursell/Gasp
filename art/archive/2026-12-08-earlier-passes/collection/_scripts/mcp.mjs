// Minimal MCP stdio client for the aseprite-ai-artist server.
import { spawn } from 'node:child_process';
import { ARTIST } from './paths.mjs';
export async function connect() {
  const cp = spawn(ARTIST ? 'node' : 'npx', ARTIST ? [ARTIST + '/dist/cli.js', 'serve'] : ['-y', '@pebbly/aseprite-ai-artist', 'serve'], { shell: !ARTIST, 
    env: { ...process.env, ASEPRITE_AI_PLUGIN_PORT: '9931', ASEPRITE_AI_CONTROL_PORT: '9932', ASEPRITE_AI_PROMPTS: '0' },
    stdio: ['pipe', 'pipe', 'pipe'] });
  let buf = ''; const pend = new Map(); let id = 0;
  cp.stdout.on('data', d => { buf += d; let i; while ((i = buf.indexOf('\n')) >= 0) { const line = buf.slice(0, i); buf = buf.slice(i + 1);
    if (!line.trim()) continue; let m; try { m = JSON.parse(line); } catch { continue; }
    if (m.id != null && pend.has(m.id)) { pend.get(m.id)(m); pend.delete(m.id); } } });
  cp.stderr.on('data', d => { if (process.env.MCPDEBUG) process.stderr.write(d); });
  const req = (method, params) => new Promise(r => { const i = ++id; pend.set(i, r); cp.stdin.write(JSON.stringify({ jsonrpc: '2.0', id: i, method, params }) + '\n'); });
  await req('initialize', { protocolVersion: '2025-06-18', capabilities: {}, clientInfo: { name: 'artc', version: '1' } });
  cp.stdin.write(JSON.stringify({ jsonrpc: '2.0', method: 'notifications/initialized' }) + '\n');
  const call = async (name, args = {}) => { const m = await req('tools/call', { name, arguments: args }); if (m.error) throw new Error(name + ': ' + JSON.stringify(m.error)); return m.result; };
  return { req, call, close: () => cp.kill() };
}
