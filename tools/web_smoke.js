// Browser smoke test for the HTML5 bundle: serves it locally, drives headless Edge/Chrome over CDP,
// counts Lua/JS errors and saves screenshots. The Playgama bridge runs in its "mock" platform.
//
// Usage:
//   node tools/web_smoke.js <bundle_dir> <out_dir> [--size=960x540] [--secs=8] [--lang=en]
//        [--cfg=potato_war.cheats=1,potato_war.skip_onboarding=1]
//        [--steps="wait:6;shot:menu;click:480,300;key:Escape;drag:300,300,200,350;hide;wait:1;show;js:window._isEngineLoopPaused"]
//
// Steps: down:<x>,<y> | move:<x>,<y> | up:<x>,<y> (a press held across other steps)
//        pause | resume (the portal's own pause_state_changed, through the bridge)
//        state[:<label>] (match numbers, debug builds with --cfg=potato_war.probe=1) | messages
//        (every platform message the bridge passed to the portal adapter, in order)
//        wait:<s> | shot:<name> | click:<x>,<y> | drag:<x1>,<y1>,<x2>,<y2> | key:<Key> (Escape, Space, ArrowLeft, F10...)
//        hold:<Key>,<s> | hide | show (simulated tab visibility change) | js:<expression> (prints the result)
//        adsim:<mode>[,<ms>] replays a real portal's rewarded-ad lifecycle through the Playgama bridge
//          (its events, pause_state_changed included), instead of the local mock's instant "failed":
//          ok   opened, then after <ms> rewarded + closed in one go (most portals)
//          late opened, rewarded after <ms>, closed 1.5 s later (the reward arrives under the ad)
//          skip opened, closed after <ms> without a reward (closed too early)
//          fail failed after 0.2 s; also reports a non-mock platform id, so the SDK's
//               "mock: auto-complete" shortcut cannot hide the failure
//          off  back to the bridge's own behaviour
//          The same modes drive interstitials (closed after <ms>; fail = failed). The game's 120 s
//          cooldown can be lifted in debug builds with --cfg=potato_war.ad_cooldown=0
// Exit code is 1 when Lua/JS errors were seen, so it can gate a build.
const fs = require('fs');
const path = require('path');
const http = require('http');
const { spawn } = require('child_process');

const [, , BUNDLE, OUT, ...rest] = process.argv;
if (!BUNDLE || !OUT) {
  console.error('usage: node tools/web_smoke.js <bundle_dir> <out_dir> [--size=WxH] [--steps=...]');
  process.exit(2);
}
const opt = { size: '960x540', secs: '8', lang: '', steps: '', cfg: '' };
for (const a of rest) {
  const m = a.match(/^--(\w+)=(.*)$/);
  if (m) opt[m[1]] = m[2];
}
const [VW, VH] = opt.size.split('x').map(Number);
const PORT = 8760 + Math.floor(Math.random() * 400);
const DBG_PORT = 9360 + Math.floor(Math.random() * 400);
const BROWSER = [
  'C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe',
  'C:/Program Files/Google/Chrome/Application/chrome.exe',
  '/usr/bin/google-chrome',
  '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',
].find(p => fs.existsSync(p));

if (!BROWSER) { console.error('No Edge/Chrome found'); process.exit(1); }
fs.mkdirSync(OUT, { recursive: true });

