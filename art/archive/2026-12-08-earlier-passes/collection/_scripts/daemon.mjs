import { connect } from './mcp.mjs';
import http from 'node:http';
const c = await connect();
http.createServer((rq, rs) => { let b = ''; rq.on('data', d => b += d); rq.on('end', async () => {
  try { const { name, args } = JSON.parse(b); const r = await c.call(name, args || {}); rs.end(JSON.stringify(r)); }
  catch (e) { rs.statusCode = 500; rs.end(JSON.stringify({ error: String(e) })); } }); }).listen(9950, '127.0.0.1');
console.log('daemon up');
