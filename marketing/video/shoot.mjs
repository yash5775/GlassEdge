// Photographs the film with Chrome.
//   node shoot.mjs part <file.mp4> <scale> <first> <end>   the film from <first> to <end> seconds, 60 pictures a second
// PAGE is the page to photograph, if it is not film.html.
//   node shoot.mjs at <folder> <scale> <seconds>...        only these moments, as pictures
import { spawn } from 'node:child_process';
import { mkdtempSync, mkdirSync, writeFileSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';
const [mode, out, ...rest] = process.argv.slice(2), here = dirname(fileURLToPath(import.meta.url));
let jobs, scale, cameras = 1;
if (mode === 'at') { scale = +rest[0]; jobs = rest.slice(1).map(t => [`at-${(+t).toFixed(2)}`, +t]); cameras = Math.min(2, jobs.length); }
else { const [k, a, b] = rest.map(Number); scale = k; jobs = []; for (let i = Math.round(a * 60); i < Math.round(b * 60); i++) jobs.push([i, i / 60]); }
if (mode === 'at') mkdirSync(out, { recursive: true });
// Pictures go straight into the video, so they never fill the disk.
const film = mode === 'part' && spawn('ffmpeg', ['-v', 'error', '-y', '-f', 'image2pipe', '-c:v', 'mjpeg', '-framerate', '60', '-i', '-', '-vf', 'scale=out_color_matrix=bt709:out_range=tv:flags=accurate_rnd+full_chroma_int+full_chroma_inp+bicubic,format=yuv420p,setparams=range=tv:color_primaries=bt709:color_trc=bt709:colorspace=bt709', '-c:v', 'libx264', '-preset', 'medium', '-crf', process.env.CRF ?? '16', '-video_track_timescale', '15360', out], { stdio: ['pipe', 'inherit', 'inherit'] });
let profile, chrome, ws, opened = 0;
async function open() {
profile = mkdtempSync(join(tmpdir(), 'film-')); opened++;
const me = chrome = spawn('/Applications/Google Chrome.app/Contents/MacOS/Google Chrome', ['--headless=new', '--remote-debugging-port=0', `--user-data-dir=${profile}`, '--no-first-run', '--hide-scrollbars', '--allow-file-access-from-files', '--disable-accelerated-video-decode', '--force-color-profile=srgb', 'about:blank'], { stdio: ['ignore', 'ignore', 'pipe'] });
const url = await new Promise((yes, no) => { let s = ''; me.stderr.on('data', d => { s += d; const m = s.match(/ws:\/\/\S+/); if (m) { clearTimeout(late); yes(m[0]); } }); const late = setTimeout(() => no(new Error('Chrome did not start')), 15000); });
ws = new WebSocket(url); await new Promise(r => ws.onopen = r);
ws.onmessage = e => { const m = JSON.parse(e.data); if (m.id) { const [yes, no] = waiting.get(m.id); waiting.delete(m.id); m.error ? no(new Error(m.error.message)) : yes(m.result); } else if (m.method === 'Runtime.exceptionThrown') errors.push(m.params.exceptionDetails.exception?.description ?? m.params.exceptionDetails.text); };
ws.onclose = async () => { await new Promise(r => setTimeout(r, 200)); for (const [, no] of waiting.values()) no(new Error(`Chrome closed (${me.exitCode ?? me.signalCode})`)); waiting.clear(); };
}
let id = 0; const waiting = new Map(), errors = [];
const send = (method, params = {}, sessionId) => new Promise((yes, no) => { if (ws.readyState !== 1) return no(new Error('Chrome closed')); waiting.set(++id, [yes, no]); ws.send(JSON.stringify({ id, method, params, sessionId })); });
async function shut() {
  const me = chrome, folder = profile; ws.onclose = null; ws.close(); me.kill('SIGKILL');
  for (let i = 0; i < 30 && me.exitCode === null && me.signalCode === null; i++) await new Promise(r => setTimeout(r, 100));
  rmSync(folder, { recursive: true, force: true, maxRetries: 5, retryDelay: 100 });
}
const gone = /Chrome closed|did not start|Session with given id|Target closed|Not attached/i;
let missed = 0, next = 0, failed = false; const start = Date.now();
// Something else on the Mac may close Chrome. Then a new one goes on with the picture that was not taken.
async function camera() {
  const { targetId } = await send('Target.createTarget', { url: 'about:blank', newWindow: true });
  const { sessionId: s } = await send('Target.attachToTarget', { targetId, flatten: true });
  await send('Page.enable', {}, s); await send('Runtime.enable', {}, s);
  await send('Emulation.setDeviceMetricsOverride', { width: 1920, height: 1080, deviceScaleFactor: scale, mobile: false }, s);
  await send('Page.navigate', { url: `file://${here}/${process.env.PAGE ?? 'film.html?film'}` }, s);
  for (let i = 0; ; i++) { const r = await send('Runtime.evaluate', { expression: 'typeof ready==="object"&&ready.then(()=>1)', awaitPromise: true, returnByValue: true }, s).catch(() => 0); if (r?.result?.value === 1) break; if (i > 100) throw new Error('The page did not load: ' + errors[0]); await new Promise(r => setTimeout(r, 100)); }
  while (next < jobs.length && !failed) {
    const now = next++, [name, t] = jobs[now];
    try {
    const r = await send('Runtime.evaluate', { expression: `photograph(${t}).then(()=>new Promise(r=>requestAnimationFrame(()=>r(1))))`, awaitPromise: true }, s);
    if (r.exceptionDetails) { failed = true; throw new Error(r.exceptionDetails.exception?.description); }
    let data;
    for (let i = 0; !data; i++) try { data = (await send('Page.captureScreenshot', { format: 'jpeg', quality: 96, optimizeForSpeed: true }, s)).data; } catch (e) { if (i > 20) throw e; missed++; await new Promise(r => setTimeout(r, 150)); }
    const picture = Buffer.from(data, 'base64');
    if (!film) writeFileSync(join(out, name + '.jpg'), picture);
    else if (!film.stdin.write(picture)) await new Promise(r => film.stdin.once('drain', r));
    } catch (e) { if (cameras === 1 && gone.test(e.message)) next = now; throw e; }
  }
}
const go = async () => { for (;;) try { await open(); return await Promise.all(Array.from({ length: cameras }, camera)); } catch (e) { if (cameras > 1 || !gone.test(e.message) || opened > 40) throw e; console.log(`${e.message} at picture ${next}, going on`); await shut(); } };
try { await go(); if (film) { film.stdin.end(); if (await new Promise(r => film.on('exit', r))) throw new Error('ffmpeg failed'); } console.log(`${jobs.length} pictures in ${((Date.now() - start) / 1000).toFixed(1)} s, asked again ${missed} times`); }
catch (e) { console.log('Failed:', e.message); process.exitCode = 1; film?.kill?.(); }
if (errors.length) console.log(errors.slice(0, 3).join('\n'));
await shut();
process.exit();
