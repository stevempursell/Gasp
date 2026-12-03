// usage: node call.mjs tool '{"json":"args"}'  or  import { call }
export async function call(name, args = {}) {
  const r = await fetch('http://127.0.0.1:9950', { method: 'POST', body: JSON.stringify({ name, args }) });
  const j = await r.json(); if (j.error) throw new Error(j.error); return j;
}
if ((process.argv[1] || '').endsWith('call.mjs')) { const r = await call(process.argv[2], JSON.parse(process.argv[3] || '{}'));
  for (const c of r.content || []) { if (c.type === 'text') console.log(c.text.slice(0, 4000)); else console.log('[', c.type, ']'); }
  if (process.argv[4] === 'sc') console.log(JSON.stringify(r.structuredContent).slice(0, 4000)); }
