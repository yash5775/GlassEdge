// Draws the windows of art.html into art/ once, as sharp pictures.
import { spawn } from 'node:child_process';
import { mkdtempSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';
const here = dirname(fileURLToPath(import.meta.url)), p = mkdtempSync(join(tmpdir(), 'art-')), wait = ms => new Promise(r => setTimeout(r, ms));
const me = spawn('/Applications/Google Chrome.app/Contents/MacOS/Google Chrome', ['--headless=new', '--remote-debugging-port=0', `--user-data-dir=${p}`, '--no-first-run', '--hide-scrollbars', '--allow-file-access-from-files', '--force-color-profile=srgb', 'about:blank'], { stdio: ['ignore', 'ignore', 'pipe'] });
const url = await new Promise(y => { let s = ''; me.stderr.on('data', d => { s += d; const m = s.match(/ws:\/\/\S+/); if (m) y(m[0]); }); }), ws = new WebSocket(url); await new Promise(r => ws.onopen = r);
let id = 0; const w = new Map; ws.onmessage = e => { const m = JSON.parse(e.data); if (m.id) w.get(m.id)(m.result); };
const send = (method, params = {}, sessionId) => new Promise(y => { w.set(++id, y); ws.send(JSON.stringify({ id, method, params, sessionId })); });
const { targetId } = await send('Target.createTarget', { url: 'about:blank', newWindow: true }), { sessionId: s } = await send('Target.attachToTarget', { targetId, flatten: true });
await send('Emulation.setDeviceMetricsOverride', { width: 1600, height: 1060, deviceScaleFactor: 1.5, mobile: false }, s); await send('Page.navigate', { url: `file://${here}/art.html` }, s); await wait(1500);
await send('Runtime.evaluate', { expression: 'document.fonts.ready.then(()=>Promise.all([...document.images].map(i=>i.decode())))', awaitPromise: true }, s);
const { result } = await send('Runtime.evaluate', { expression: 'JSON.stringify([...document.querySelectorAll(".w")].map(e=>[e.id,e.offsetTop]))', returnByValue: true }, s);
for (const [name, y] of JSON.parse(result.value)) { const { data } = await send('Page.captureScreenshot', { format: 'webp', quality: 92, captureBeyondViewport: true, clip: { x: 0, y, width: 1600, height: 1040, scale: 1 } }, s); writeFileSync(join(here, 'art', name + '.webp'), Buffer.from(data, 'base64')); console.log(name); }
me.kill('SIGKILL'); await wait(300); rmSync(p, { recursive: true, force: true, maxRetries: 5, retryDelay: 100 }); process.exit();