function patchedIndex() {
  let html = fs.readFileSync(path.join(BUNDLE, 'index.html'), 'utf8');
  const args = [];
  if (opt.lang) args.push(`--config=potato_war.lang=${opt.lang}`);
  if (opt.cfg) for (const kv of opt.cfg.split(',')) args.push(`--config=${kv}`);
  if (args.length) {
    const re = /(<script id=["']engine-setup["'][^>]*>)/;
    if (!re.test(html)) console.error('WARN: engine-setup script tag not found, parameters not injected');
    html = html.replace(re, `$1\nCUSTOM_PARAMETERS["engine_arguments"] = ${JSON.stringify(args)};`);
  }
  // Records every platform message from the first one on (the `messages` step), at the platform
  // adapter's door: what really reaches the portal. The adapter appears while the bridge starts
  html = html.replace('</head>', `<script>(function(){ window._bridgeLog = [];
    var t = setInterval(function(){
      var p = window.bridge && window.bridge.platform && window.bridge.platform._platformBridge;
      if (!p || !p.sendMessage) return;
      clearInterval(t);
      var send = p.sendMessage;
      p.sendMessage = function(m) { window._bridgeLog.push(m); return send.apply(this, arguments); };
    }, 5); })();</script></head>`);
  return html;
}

const MIME = {
  '.html': 'text/html', '.js': 'application/javascript', '.wasm': 'application/wasm', '.css': 'text/css',
  '.png': 'image/png', '.json': 'application/json', '.ogg': 'audio/ogg',
};
const srv = http.createServer((req, res) => {
  const url = decodeURIComponent(req.url.split('?')[0]);
  if (url === '/' || url === '/index.html') {
    res.writeHead(200, { 'Content-Type': 'text/html' });
    res.end(patchedIndex());
    return;
  }
  const root = path.resolve(BUNDLE);
  const fp = path.resolve(path.join(root, url));
  if (fp.startsWith(root)) {
    if (fs.existsSync(fp) && fs.statSync(fp).isFile()) {
      res.writeHead(200, { 'Content-Type': MIME[path.extname(fp)] || 'application/octet-stream' });
      fs.createReadStream(fp).pipe(res);
      return;
    }
  }
  res.writeHead(404); res.end();
});

srv.listen(PORT, '127.0.0.1', async () => {
  const userData = path.join(OUT, '_prof_' + PORT);
  const proc = spawn(BROWSER, [
    '--headless=new', '--disable-gpu', '--use-angle=swiftshader', '--enable-unsafe-swiftshader',
    '--autoplay-policy=no-user-gesture-required', `--remote-debugging-port=${DBG_PORT}`,
    `--window-size=${VW},${VH}`, `--user-data-dir=${userData}`,
    '--no-first-run', '--no-default-browser-check',
    // the bridge's local platform reports navigator.language, which is what the game picks up
    ...(opt.lang ? [`--lang=${opt.lang}`, `--accept-lang=${opt.lang}`] : []),
    `http://127.0.0.1:${PORT}/`,
  ], { stdio: 'ignore' });

  const sleep = ms => new Promise(r => setTimeout(r, ms));
  let ws;
  for (let i = 0; i < 40; i++) {
    await sleep(250);
    try {
      const list = await (await fetch(`http://127.0.0.1:${DBG_PORT}/json`)).json();
      const page = list.find(t => t.type === 'page');
      if (page) { ws = new WebSocket(page.webSocketDebuggerUrl); break; }
    } catch {}
  }
  if (!ws) { proc.kill(); srv.close(); console.error('CDP connect failed'); process.exit(1); }

  let msgId = 0;
  let errors = 0;
  const cdp = (method, params = {}) => new Promise(res => {
    const id = ++msgId;
    const onMsg = ev => {
      const d = JSON.parse(ev.data);
      if (d.id === id) { ws.removeEventListener('message', onMsg); res(d.result); }
    };
    ws.addEventListener('message', onMsg);
    ws.send(JSON.stringify({ id, method, params }));
  });
  ws.addEventListener('message', ev => {
    const d = JSON.parse(ev.data);
    if (d.method === 'Runtime.consoleAPICalled') {
      const line = d.params.args.map(a => a.value !== undefined ? a.value : a.description).join(' ');
      if (/ERROR:SCRIPT|ERROR:GAMEOBJECT|ERROR:GUI|ERROR:ENGINE|stack traceback|attempt to (index|call|perform|compare|concatenate)/.test(line)) {
        errors++;
        console.log('[lua-err]', line.trim());
      } else if (process.env.SMOKE_VERBOSE) console.log('[console]', line.trim());
    } else if (d.method === 'Runtime.exceptionThrown') {
      errors++;
      const ex = d.params.exceptionDetails;
      console.error('[js-err]', ex.text, ex.exception && ex.exception.description);
    }
  });

  await new Promise(r => ws.addEventListener('open', r));
  await cdp('Runtime.enable');
  await cdp('Emulation.setDeviceMetricsOverride', { width: VW, height: VH, deviceScaleFactor: 1, mobile: false });

  const shot = async name => {
    const s = await cdp('Page.captureScreenshot', { format: 'png' });
    const p = path.join(OUT, `${name}_${VW}x${VH}.png`);
    fs.writeFileSync(p, Buffer.from(s.data, 'base64'));
    console.log('shot:', p);
  };
  const evalJs = async expr => {
    const r = await cdp('Runtime.evaluate', { expression: expr, returnByValue: true });
    return r && r.result ? r.result.value : undefined;
  };
  const mouse = (type, x, y) => cdp('Input.dispatchMouseEvent', { type, x, y, button: 'left', clickCount: 1 });
  const KEYS = {
    Escape: 27, Space: 32, ArrowLeft: 37, ArrowUp: 38, ArrowRight: 39, ArrowDown: 40, Enter: 13,
    F9: 120, F10: 121, KeyQ: 81, KeyA: 65, KeyD: 68, KeyW: 87, Digit1: 49, Digit2: 50, Backspace: 8,
  };
  const key = async (name, type) => {
    const code = KEYS[name] || name.toUpperCase().charCodeAt(0);
    await cdp('Input.dispatchKeyEvent', { type, key: name === 'Space' ? ' ' : name, code: name, windowsVirtualKeyCode: code, nativeVirtualKeyCode: code });
  };
  // Installed into the page by the adsim step (runs in the browser)
  const installAdSim = function (mode, ms) {
    var b = window.bridge || window.playgamaBridge;
    var pb = b && b.advertisement && b.advertisement._platformBridge;
    if (!pb) return 'no platform bridge';
    if (!pb._adsimOrig) pb._adsimOrig = { show: pb.showRewarded, inter: pb.showInterstitial };
    var setId = function (id) {
      try { Object.defineProperty(b.platform, 'id', { configurable: true, get: function () { return id; } }); } catch (e) {}
    };
    if (mode === 'off') {
      pb.showRewarded = pb._adsimOrig.show;
      pb.showInterstitial = pb._adsimOrig.inter;
      try { delete pb.isRewardedSupported; delete pb.isInterstitialSupported; delete pb.initialInterstitialDelay; delete pb.isMinimumDelayBetweenInterstitialEnabled; delete b.platform.id; } catch (e) {}
      return 'adsim off';
    }
    try { Object.defineProperty(pb, 'isRewardedSupported', { configurable: true, get: function () { return true; } }); } catch (e) {}
    try { Object.defineProperty(pb, 'isInterstitialSupported', { configurable: true, get: function () { return true; } }); } catch (e) {}
    // the bridge refuses an interstitial for a while after game_ready and after the last one
    try { Object.defineProperty(pb, 'initialInterstitialDelay', { configurable: true, get: function () { return 0; } }); } catch (e) {}
    try { Object.defineProperty(pb, 'isMinimumDelayBetweenInterstitialEnabled', { configurable: true, get: function () { return false; } }); } catch (e) {}
    if (mode === 'fail') setId('adsim');
    window._adsimLog = [];
    var log = function (m) { window._adsimLog.push(m); console.log('[adsim] ' + m); };
    pb.showRewarded = function (placement) {
      var s = this;
      log('show ' + placement + ' (' + mode + ')');
      if (mode === 'fail') { setTimeout(function () { log('failed'); s._setRewardedState('failed'); }, 200); return; }
      setTimeout(function () {
        log('opened'); s._setRewardedState('opened');
        setTimeout(function () {
          if (mode === 'skip') { log('closed (no reward)'); s._setRewardedState('closed'); return; }
          log('rewarded'); s._setRewardedState('rewarded');
          if (mode === 'late') setTimeout(function () { log('closed'); s._setRewardedState('closed'); }, 1500);
          else { log('closed'); s._setRewardedState('closed'); }
        }, ms);
      }, 300);
    };
    pb.showInterstitial = function (placement) {
      var s = this;
      log('show interstitial ' + placement + ' (' + mode + ')');
      if (mode === 'fail') { setTimeout(function () { log('failed'); s._setInterstitialState('failed'); }, 200); return; }
      setTimeout(function () {
        log('opened'); s._setInterstitialState('opened');
        setTimeout(function () { log('closed'); s._setInterstitialState('closed'); }, ms);
      }, 300);
    };
    return 'adsim ' + mode;
  };

  const setHidden = hidden => evalJs(`(function(){
    Object.defineProperty(document, 'hidden', { configurable: true, get: function(){ return ${hidden}; } });
    Object.defineProperty(document, 'visibilityState', { configurable: true, get: function(){ return '${hidden ? 'hidden' : 'visible'}'; } });
    document.dispatchEvent(new Event('visibilitychange'));
    return document.visibilityState;
  })()`);

  if (!opt.steps) {
    await sleep(Number(opt.secs) * 1000);
    await shot('boot');
  } else {
    for (const step of opt.steps.split(';').filter(Boolean)) {
      const idx = step.indexOf(':');
      const cmd = idx < 0 ? step : step.slice(0, idx);
      const arg = idx < 0 ? '' : step.slice(idx + 1);
      const n = arg.split(',').map(Number);
      if (cmd === 'wait') await sleep(n[0] * 1000);
      else if (cmd === 'shot') await shot(arg || 'step');
      else if (cmd === 'down') { await mouse('mouseMoved', n[0], n[1]); await mouse('mousePressed', n[0], n[1]); await sleep(150); }
      else if (cmd === 'move') { await mouse('mouseMoved', n[0], n[1]); await sleep(150); }
      else if (cmd === 'up') { await mouse('mouseReleased', n[0], n[1]); await sleep(150); }
      else if (cmd === 'click') {
        await mouse('mouseMoved', n[0], n[1]);
        await mouse('mousePressed', n[0], n[1]);
        await sleep(90);
        await mouse('mouseReleased', n[0], n[1]);
        await sleep(150);
      } else if (cmd === 'drag') {
        await mouse('mouseMoved', n[0], n[1]);
        await mouse('mousePressed', n[0], n[1]);
        for (let k = 1; k <= 10; k++) {
          await sleep(30);
          await mouse('mouseMoved', n[0] + (n[2] - n[0]) * k / 10, n[1] + (n[3] - n[1]) * k / 10);
        }
        await sleep(120);
        await mouse('mouseReleased', n[2], n[3]);
        await sleep(150);
      } else if (cmd === 'key') {
        await key(arg, 'keyDown'); await sleep(60); await key(arg, 'keyUp'); await sleep(120);
      } else if (cmd === 'hold') {
        const [k, secs] = arg.split(',');
        await key(k, 'keyDown'); await sleep(Number(secs) * 1000); await key(k, 'keyUp');
      } else if (cmd === 'hide') console.log('visibility:', await setHidden(true));
      else if (cmd === 'show') console.log('visibility:', await setHidden(false));
      else if (cmd === 'js') console.log(`js ${arg} =>`, JSON.stringify(await evalJs(arg)));
      else if (cmd === 'pause' || cmd === 'resume') console.log(cmd + ':', await evalJs(`(function(on){
        var b = window.bridge || window.playgamaBridge;
        var pb = b && b.advertisement && b.advertisement._platformBridge;
        if (!pb || !pb._setPauseState) return 'no platform bridge';
        pb._setPauseState(on);
        return 'bridge isPaused=' + b.platform.isPaused;
      })(${cmd === 'pause'})`));
      else if (cmd === 'state') console.log(`state ${arg} =>`, await evalJs('JSON.stringify(window._probe)'));
      else if (cmd === 'messages') console.log('messages =>', await evalJs('window._bridgeLog.join(" ")'));
      else if (cmd === 'adsim') {
        const [mode, ms] = arg.split(',');
        console.log(await evalJs(`(${installAdSim.toString()})(${JSON.stringify(mode || 'ok')}, ${Number(ms) || 1500})`));
      }
      else console.error('unknown step', step);
    }
  }
  console.log(`Lua/JS errors: ${errors}`);
  ws.close();
  proc.kill();
  srv.close();
  await sleep(300);
  try { fs.rmSync(userData, { recursive: true, force: true }); } catch {}
  process.exit(errors ? 1 : 0);
});
