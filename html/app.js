/* DPS Studio panel. Same shell as DPS Fleet: a bar, a tab row, a list whose selected row
   opens its actions. The Lua client owns the game side; this file renders and routes keys.
   Nothing here polls: every refresh follows a user action or a message from the client.
   No-focus overlays (#keys, #prompt, #card) are drawn for every player, panel or not. */
(function () {
  'use strict';
  const RES = (typeof GetParentResourceName === 'function') ? GetParentResourceName() : 'dps-studio';
  const $ = (s) => document.querySelector(s);
  const app = $('#app'), bar = $('#bar'), list = $('#list'), q = $('#q'), hint = $('#hint'), head = $('#head'),
        chips = $('#chips'), banner = $('#banner'), modal = $('#modal'), stage = $('#stage');

  const TABS = ['rooms', 'place', 'shells', 'inspect', 'spots', 'doors', 'portals', 'voices', 'history'];   // DPS 2026-11-12: Portals tab
  const HINTS = {
    rooms: '<kbd>↑↓</kbd> move &nbsp;<kbd>Enter</kbd> open &nbsp;<kbd>N</kbd> new room at my spot &nbsp;<kbd>1-9</kbd> tabs &nbsp;<kbd>Tab</kbd> buttons &nbsp;<kbd>Esc</kbd> close',
    place: '<kbd>↑↓</kbd> move &nbsp;<kbd>Enter</kbd> place or move &nbsp;<kbd>M</kbd> point and click &nbsp;<kbd>L</kbd> list of pieces &nbsp;<kbd>Delete</kbd> remove · type to search',
    shells: '<kbd>↑↓</kbd> next shell &nbsp;<kbd>← →</kbd> or drag to turn &nbsp;<kbd>Page Up / Down</kbd> tilt &nbsp;wheel zoom &nbsp;<kbd>Enter</kbd> walk inside',
    inspect: 'Hold <kbd>Middle mouse</kbd> anywhere to inspect. The last 30 are kept here.',
    spots: '<kbd>Page Up</kbd> marks a spot &nbsp;<kbd>F3</kbd> captures coords &nbsp;<kbd>Enter</kbd> open · type to search',
    doors: '<kbd>↑↓</kbd> move &nbsp;<kbd>Enter</kbd> open or save &nbsp;<kbd>1-9</kbd> tabs · type to search',
    portals: 'A portal joins two places. Make one side, go to the other place, then add the other side here.',
    voices: '<kbd>↑↓</kbd> move &nbsp;<kbd>Enter</kbd> play · type to search',
    history: '<kbd>↑↓</kbd> move &nbsp;<kbd>Enter</kbd> open · every change can be put back',
  };
  const PH = { rooms: 'Search rooms…', place: 'Search everything: couch, arcade, trash can…', shells: 'Search everything: arcade, couch, office…', inspect: 'Search scans…', spots: 'Search spots…', doors: 'Search doors: name, job, room…', portals: 'Search portals…', voices: 'Search voices: older, greeting…', history: 'Search history…' };

  const S = { tab: 'rooms', boot: null, rooms: [], voices: { lines: [], chat: [], placed: [] }, spots: [], portals: [], hist: [], scans: [], here: null, pick: null,
              items: [], sel: -1, open: false, chip: { place: 'all', lib: 'all', shells: 'all', spots: 'all', voices: 'kept' }, q: {}, kind: 'all', found: null, allUses: false, shellTimer: null, shown: false, pv: null,
              src: 'decorate', lib: null, bad: new Set(), more: 0, pieces: [], thumbs: {}, hidden: {}, showHidden: false, cars: null, shellPics: null,
              shellSrc: 'shells', ipls: null, iplStyle: {}, styling: null, doors: [], pickers: null, acc: {} };
  const iplLabel = (exp) => { if (/^at:/.test(exp || '')) return 'a place in the world (' + exp.slice(3) + ')'; const e = (S.ipls || []).find((x) => x.export === exp); return e ? e.label : exp; };
  const obj = (v) => (v && typeof v === 'object' && !Array.isArray(v)) ? v : {};   // an empty Lua table arrives as []
  const styleOf = (exp) => S.iplStyle[exp] || (S.iplStyle[exp] = { preset: 'default', choice: {}, on: {} });
  const PRESET = { default: 'As the game has it', full: 'Full, everything on', empty: 'Empty', custom: 'Pick each part' };
  const LIB_CAP = 300;
  // Practical props only (December 2026). Parts of map interiors, and what nothing can name, are left out; proc_ models are ground cover the game scatters itself, and
  // loading one as a single object took the game down.
  const LIB_OFF_NAME = /^proc_/i;
  // Plants and garden: wild growth (grass, bushes, hedges, ivy, trees, cactus, wild flowers) is
  // left out; pot plants, planters, cut flowers, Christmas trees and garden tools stay.
  const LIB_WILD = /grass|bush|hedge|ivy|tree|palm|cactus|fern|veg_|wheat|coral|scrub|clover|cane|shrub|plantation|snow_|plant_group|plant_flower|flowerweed|giantflower|garden_a|gardens_a|leafy|terrain|_det_/i;
  const LIB_WILD_KEEP = /xmas|trimmer|rake|acc_plant|plantpot|potplant|potted|planter|plant_palm|palmplant|int_plant|plant_int|palmstairs/i;
  const libOff = (gkey, m, uses) => gkey === 'mappieces' || (gkey === 'other' && (!uses.length || PW.part(m))) || LIB_OFF_NAME.test(m) || (gkey === 'plants' && LIB_WILD.test(m) && !LIB_WILD_KEEP.test(m));

  const esc = (s) => String(s == null ? '' : s).replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
  const store = (k, d) => { try { const v = localStorage.getItem(k); return v ? JSON.parse(v) : d; } catch (e) { return d; } };
  const keep = (k, v) => { try { localStorage.setItem(k, JSON.stringify(v)); } catch (e) {} };
  const f2 = (n) => Number(n || 0).toFixed(2);
  const send = (name, body) => fetch(`https://${RES}/${name}`, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(body || {}) });
  // Every step of the panel goes to the server log (dps_core). Never what was typed.
  function log(text, level) { send('log', { text: String(text).slice(0, 280), level }).catch(() => {}); }
  // These answer at once. Five seconds of nothing means something is stuck.
  const QUICK = new Set(['roomNew', 'tab', 'rooms', 'boot', 'doorPickers', 'placeWalk', 'iplVisit', 'walk', 'roomGo', 'roomDoor', 'decorate']);
  function post(name, body) {
    const slow = QUICK.has(name) && setTimeout(() => {
      log(`${name}: no answer after 5 seconds`, 'warn');
      toast('The game has not answered yet. It is in the log.', true, true);
    }, 5000);
    return send(name, body).then((r) => r.json()).catch(() => ({ ok: false, err: 'No answer from the game' })).then((r) => {
      clearTimeout(slow);
      if (r && r.ok === false && r.err) log(`${name} refused: ${r.err}`, 'warn');
      return r;
    });
  }
  // an error in this page used to be invisible
  const broke = (what) => { log(`screen error: ${what}`, 'error'); toast('Something broke on this screen. It is in the log.', true, true); };
  window.addEventListener('error', (e) => { if (e.message) broke(`${e.message} (line ${e.lineno})`); });
  window.addEventListener('unhandledrejection', (e) => broke((e.reason && (e.reason.stack || e.reason.message)) || e.reason));
  let tt;
  function toast(text, bad, stay) { const t = $('#toast'); t.textContent = text; t.classList.toggle('bad', !!bad); t.classList.add('on'); clearTimeout(tt); if (!stay) tt = setTimeout(() => t.classList.remove('on'), bad ? 6000 : 2400); }
  function copy(text) {
    const ta = document.createElement('textarea'); ta.value = text; ta.setAttribute('readonly', ''); ta.style.cssText = 'position:fixed;opacity:0';
    document.body.appendChild(ta); ta.select();
    let ok = false; try { ok = document.execCommand('copy'); } catch (e) { ok = false; }
    document.body.removeChild(ta);
    toast(ok ? 'Copied: ' + text : 'Could not copy', !ok);
  }
  function result(r, okText) { if (r && r.ok) { if (okText) toast(okText); return true; } toast((r && r.err) || 'That did not work', true); return false; }

  /* ---------- forms (no prompt(): the game view has none) ---------- */
  // check(values) may answer with a reason: the form then stays, with what was typed and the reason
  function ask(title, text, fields, okLabel, check) {
    log(`form open: ${title}`);
    return new Promise((resolve) => {
      modal.innerHTML = `<form class="form" autocomplete="off"><h4>${esc(title)}</h4>${text ? `<p>${esc(text)}</p>` : ''}
        ${fields.map((f, i) => `<label>${esc(f.label)}<input type="text" id="f${i}" maxlength="${f.max || 40}" value="${esc(f.value || '')}" placeholder="${esc(f.ph || '')}"></label>`).join('')}
        <div class="err" id="ferr"></div><div class="row2"><button type="button" class="btn" id="fno">Cancel</button><button type="submit" class="btn pri">${esc(okLabel || 'Save')}</button></div></form>`;
      modal.hidden = false;
      const first = modal.querySelector('input'); if (first) { first.focus(); first.select(); }
      let over = false, asking = false;
      const done = (v) => { over = true; log(`form ${v ? 'sent' : 'cancelled'}: ${title}`); modal.hidden = true; modal.innerHTML = ''; list.focus(); resolve(v); };
      modal.querySelector('#fno').onclick = () => done(null);
      modal.querySelector('form').onsubmit = async (e) => {
        e.preventDefault();
        if (asking) return;
        const vals = fields.map((f, i) => modal.querySelector('#f' + i).value.trim());
        const bad = fields.findIndex((f, i) => f.required !== false && !vals[i]);
        if (bad >= 0) { modal.querySelector('#ferr').textContent = fields[bad].label + ' is needed'; return; }
        if (check) {
          asking = true;
          const why = await check(vals, () => over);
          asking = false;
          if (over) return;
          if (why) { modal.querySelector('#ferr').textContent = why; return; }
        }
        done(vals);
      };
    });
  }
  function confirmBox(title, text, okLabel) {
    return new Promise((resolve) => {
      modal.innerHTML = `<div class="form"><h4>${esc(title)}</h4><p>${esc(text)}</p><div class="row2"><button class="btn" id="fno">Cancel</button><button class="btn pri" id="fyes">${esc(okLabel)}</button></div></div>`;
      modal.hidden = false;
      const done = (v) => { modal.hidden = true; modal.innerHTML = ''; list.focus(); resolve(v); };
      modal.querySelector('#fno').onclick = () => done(false);
      modal.querySelector('#fyes').onclick = () => done(true);
      modal.querySelector('#fyes').focus();
    });
  }

  /* ---------- data per tab ---------- */
  const words = (s) => String(s || '').toLowerCase();
  const words_ = (s) => words(s).split(/\s+/).filter(Boolean);
  const match = (hay) => { const t = words(q.value).split(/\s+/).filter(Boolean); const h = words(hay); return t.every((w) => h.includes(w)); };
  const roomByName = (n) => S.rooms.find((r) => r.name === n);

  function shellWords(m) {
    const x = S.boot && S.boot.meta && S.boot.meta[m];
    return x ? `${m} ${x.pack} ${x.use} ${x.type} ${x.furnished ? 'furnished' : 'empty'} ${x.note}` : m;
  }

  /* ---------- one search over props, interiors and shells ---------- */
  const PW = window.PropWords;
  const asking = () => (S.tab === 'place' ? S.src !== 'pieces' : S.tab === 'shells') && q.value.trim().length > 0;
  const kindOf = (it) => (it.ipl ? 'ipls' : it.object ? 'props' : 'shells');
  // the tab whose row, details and buttons an item uses
  const tabOf = (it) => (S.tab !== 'place' && S.tab !== 'shells' ? S.tab : it && it.object ? 'place' : 'shells');
  const iplRow = (e) => ({ ipl: true, export: e.export, label: e.label, group: e.group, groups: e.groups, model: e.export, mode: e.mode || 'walk', plain: !!e.plain, about: e.about || '', pic: e.pic });
  const libRow = (it) => ({ object: it.m, label: it.label, cat: it.cat, gkey: it.uses[0], src: it.src, lib: true, hid: S.hidden[it.m] });
  const libItems = () => (S.lib ? S.lib.all.filter((it) => !S.bad.has(it.m) && !!S.hidden[it.m] === S.showHidden) : []);
  function hereUses() {
    const r = S.here && roomByName(S.here); if (!r) return [];
    const e = r.kind === 'ipl' && (S.ipls || []).find((x) => x.export === r.ipl), m = S.boot && S.boot.meta && S.boot.meta[r.shell];
    return PW.roomUses(`${r.label} ${e ? `${e.label} ${e.words || ''}` : m ? `${m.use} ${m.type}` : ''}`);
  }
  // Fills S.found = how many of each kind, and gives the ones of the kind that is picked, best first.
  function found(tab) {
    const ask = PW.ask(q.value), flat = PW.flat, best = (l) => l.sort((a, b) => b[0] - a[0]).map((x) => x[1]);
    const first = (label) => PW.flat(label).startsWith(` ${ask[0].one}`);   // "Couch 2" before "Lobby couch"
    const mine = hereUses(), props = [], ipls = [], shells = [], seen = new Set();
    for (const it of libItems()) {
      const n = PW.score(ask, it.name, it.rest); if (!n) continue;
      seen.add(it.m);
      props.push([n * 10 + (it.off ? 0 : 60) + (it.use === 'decorate' ? 6 : 0) + (first(it.label) ? 4 : 0) - (PW.part(it.m) ? 8 : 0) - it.len   /* the plain one before its parts */ + (S.thumbs[it.m] ? 5 : 0) + (mine.some((u) => it.uses.includes(u)) ? 4 : 0), libRow(it)]);
    }
    if (!S.showHidden) for (const c of (S.boot && S.boot.furniture) || []) for (const it of c.items) {
      if (seen.has(it.object)) continue;
      const n = PW.score(ask, flat(`${it.label} ${it.object}`), flat(c.label)); if (n) { seen.add(it.object); props.push([n * 10 + 70, Object.assign({ cat: c.label }, it)]); }
    }
    for (const e of S.ipls || []) { const n = PW.score(ask, flat(`${e.label} ${e.words || ''}`), flat(`${e.about || ''} ${e.group} ${e.mode === 'drive' ? 'car drive' : ''} ${e.export}`)); if (n) ipls.push([n + (match(e.label) ? 5 : 0), iplRow(e)]); }
    for (const m of (S.boot && S.boot.shells) || []) { const n = PW.score(ask, flat(m), flat(shellWords(m))); if (n) shells.push([n, { model: m, meta: S.boot.meta && S.boot.meta[m] }]); }
    const by = { props: best(props), ipls: best(ipls), shells: best(shells) };
    S.found = { props: props.length, ipls: ipls.length, shells: shells.length };
    if (S.kind !== 'all' && !S.found[S.kind]) S.kind = 'all';
    const order = tab === 'place' ? ['props', 'ipls', 'shells'] : ['ipls', 'shells', 'props'];
    const cap = S.kind === 'all' ? 60 : LIB_CAP, out = [];
    for (const k of order) if (S.kind === 'all' || S.kind === k) out.push(...by[k].slice(0, cap));
    S.more = order.reduce((n, k) => n + (S.kind === 'all' || S.kind === k ? Math.max(0, by[k].length - cap) : 0), 0);
    return out;
  }
  const KINDS = { props: ['fa-couch', 'Props'], ipls: ['fa-building', 'Interiors'], shells: ['fa-cube', 'Shells'] };
  function foundChips(tab) {
    const order = tab === 'place' ? ['props', 'ipls', 'shells'] : ['ipls', 'shells', 'props'], F = S.found || {};
    return `<button class="chip src${S.kind === 'all' ? ' on' : ''}" data-k="all">Everything</button>` + order.filter((k) => F[k]).map((k) => `<button class="chip src${S.kind === k ? ' on' : ''}" data-k="${k}"><i class="fa-solid ${KINDS[k][0]}"></i> ${KINDS[k][1]} · ${F[k].toLocaleString('en-US')}</button>`).join('');
  }

  function itemsFor(tab) {
    S.more = 0;
    if (!asking()) S.kind = 'all';
    switch (tab) {
      case 'voices': {
        const v = S.voices, c = S.chip.voices;
        if (c === 'peds') return v.placed.map((p) => ({ ...p, pid: p.id, id: 'ped' + p.id })).filter((p) => match(`${p.text} ${p.who} ${p.name} ${p.street}`));
        return (c === 'chat' ? v.chat : v.lines).filter((l) => match(`${l.text} ${l.who || ''} ${l.type || ''} ${l.mood || ''} ${l.topic || ''} ${l.area || ''}`));
      }
      case 'rooms': return S.rooms.filter((r) => match(`${r.label} ${r.name} ${r.shell} ${r.lookName}`));
      case 'place': {
        const out = [];
        if (S.src === 'pieces') {
          return S.pieces.filter((p) => match(`${p.model} ${PW.nameOf(p.model)}`))
            .map((p) => ({ object: p.model, label: PW.nameOf(p.model), id: p.id, dist: p.dist, piece: true }));
        }
        if (asking()) return found(tab);
        if (S.src === 'decorate') {
          if (!S.lib) return out;
          const mine = hereUses();   // what this room is: its own kind of props comes first
          const near = (it) => (mine.some((u) => it.uses.includes(u)) ? 2 : 0) + (it.use === 'decorate' ? 1 : 0) - it.len / 10 - (PW.part(it.m) ? 1 : 0);
          const fits = libItems().filter((it) => !it.off && (S.chip.lib === 'all' || it.uses.includes(S.chip.lib)));
          if (S.chip.lib === 'all') fits.sort((a, b) => near(b) - near(a)); else fits.sort((a, b) => (b.use === 'decorate') - (a.use === 'decorate') || PW.part(a.m) - PW.part(b.m));
          S.more = Math.max(0, fits.length - LIB_CAP);
          return fits.slice(0, LIB_CAP).map(libRow);
        }
        if (!S.boot) return out;
        for (const c of S.boot.furniture) {
          if (S.chip.place !== 'all' && S.chip.place !== c.key) continue;
          for (const it of c.items) out.push(Object.assign({ cat: c.label }, it));
        }
        return out;
      }
      case 'shells': {
        if (asking()) return found(tab);
        const meta = (S.boot && S.boot.meta) || {};
        if (S.shellSrc === 'ipls') return (S.ipls || []).filter((e) => (!S.iplCar || e.mode === 'drive') && (!S.chip.ipls || S.chip.ipls === 'all' || e.group === S.chip.ipls)).map(iplRow);
        return S.boot ? S.boot.shells.filter((m) => S.chip.shells === 'all' || (meta[m] && meta[m].use === S.chip.shells)).map((m) => ({ model: m, meta: meta[m] })) : [];
      }
      case 'inspect': return S.scans.filter((s) => match(`${s.name} ${s.kind} ${s.note || ''}`));
      case 'portals': return S.portals.filter((p) => match(`${p.label} ${p.id} ${p.b ? 'live' : 'needs other side'}`));
      case 'spots': return S.spots.filter((s) => (S.chip.spots === 'all' || s.kind === S.chip.spots) && match(`${s.id} ${s.label} ${s.street} ${s.zone} ${s.by_name} ${s.kind}`));
      case 'history': return S.hist.filter((h) => match(`${h.summary} ${h.room} ${h.by_name} ${h.action}`));
      case 'doors': return S.doors.filter((d) => match(`${d.name} ${d.id} ${d.room || ''} ${accessSummary(d.access)}`)).map((d) => Object.assign({ door: true }, d));
      default: return [];
    }
  }

  /* ---------- rows ---------- */
  function pieceMeter(count, max) {
    const pct = Math.min(100, Math.round((count / (max || 400)) * 100));
    return `<span class="meter${pct >= 100 ? ' full' : pct >= 80 ? ' warn' : ''}"><span><i style="width:${pct}%"></i></span>${count} / ${max}</span>`;
  }

  // DPS 2026-10-20: an interior another room already uses (each interior serves one room)
  const takenBy = (exp) => S.rooms.find((r) => r.kind === 'ipl' && r.ipl === exp && !(S.pick && r.name === S.pick.name));

  function rowHtml(tab, it, i) {
    let thumb = '', nm = '', mt = '', rt = '', cls = '';
    if (tab === 'rooms') {
      thumb = '<i class="fa-solid fa-door-open"></i>';
      nm = esc(it.label); mt = `<code>${esc(it.name)}</code> · ${esc(it.kind === 'ipl' ? iplLabel(it.ipl) : it.shell)} · look <b>${esc(it.lookName)}</b>`;
      rt = pieceMeter(it.count, it.max) + (S.here === it.name ? '<span class="badge on">You are here</span>' : '');
    } else if (tab === 'place') {
      const pic = it.img || S.thumbs[it.object];
      thumb = pic ? `<img src="${esc(pic)}" alt="" loading="lazy">` : `<i class="fa-solid ${it.lib ? ((PW.uses.find((u) => u.key === it.gkey) || {}).icon || 'fa-cube') : 'fa-couch'}"></i>`;
      nm = esc(it.label);
      mt = it.piece ? `<code>${esc(it.object)}</code> · ${it.dist} m from you` : `<code>${esc(it.object)}</code> · ${esc(it.cat)}${it.lib ? ' · ' + esc(it.src === 'Game' ? 'game' : it.src) : ''}`;
      if (it.hid) rt = `<span class="badge">${it.hid === 'empty' ? 'Empty photo' : it.hid === 'big' ? 'Too big' : it.hid === 'failed' ? 'Will not load' : it.hid === 'crashed' ? 'Crashed the game' : 'Hidden'}</span>`;
      if (it.piece) thumb = '<i class="fa-solid fa-location-crosshairs"></i>';
    } else if (tab === 'shells' && it.ipl) {
      const pic = it.pic && shellPic(it.pic, '1');
      thumb = pic ? `<img class="full" src="${esc(pic)}" alt="" loading="lazy">` : `<i class="fa-solid ${it.mode === 'drive' ? 'fa-car' : 'fa-building'}"></i>`;
      nm = esc(it.label); mt = `${esc(it.about)}<br><b>Teleport</b>${it.mode === 'drive' ? ' · a car fits' : ''} · ${esc(it.group)}`;
      const owner = takenBy(it.export);
      if (S.styling && S.styling.export === it.export) rt = '<span class="badge on">Styling</span>';
      else if (owner) { rt = `<span class="badge">Taken by ${esc(owner.label)}</span>`; if (S.pick) cls = ' taken'; }
    } else if (tab === 'shells') {
      const m = it.meta;
      const pic = shellPic(it.model, '1');
      thumb = pic ? `<img class="full" src="${esc(pic)}" alt="" loading="lazy">` : `<i class="fa-solid ${m && m.use === 'garage' ? 'fa-warehouse' : m && m.use === 'business' ? 'fa-briefcase' : 'fa-cube'}"></i>`;
      nm = `<code>${esc(it.model)}</code>`; mt = m ? `${esc(m.pack)} · ${esc(m.type)} · ${m.furnished ? 'furnished' : 'empty'}${m.note ? ' · ' + esc(m.note) : ''}` : 'no type yet';
      rt = `<span class="badge">${i + 1}</span>`;
    } else if (tab === 'inspect') {
      thumb = '<i class="fa-solid fa-crosshairs"></i>';
      nm = `<code>${esc(it.name)}</code>`; mt = `${esc(it.kind || '')}${it.hash ? ' · hash ' + esc(it.hash) : ''}${it.note ? ' · ' + esc(it.note) : ''}`;
    } else if (tab === 'spots') {
      thumb = `<i class="fa-solid ${it.kind === 'pos' ? 'fa-crosshairs' : 'fa-location-dot'}"></i>`;
      nm = `#${esc(it.id)} ${esc(it.label || (it.kind === 'pos' ? 'F3 coords' : 'Spot'))}`;
      mt = `${esc([it.street, it.zone].filter(Boolean).join(' · '))}${it.street || it.zone ? ' · ' : ''}${esc(it.at)} · ${esc(it.by_name || '')}`;
    } else if (tab === 'doors') {
      thumb = `<i class="fa-solid ${Number(it.state) === 1 ? 'fa-lock' : 'fa-lock-open'}"></i>`;
      nm = esc(it.name); mt = `#${it.id}${it.double ? ' · double' : ''} · ${esc(accessSummary(it.access))}${it.room ? ' · room ' + esc(it.room) : ''}`;
      rt = `<span class="badge${Number(it.state) === 1 ? ' on' : ''}">${Number(it.state) === 1 ? 'Locked' : 'Open'}</span>`;
    } else if (tab === 'portals') {
      const ready = !!it.b, own = it.manage && it.manage.owner;
      thumb = `<i class="fa-solid ${ready ? 'fa-door-open' : 'fa-door-closed'}"></i>`;
      nm = esc(it.label);
      mt = `${ready ? 'Both sides set' : 'One side set'} · ${esc(accessSummary(it.access))}${own ? ' · owner ' + esc(own.id) : ''}${it.car ? ' · cars allowed' : ''}`;
      rt = `<span class="badge${ready ? ' on' : ''}">${ready ? 'Live' : 'Needs its other side'}</span>`;
    } else if (tab === 'voices') {
      thumb = `<i class="fa-solid ${it.pid ? 'fa-user' : 'fa-comment-dots'}"></i>`;
      nm = esc(it.text || 'A line that is gone');
      mt = esc(it.pid ? [it.name, it.street].filter(Boolean).join(' · ') : [it.who, it.type, it.mood, it.topic, it.area].filter(Boolean).join(' · ') || 'No labels yet');
    } else if (tab === 'history') {
      thumb = '<i class="fa-solid fa-clock-rotate-left"></i>';
      nm = esc(it.summary); mt = `${esc(it.at)} · ${esc(it.by_name || '')} · <code>${esc(it.room)}</code>`;
      rt = `<span class="badge">${esc(it.action)}</span>`;
    }
    return `<div class="row${cls}" data-i="${i}" role="option"><div class="thumb">${thumb}</div><div class="txt"><div class="nm">${nm}</div><div class="mt">${mt}</div></div><div class="rt">${rt}</div></div>`;
  }

  const roomButtons = () => S.rooms.map((r) => `<button class="btn" data-a="decorateRoom" data-n="${esc(r.name)}">${esc(r.label)}</button>`).join('');
  // an interior or a shell found while decorating: it opens in the Shells tab
  function foundDet(it) {
    const pics = it.ipl ? (it.pic && S.shellPics && S.shellPics.have[it.pic] ? shellPics(it.pic) : '') : shellPics(it.model);
    return `<div class="det place">${pics}<div class="acts"><button class="pri" data-a="openFound">Open it in Shells <kbd>Enter</kbd></button></div></div>`;
  }

  function detHtml(tab, it) {
    if (tab === 'rooms') {
      const looks = (it.looks || []).map((l) => `<div class="look${l.id === it.look ? ' on' : ''}"><span class="ln">${esc(l.name)}<small>${l.count} pieces</small></span>
        ${l.id === it.look ? '<span class="badge on">Showing</span>' : `<button data-a="lookShow" data-id="${l.id}">Show this</button>`}
        <button data-a="lookRename" data-id="${l.id}">Rename</button>
        ${l.id === it.look ? '' : `<button data-a="lookDelete" data-id="${l.id}">Remove</button>`}</div>`).join('');
      return `<div class="det"><div class="acts">
          <button class="pri" data-a="decorate">Decorate <kbd>Enter</kbd></button>
          <button data-a="goIn">Go inside</button>
          <button data-a="goDoor">Go to the door</button></div>
        <span class="lbl">Looks · switching changes the room for everyone</span><div class="looks">${looks}</div>
        <div class="acts"><button data-a="lookNewCopy">New look from this one</button><button data-a="lookNewEmpty">New empty look</button><button data-a="label">Change door words</button></div>
        <span class="lbl">Door and ${it.kind === 'ipl' ? 'interior' : 'shell'}</span>
        <div class="acts"><button data-a="door">Move the door to me</button><button data-a="redo">Change ${it.kind === 'ipl' ? 'interior' : 'shell'} or way out</button><button data-a="copy">Copy room to my spot</button></div>
        ${it.kind === 'ipl' ? `<p>Interior: <b>${esc(iplLabel(it.ipl))}</b> · style: ${esc(PRESET[(it.style || {}).preset] || PRESET.default)}</p><div class="acts"><button data-a="restyle">Change style</button></div>` : ''}
        ${it.kind === 'ipl' ? '' : `<div class="acts"><button data-a="roomShell">See and move the shell</button><button data-a="roomExitAdd">Add another door</button>${(it.exits || []).length ? `<button data-a="roomExitRemove">Remove an extra door (${it.exits.length})</button>` : ''}</div>`}
        <span class="lbl">Owner · runs the room without staff</span>
        <p>Owner: <b>${esc(it.manage && it.manage.owner ? it.manage.owner.id : 'nobody yet')}</b>. The owner and the managers they name change who gets in from the door itself (G).</p>
        <div class="acts"><button data-a="roomOwner">Set the owner</button><button data-a="roomManage">Owner's door menu</button></div>
        <div class="acts"><button class="bad" data-a="delete">Remove room</button></div>
        ${(() => { const key = 'room:' + it.name; if (!S.acc[key]) S.acc[key] = accCopy(it.access); return accessHtml(key, false); })()}
        <div class="acts"><button data-a="roomAccessSave">Save who can go in${(it.doors || []).length ? ' (and its ' + it.doors.length + ' doors)' : ''}</button></div>
        <p>Last change: ${esc(it.updatedBy || '-')} · ${esc(it.updatedAt || '-')}</p></div>`;
    }
    if (tab === 'place' && it.piece) return `<div class="det"><p>This piece is lit up orange in the room.</p><div class="acts"><button class="pri" data-a="pieceMove">Move it <kbd>Enter</kbd></button><button class="bad" data-a="pieceRemove">Remove <kbd>Delete</kbd></button><button data-a="copyName">Copy name</button></div></div>`;
    if (tab === 'place' && it.lib && it.hid) return `<div class="det"><p>${it.hid === 'empty' ? 'The photo booth saw nothing when it framed this piece.' : it.hid === 'big' ? 'Over 12 m corner to corner, too big for a room.' : it.hid === 'failed' ? 'The game would not load it on its own, so it cannot be placed.' : it.hid === 'crashed' ? 'The game went down when the photo booth loaded this piece. Placing it may crash your game.' : 'Hidden from Place for every admin.'} It is still in the game, only left out of this list.</p><div class="acts"><button class="pri" data-a="unhide">Bring it back</button><button data-a="place">Place it anyway</button><button data-a="copyName">Copy name</button></div></div>`;
    if (tab === 'place' && !S.here) return `<div class="det"><p>${S.pick ? 'You can place this once the room is made.' : 'Go into a room to place it. Pick one:'}</p><div class="acts">${S.pick ? '' : roomButtons()}<button data-a="copyName">Copy name</button></div></div>`;
    if (tab === 'place' && it.lib) return `<div class="det"><div class="acts"><button class="pri" data-a="place">Place it <kbd>Enter</kbd></button><button data-a="hide">Hide for everyone</button><button data-a="copyName">Copy name</button></div></div>`;
    if (tab === 'place') return `<div class="det"><div class="acts"><button class="pri" data-a="place">Place it <kbd>Enter</kbd></button><button data-a="copyName">Copy name</button></div></div>`;
    if (tab === 'shells' && it.ipl) {
      const st = styleOf(it.export);
      const presets = Object.keys(PRESET).map((k) => `<button class="chip${st.preset === k ? ' on' : ''}" data-a="iplPreset" data-v="${k}">${esc(PRESET[k])}</button>`).join('');
      let parts = '';
      if (st.preset === 'custom') {
        parts = it.groups.map((g) => {
          const chips = g.options.map((o) => {
            const on = g.kind === 'many' ? !!(st.on[g.key] && st.on[g.key][o]) : st.choice[g.key] === o;
            return `<button class="chip${on ? ' on' : ''}" data-a="iplOpt" data-g="${esc(g.key)}" data-o="${esc(o)}" data-k="${g.kind}">${esc(o)}</button>`;
          }).join('');
          const none = g.kind === 'many' ? '' : `<button class="chip${!st.choice[g.key] ? ' on' : ''}" data-a="iplOpt" data-g="${esc(g.key)}" data-o="" data-k="${g.kind}">none</button>`;
          return `<span class="lbl">${esc(g.key)}${g.kind === 'many' ? ' · switch each on or off' : ''}</span><div class="chips inl">${none}${chips}</div>`;
        }).join('') || '<p>This interior has no parts to pick.</p>';
      }
      const owner = S.pick && takenBy(it.export);
      if (owner) return `<div class="det"><p>Taken by <b>${esc(owner.label)}</b>. Each interior serves one room, so pick another one.</p></div>`;
      const drive = it.mode === 'drive' ? '<p>A car fits: one pulled up to the door goes inside with everyone in it. Set the arrival spot where a car fits.</p>' : '';
      const how = drive + (S.pick ? '<p>Go inside, stand where people should arrive, face into the room and press <kbd>G</kbd>.</p>' : it.plain ? '<p>Go inside to see it. It keeps the look the game gave it.</p>' : '<p>Go inside to see it. Style changes show straight away while you are in there.</p>');
      const pics = it.pic && S.shellPics && S.shellPics.have[it.pic] ? shellPics(it.pic) : '';
      if (it.plain) return `<div class="det place">${pics}${how}<div class="acts"><button class="pri" data-a="iplGo">Go inside <kbd>Enter</kbd></button><button data-a="copyName">Copy name</button></div></div>`;
      const save = S.styling && S.styling.export === it.export ? '<button class="pri" data-a="saveStyle">Save style to the room</button>' : '';
      return `<div class="det place">${pics}${how}<span class="lbl">Style</span><div class="chips inl">${presets}</div>${parts}
        <div class="acts">${save}<button class="${save ? '' : 'pri'}" data-a="iplGo">Go inside <kbd>Enter</kbd></button><button data-a="copyName">Copy name</button></div></div>`;
    }
    if (tab === 'shells') {
      const pick = S.pick ? `<p>Walk inside, find where people should arrive, face into the room and press <kbd>G</kbd>.</p>` : '';
      return `<div class="det">${shellPics(it.model)}${pick}<div class="acts"><button class="pri" data-a="walk">Walk inside <kbd>Enter</kbd></button><button data-a="copyName">Copy name</button><button data-a="stop">Stop preview</button></div></div>`;
    }
    if (tab === 'inspect') {
      const v4 = `vector4(${f2(it.x)}, ${f2(it.y)}, ${f2(it.z)}, ${Number(it.h || 0).toFixed(1)})`;
      return `<div class="det"><p><code>${esc(v4)}</code></p><div class="acts"><button class="pri" data-a="copyName">Copy name</button><button data-a="copyV4" data-v="${esc(v4)}">Copy vector4</button><button data-a="copyHash">Copy hash</button></div></div>`;
    }
    if (tab === 'portals') {
      const ready = !!it.b, own = it.manage && it.manage.owner;
      const at = (p) => `${f2(p.x)}, ${f2(p.y)}, ${f2(p.z)}`;
      return `<div class="det">
        ${ready ? '' : '<p><b>This portal has one side.</b> Go to the other place, by any means, then press the button below.</p><div class="acts"><button class="pri" data-a="portalB">Add the other side where I stand <kbd>Enter</kbd></button></div>'}
        <span class="lbl">Sides</span>
        <p>First side: <code>${esc(at(it.a))}</code>${ready ? ` · Second side: <code>${esc(at(it.b))}</code>` : ''}</p>
        <div class="acts"><button data-a="portalGoA">Go to the first side</button>${ready ? '<button data-a="portalGoB">Go to the second side</button>' : ''}</div>
        <div class="acts"><button data-a="portalA">Move the first side to me</button>${ready ? '<button data-a="portalB">Move the second side to me</button>' : ''}</div>
        <span class="lbl">Words and cars</span>
        <p>Players read <b>${esc(it.wordsA || 'Enter ' + it.label)}</b> at the first side and <b>${esc(it.wordsB || 'Leave ' + it.label)}</b> at the second.</p>
        <div class="acts"><button data-a="portalRename">Rename</button><button data-a="portalWords">Change the words</button><button data-a="portalCar">${it.car ? 'Cars: allowed' : 'Cars: on foot only'}</button></div>
        <span class="lbl">Who may use it · the same lock as a room door</span>
        <p>${esc(accessSummary(it.access))} · owner: <b>${esc(own ? own.id : 'nobody yet')}</b></p>
        <div class="acts"><button data-a="portalWho">Who may use it, and who manages</button><button data-a="portalOwner">Set the owner</button></div>
        <div class="acts"><button class="bad" data-a="portalRemove">Remove portal</button></div></div>`;
    }
    if (tab === 'spots') {
      const v3 = `vec3(${f2(it.x)}, ${f2(it.y)}, ${f2(it.z)})`, v4 = `vector4(${f2(it.x)}, ${f2(it.y)}, ${f2(it.z)}, ${Number(it.h || 0).toFixed(1)})`;
      return `<div class="det"><p><code>${esc(v4)}</code></p><div class="acts"><button class="pri" data-a="copyV4" data-v="${esc(v4)}">Copy vector4 <kbd>Enter</kbd></button><button data-a="copyV3" data-v="${esc(v3)}">Copy vec3</button><button data-a="spotGo">Go there</button></div></div>`;
    }
    if (tab === 'doors') {
      const key = 'door:' + it.id;
      if (!S.acc[key]) S.acc[key] = accCopy(it.access);
      return `<div class="det">${accessHtml(key, true)}
        <span class="lbl">Settings</span>
        <div class="chips inl"><button class="chip${Number(it.state) === 1 ? ' on' : ''}" data-a="doorLock">Locked</button><button class="chip${it.lockpick ? ' on' : ''}" data-a="doorPick">Can be lockpicked</button></div>
        <div class="addrow"><label class="small">Locks again after (seconds, 0 = never)<input id="door-auto" type="text" value="${esc(it.autolock || 0)}"></label><label class="small">Usable from (metres)<input id="door-dist" type="text" value="${esc(it.maxDistance || 2)}"></label></div>
        <div class="acts"><button class="pri" data-a="doorSave">Save <kbd>Enter</kbd></button><button data-a="doorGo">Go to the door</button><button class="bad" data-a="doorRemove">Remove</button></div></div>`;
    }
    if (tab === 'voices') {
      const play = '<button class="pri" data-a="voicePlay">Play <kbd>Enter</kbd></button>';
      const acts = it.pid ? play + '<button data-a="spotGo">Go there</button><button class="bad" data-a="voiceUnplace">Take it off</button>'
        : it.kept ? play + '<button data-a="voicePlace">Put it on a ped</button><button data-a="voiceLabels">Labels</button><button class="bad" data-a="voiceRemove">Remove</button>'
        : play + '<button data-a="voiceKeep">Keep</button>';
      return `<div class="det"><p>${esc(it.text)}</p><div class="acts">${acts}</div></div>`;
    }
    if (tab === 'history') {
      if (/^door:/.test(it.room || '') && Number(it.has_before)) return `<div class="det"><div class="acts"><button class="pri" data-a="doorRestore">Put this door back</button></div></div>`;
      if (Number(it.has_before)) return `<div class="det"><div class="acts"><button class="pri" data-a="restore">Put the room back to before this</button></div><p>The current state is saved first, so this can be put back too.</p></div>`;
      if (!Number(it.pruned) && ['create', 'copy', 'import'].includes(it.action)) return `<div class="det"><div class="acts"><button class="pri" data-a="restore">Undo: remove the room this made</button></div><p>The room is saved first, so this can be put back too.</p></div>`;
      return `<div class="det"><p>${Number(it.pruned) ? 'This change is too old to put back. Each room keeps its last 200.' : 'Nothing to put back for this line.'}</p></div>`;
    }
    return '';
  }

  /* ---------- render ---------- */
  function renderHead() {
    const t = S.tab;
    const swapping = t === 'place' && S.swap;
    banner.hidden = !(swapping || ((S.pick || S.styling) && (t === 'rooms' || t === 'shells')));
    // DPS 2026-10-20 (Damon): one flow for every room. Step 1 = name (the form), 2 = where it leads,
    // 3 = pick it and stand where people arrive (G), 4 = doors. Back always goes one step back.
    const stepBar = (n) => `<span class="stepbar">${[1, 2, 3, 4].map((k) => `<i class="${k <= n ? 'on' : ''}"></i>`).join('')}<small>step ${n} of 4</small></span>`;
    if (swapping) banner.innerHTML = `<span>Swapping <b>${esc(PW.nameOf(S.swap.model))}</b>: pick the new piece. It takes the same spot.</span><button class="btn" data-a="swapCancel">Cancel</button>`;
    else if (!banner.hidden && S.pick && (S.pick.step || 2) === 2) banner.innerHTML = `<div class="flowtop"><span>Making <b>${esc(S.pick.label)}</b>: where does it lead?</span>${stepBar(2)}</div>
      <div class="leads">
        <button class="lead" data-a="leadShell"><i class="fa-solid fa-cube"></i><b>A shell</b><small>An empty room under the map that you decorate.</small></button>
        <button class="lead" data-a="leadIpl"><i class="fa-solid fa-building"></i><b>A game interior</b><small>A finished place: arcade, club, office, lab, garage. People teleport in at the door.</small></button>
        <button class="lead" data-a="leadPlace"><i class="fa-solid fa-person-walking"></i><b>Anywhere I walk to</b><small>A place on the map people can already walk into.</small></button>
      </div>
      <div class="flowbtns"><button class="btn" data-a="pickBack">Back</button></div>`;
    else if (!banner.hidden && S.pick) banner.innerHTML = `<div class="flowtop"><span>Making <b>${esc(S.pick.label)}</b>: pick the ${S.shellSrc === 'ipls' ? 'interior' : 'shell'}, go inside and press <kbd>G</kbd> where people arrive.</span>${stepBar(3)}</div>
      <div class="flowbtns"><button class="btn" data-a="pickBack">Back</button></div>`;
    else if (!banner.hidden) banner.innerHTML = `<span>Styling <b>${esc(S.styling.label)}</b>: pick a style, then Save style to the room.</span><button class="btn" data-a="stylingCancel">Cancel</button>`;
    let h = '';
    if (t === 'rooms') h = `<span class="grow">${S.rooms.length} rooms. A room is a door, a shell and saved looks of furniture.</span><button class="btn pri" data-a="newRoom">New room at my spot <kbd>N</kbd></button>`;
    else if (t === 'place') {
      const r = roomByName(S.here);
      h = (r ? `<span class="grow"><b>${esc(r.label)}</b> · look <b>${esc(r.lookName)}</b></span>${pieceMeter(r.count, r.max)}<button class="btn" data-a="pieceUndo">Undo</button><button class="btn pri" data-a="pointClick">Point and click <kbd>M</kbd></button>` : '<span class="grow">Place</span>') + hiddenButton() + carButton() + pedButton() + boothButton();
    } else if (t === 'shells') h = S.shellSrc === 'ipls'
      ? `<span class="grow">${(S.ipls || []).length} finished places. All are teleports: people press E at a door on the street. Each serves one room.</span>`
      : `<span class="grow">${S.boot ? S.boot.shells.length : 0} shells from the housing list. The one you pick floats in the sky so open shells show from every side.</span>` + doorButton() + checkButton() + placeButton() + shellButton();
    else if (t === 'portals') { const w = S.portals.filter((p) => !p.b).length; h = `<span class="grow">${S.portals.length} portals${w ? ', ' + w + ' waiting for the other side' : ''}.</span><button class="btn pri" data-a="portalNew">New portal: one side at my spot</button>`; }
    else if (t === 'spots') h = `<span class="grow">${S.spots.length} spots, newest first.</span><button class="btn pri" data-a="markSpot">Mark my spot</button>`;
    else if (t === 'doors') h = `<span class="grow">${S.doors.length} doors in the city's lock system.</span><button class="btn pri" data-a="doorNew">New door</button>`;
    else if (t === 'voices') h = `<span class="grow">${S.voices.err ? esc(S.voices.err) : S.voices.lines.length + ' lines kept for good, ' + S.voices.placed.length + ' on peds. Live talk goes away unless you keep it.'}</span>`;
    else if (t === 'inspect') h = `<span class="grow">Hold middle mouse and aim. Close this panel first so you can look around.</span>`;
    head.innerHTML = h;

    let c = '';
    if (t === 'place') {   // Decorate / Build / Housing work anywhere (the photo booth too); "In this room" needs a room
      const srcs = `${S.here ? `<button class="chip src${S.src === 'pieces' ? ' on' : ''}" data-s="pieces"><i class="fa-solid fa-location-crosshairs"></i> In this room${S.pieces.length ? ' · ' + S.pieces.length : ''}</button>` : ''}<button class="chip src${S.src === 'decorate' ? ' on' : ''}" data-s="decorate"><i class="fa-solid fa-couch"></i> Props</button><button class="chip src${S.src === 'housing' ? ' on' : ''}" data-s="housing"><i class="fa-solid fa-house"></i> Housing furniture</button><span class="brk"></span>`;
      if (asking()) c = foundChips(t);
      else if (S.src === 'pieces' && S.here) c = srcs;
      else if (S.src === 'decorate' && S.lib) {
        const mine = hereUses(), uses = PW.uses.slice().sort((a, b) => mine.includes(b.key) - mine.includes(a.key));   // this room's own kind first
        const few = S.allUses ? uses : uses.filter((u, i) => i < 11 || u.key === S.chip.lib);
        c = srcs + [['all', 'All']].concat(few.map((u) => [u.key, u.label])).map(([k, l]) => `<button class="chip${S.chip.lib === k ? ' on' : ''}" data-c="${esc(k)}">${esc(l)}</button>`).join('') + `<button class="chip" data-more="1">${S.allUses ? 'Fewer groups' : `${uses.length - few.length} more groups`}</button>`;
      }
      else if (S.boot) c = srcs + [['all', 'All']].concat(S.boot.furniture.map((f) => [f.key, f.label])).map(([k, l]) => `<button class="chip${S.chip.place === k ? ' on' : ''}" data-c="${esc(k)}">${esc(l)}</button>`).join('');
      else c = srcs;
    }
    else if (t === 'shells' && asking()) c = foundChips(t);
    else if (t === 'shells') {
      const srcs = `<button class="chip src${S.shellSrc === 'shells' ? ' on' : ''}" data-ss="shells"><i class="fa-solid fa-cube"></i> Shells</button><button class="chip src${S.shellSrc === 'ipls' ? ' on' : ''}" data-ss="ipls"><i class="fa-solid fa-building"></i> Interiors${S.ipls ? ' · ' + S.ipls.length : ''}</button><span class="brk"></span>`;
      if (S.shellSrc === 'ipls') {
        const modes = `<button class="chip src${S.iplCar ? ' on' : ''}" data-im="car" aria-pressed="${!!S.iplCar}"><i class="fa-solid fa-car"></i> A car fits</button><span class="brk"></span>`;
        const groups = Array.from(new Set((S.ipls || []).filter((e) => !S.iplCar || e.mode === 'drive').map((e) => e.group))).sort();
        c = srcs + modes + [['all', 'All']].concat(groups.map((g) => [g, g])).map(([k, l]) => `<button class="chip${(S.chip.ipls || 'all') === k ? ' on' : ''}" data-c="${esc(k)}">${esc(l)}</button>`).join('');
      } else if (S.boot) {
        const uses = Array.from(new Set(Object.values(S.boot.meta || {}).map((m) => m.use))).sort();
        c = srcs + [['all', 'All']].concat(uses.map((u) => [u, u])).map(([k, l]) => `<button class="chip${S.chip.shells === k ? ' on' : ''}" data-c="${esc(k)}">${esc(l)}</button>`).join('');
      } else c = srcs;
    } else if (t === 'spots') c = [['all', 'All'], ['spot', 'Spots'], ['pos', 'F3 coords'], ['scan', 'Tags']].map(([k, l]) => `<button class="chip${S.chip.spots === k ? ' on' : ''}" data-c="${k}">${l}</button>`).join('');
    else if (t === 'voices') c = [['kept', 'Kept'], ['chat', 'Live talk'], ['peds', 'On peds']].map(([k, l]) => `<button class="chip${S.chip.voices === k ? ' on' : ''}" data-c="${k}">${l}</button>`).join('');
    chips.innerHTML = c; chips.hidden = !c;
  }

  function render(keepSel) {
    const t = S.tab, prevKey = keepSel ? keyOf(S.items[S.sel]) : null, wasOpen = S.open;
    const items = itemsFor(t);   // first: the buttons show how many of each kind were found
    renderHead();
    hint.innerHTML = HINTS[t] || '';
    document.querySelectorAll('.mode').forEach((b) => b.classList.toggle('on', b.dataset.t === t));
    q.disabled = false; q.placeholder = (t === 'rooms' && S.pick ? PH.shells : PH[t]) || '';
    stage.hidden = !(t === 'shells' && S.shown && (S.shellSrc !== 'ipls' || asking()));

    if (t === 'place' && S.here && S.src === 'decorate' && !S.lib) { renderHead(); list.innerHTML = '<div class="empty"><b>Loading the library…</b></div>'; S.items = []; return; }
    if (t === 'place' && !S.here && !asking()) { renderHead(); list.innerHTML = placeEmpty(); S.items = []; $('#cnt').textContent = ''; return; }
    S.items = items;
    list.innerHTML = S.items.length ? S.items.map((it, i) => rowHtml(tabOf(it), it, i)).join('') + (S.more ? `<div class="empty"><span>${S.more.toLocaleString('en-US')} more. Type a word to narrow it down, like lamp, neon or chandelier.</span></div>` : '') : `<div class="empty">${emptyMsg(t)}</div>`;
    $('#cnt').textContent = S.items.length ? (S.more ? `${S.items.length}+${S.more}` : String(S.items.length)) : '';
    S.sel = -1;
    if (S.items.length) {
      let i = 0;
      if (prevKey != null) { const j = S.items.findIndex((x) => keyOf(x) === prevKey); if (j >= 0) i = j; }
      select(i, keepSel ? wasOpen : t === 'rooms' && S.items.length === 1, true);
    }
  }
  function keyOf(it) { if (!it) return null; if (S.tab === 'voices') return it.id; return it.name || it.object || it.model || it.id; }

  function emptyMsg(t) {
    if (q.value) return `<b>No match for “${esc(q.value)}”.</b>`;
    if (t === 'rooms') return '<b>No rooms yet.</b><span>Stand where the door should be, then press New room at my spot.</span>';
    if (t === 'inspect') return '<b>Nothing inspected yet.</b><span>Close the panel, hold middle mouse and aim at a prop, car or person.</span>';
    if (t === 'portals') return '<b>No portals yet.</b><span>Stand where one side should be, then press New portal.</span>';
    if (t === 'spots') return '<b>No spots yet.</b><span>Press Page Up anywhere to mark one.</span>';
    if (t === 'voices') return S.voices.err ? `<b>${esc(S.voices.err)}</b>` : S.chip.voices === 'chat' ? '<b>No live talk yet.</b>' : S.chip.voices === 'peds' ? '<b>No ped has a line yet.</b><span>Open a kept line, then press Put it on a ped.</span>' : '<b>No lines yet.</b><span>A line comes here the first time someone says it.</span>';
    if (t === 'history') return '<b>No changes yet.</b>';
    return 'Nothing to show.';
  }
  function placeEmpty() {
    const rows = roomButtons();
    return `<div class="empty"><b>Go into a room to decorate it.</b><span>Pick one and Studio takes you inside.</span><div class="acts">${rows}</div></div>`;
  }
  function doorsDoc() {
    return `<div class="doc"><p>Doors use the city's lock system. Its own window opens to set one up.</p>
      <ul><li>Point at a door, then name it and pick whether it starts locked.</li>
      <li>Under groups, add the jobs that may open it, with a lowest grade. For example police 0 and bcso 0 lets every deputy and officer in.</li>
      <li>Staff can be given access by job, by character, or by an item such as a key card.</li>
      <li>Doors work inside Studio rooms too. Stand inside the room before you open the maker.</li></ul>
      <div class="acts"><button class="btn pri" data-a="doors">Open the door maker</button></div></div>`;
  }

  function select(i, expand, noScroll) {
    if (!S.items.length) { S.sel = -1; return; }
    i = Math.max(0, Math.min(S.items.length - 1, i));
    const old = list.querySelector('.row.sel');
    if (old) { old.classList.remove('sel'); const d = old.querySelector('.det'); if (d) d.remove(); }
    S.sel = i; if (expand !== undefined) S.open = expand;
    const r = list.querySelector(`.row[data-i="${i}"]`); if (!r) return;
    r.classList.add('sel');
    const it = S.items[i], mine = tabOf(it);
    if (S.open || S.tab === 'shells') r.insertAdjacentHTML('beforeend', S.tab === 'place' && mine === 'shells' ? foundDet(it) : detHtml(mine, it));
    if (!noScroll) r.scrollIntoView({ block: 'nearest' });
    if (S.tab === 'shells' && kindOf(it) === 'shells') previewSoon(it.model);
    else if (S.tab === 'shells' && asking()) { clearTimeout(S.shellTimer); if (S.pv) { S.pv = null; post('previewStop'); } }
    if (S.tab === 'place' && S.src === 'pieces' && S.items[i].piece) post('highlight', { id: S.items[i].id });
  }

  /* ---------- loading ---------- */
  function load(tab) {
    const t = tab || S.tab;
    if (t === 'rooms') loadPickers();
    if (t === 'rooms' || t === 'place' || t === 'shells') {
      if (t === 'place' && S.src === 'pieces') loadPieces();
      return post('rooms').then((r) => { S.rooms = Array.isArray(r) ? r : []; if (S.tab === t) render(true); });
    }
    if (t === 'doors') return Promise.all([loadPickers(), post('doorsList')]).then(([, r]) => { S.doors = Array.isArray(r) ? r : []; if (S.tab === t) render(true); });
    if (t === 'portals') return post('portalList').then((r) => { S.portals = Array.isArray(r) ? r : []; if (S.tab === t) render(true); });
    if (t === 'spots') return post('spots').then((r) => { S.spots = Array.isArray(r) ? r : []; if (S.tab === t) render(true); });
    if (t === 'voices') return post('voices').then((r) => { const a = (v) => Array.isArray(v) ? v : []; S.voices = { lines: a(r && r.lines), chat: a(r && r.chat), placed: a(r && r.placed), err: r && r.err }; if (S.tab === t) render(true); });
    if (t === 'history') return post('history').then((r) => { S.hist = Array.isArray(r) ? r : []; if (S.tab === t) render(true); });
    if (t === 'inspect') return post('scans').then((r) => { S.scans = Array.isArray(r) ? r : []; if (S.tab === t) render(true); });
    render(true);
    return Promise.resolve();
  }
  function setTab(t) {
    if (!TABS.includes(t)) t = 'rooms';
    log(`tab ${t}${S.pick ? `, making ${S.pick.name}, step ${S.pick.step || 2}` : ''}`);
    const same = S.tab === t;
    if (!same) { S.q[S.tab] = q.value; q.value = S.q[t] || ''; S.open = false; }
    if (t !== 'shells') { clearTimeout(S.shellTimer); S.pv = null; }
    S.tab = t;
    keep('dps-studio-tab', t);
    post('tab', { tab: t }).then((r) => { if (r && r.here !== undefined) S.here = r.here || null; load(t); });
    render(same);
  }
  // The newest packs (26 Dec 2026). While any of their pieces still has no picture, the booth
  // shoots only those, Decorate and Build alike, so new furniture is not stuck behind thousands
  // of older game props.
  const BOOTH_NEW = new Set(['4bit_props_picnic', 'ac_sth_pack', 'KawaiixQuasar_props', 'lumi_art_prop', 'quixotic_daybeds', 'Coffee', 'quix_coffin_v1']);
  // pieces that still have no picture: furniture first, then the rest
  function boothList() {
    if (!S.lib) return [];
    const fresh = [];
    for (const g of S.lib.groups) for (const it of g.items) if (!it.off && BOOTH_NEW.has(it.src) && !S.bad.has(it.m) && !S.thumbs[it.m] && !S.hidden[it.m]) fresh.push(it.m);
    if (fresh.length) return fresh;
    const need = (use) => S.lib.all.filter((it) => !it.off && it.use === use && !S.bad.has(it.m) && !S.thumbs[it.m] && !S.hidden[it.m]).map((it) => it.m);
    const first = need('decorate');
    return first.length ? first : need('build');
  }
  function boothButton() {
    if (!S.lib) return '';
    const need = boothList().length;
    return need ? `<button class="btn pri" data-a="booth"><i class="fa-solid fa-camera"></i>&nbsp;Take photos · ${need.toLocaleString('en-US')} to go</button>` : '<span class="badge on">Every piece has a photo</span>';
  }
  // vehicles the server knows that still have no picture (the vehicle booth, client/carbooth.lua)
  function carButton() {
    if (!S.cars) return '';
    const need = S.cars.need.length;
    if (!S.cars.address) return '<span class="badge">Vehicle photos: no picture address set</span>';
    return need ? `<button class="btn" data-a="carBooth"><i class="fa-solid fa-camera-retro"></i>&nbsp;Vehicle photos · ${need.toLocaleString('en-US')} to go</button>` : `<span class="badge on">${S.cars.have.toLocaleString('en-US')} vehicle photos</span>`;
  }
  function loadCars() { return post('carList').then((c) => { S.cars = (c && Array.isArray(c.need)) ? { need: c.need, have: Number(c.have) || 0, address: c.address === true } : (c && c.have !== undefined ? { need: [], have: Number(c.have) || 0, address: c.address === true } : null); if (S.shown && S.tab === 'place') render(true); }); }
  // peds the clothing screen offers that still have no picture (the ped booth, client/pedbooth.lua)
  function pedButton() {
    if (!S.peds || !S.peds.address) return '';
    const need = S.peds.need.length;
    return need ? `<button class="btn" data-a="pedBooth"><i class="fa-solid fa-person"></i>&nbsp;Ped photos · ${need.toLocaleString('en-US')} to go</button>` : `<span class="badge on">${S.peds.have.toLocaleString('en-US')} ped photos</span>`;
  }
  function loadPeds() { return post('pedList').then((p) => { S.peds = p && p.have !== undefined ? { need: Array.isArray(p.need) ? p.need : [], have: Number(p.have) || 0, address: p.address === true } : null; if (S.shown && S.tab === 'place') render(true); }); }
  // Shell pictures (the shell booth, client/shellbooth.lua): one per room, and one from above.
  // The first run is a test of ten: sealed shells with several rooms, the hard ones.
  const SHELL_TEST = ['ajd_apt_one_bed_s', 'ajd_apt_two_bed_m', 'ajd_apt_three_bed_l', 'ajd_apt_penthouse_l', 'shell_mid_house2',
    'shell_high_mansion', 'fury_shell04', 'fury_shell06', 'k4_apa1_shell', 'loft_shell'];
  function shellPic(model, key) {
    const P = S.shellPics, h = P && P.base && P.have[model];
    return h ? `${P.base}/${model}_${key}.webp?v=${h.v}` : '';
  }
  function shellPics(model) {
    const P = S.shellPics;
    if (!P) return '';
    const h = P.base && P.have[model], about = P.about[model], why = P.skip[model];
    let out = '';
    if (h) {
      const keys = []; for (let i = 1; i <= h.n; i++) keys.push(String(i));
      if (h.top) keys.push('top');
      out = `<img class="shot" src="${esc(shellPic(model, '1'))}" alt="Inside ${esc(model)}">
        <div class="shots">${keys.map((k, i) => `<button class="${i ? '' : 'on'}" data-a="shellPic" aria-label="${k === 'top' ? 'From above' : 'Picture ' + k}"><img src="${esc(shellPic(model, k))}" alt="" loading="lazy"></button>`).join('')}</div>`;
    }
    if (about) out += `<p>${esc(about)}</p>`;
    const floor = P.check && CHECK_TEXT[P.check[model]];
    if (floor) out += `<p>${floor}</p>`;
    if (!h && why) out += `<p>No picture: ${why === 'crashed' ? 'the game went down when the booth loaded this shell. Walking inside may crash your game.' : why === 'nofloor' ? 'the booth found no floor inside.' : why === 'empty' ? 'nothing showed in the view.' : 'the game would not load it.'}</p>`;
    return out;
  }
  // The shells with no pictures yet. When all have had their turn, the skipped ones, to try again after a fix.
  const shellNew = () => (S.boot && S.shellPics ? S.boot.shells.filter((m) => !S.shellPics.have[m] && !S.shellPics.skip[m]) : []);
  const shellSkipped = () => (S.boot && S.shellPics ? S.boot.shells.filter((m) => !S.shellPics.have[m] && S.shellPics.skip[m] && S.shellPics.skip[m] !== 'crashed') : []);
  const shellNeed = () => { const fresh = shellNew(); return fresh.length ? fresh : shellSkipped(); };
  function shellButton() {
    if (!S.shellPics || !S.shellPics.base || !S.boot) return '';
    const need = shellNeed().length;
    return need ? `<button class="btn" data-a="shellBooth"><i class="fa-solid fa-camera"></i>&nbsp;${shellNew().length ? `Take photos · ${need.toLocaleString('en-US')} to go` : `Try the ${need} skipped again`}</button>` : '<span class="badge on">Every shell has photos</span>';
  }
  // The place booth (client/placebooth.lua): the game's own interiors from inside, street doors from outside.
  function placeButton() {
    const P = S.shellPics && S.shellPics.places;
    if (!P) return '';
    const n = P.rooms + P.fronts;
    return n ? `<button class="btn" data-a="placeBooth"><i class="fa-solid fa-camera"></i>&nbsp;Interior and street photos · ${n.toLocaleString('en-US')} to go</button>` : '<span class="badge on">Every interior and street door has photos</span>';
  }
  // The shell check (client/shellcheck.lua): stands you in every shell and sees if the floor holds.
  const CHECK_TEXT = { ok: 'Floor checked: it holds.', open: 'Floor checked: it holds, but there are few walls round the spot.', spot: 'Floor checked: it holds in some places only.',
    falls: 'Floor checked: you fall through it.', nofloor: 'Floor checked: nothing solid to stand on.', failed: 'Floor check: the game would not load this shell.', crashed: 'Floor check: the game went down on this shell. Walking inside may crash your game.' };
  // The shells not checked yet. When all are, the bad ones, to check again after a fix.
  function checkNeed() {
    if (!S.boot || !S.shellPics || !S.shellPics.check) return { list: [], again: false };
    const C = S.shellPics.check, fresh = S.boot.shells.filter((m) => !C[m]);
    return fresh.length ? { list: fresh, again: false } : { list: S.boot.shells.filter((m) => C[m] !== 'ok' && C[m] !== 'crashed'), again: true };
  }
  function checkButton() {
    if (!S.boot || !S.shellPics || !S.shellPics.check) return '';
    const { list, again } = checkNeed();
    if (!list.length) return '<span class="badge on">Every shell checked</span>';
    return `<button class="btn" data-a="shellCheck"><i class="fa-solid fa-list-check"></i>&nbsp;${again ? `Check the ${list.length} bad ones again` : `Check all shells · ${list.length.toLocaleString('en-US')} to go`}</button>`;
  }
  // The door finder (client/doorfind.lua): ten shells at a time, taken from all over the list.
  function doorNeed() {
    const P = S.shellPics;
    return P && P.doors ? P.doors.filter((m) => !(P.check && P.check[m] === 'crashed')) : [];
  }
  const doorBatch = () => { const need = doorNeed(), by = Math.max(1, need.length / 10); return need.filter((_, i) => Math.floor(i / by) !== Math.floor((i - 1) / by)).slice(0, 10); };
  function doorButton() {
    const n = doorNeed().length;
    return n ? `<button class="btn" data-a="doorFind"><i class="fa-solid fa-door-open"></i>&nbsp;Find front doors · ${n.toLocaleString('en-US')} to go</button>` : '';
  }
  function loadShellPics() { return post('shellPhotos').then((p) => { S.shellPics = p && p.about ? { base: p.base || '', have: obj(p.have), skip: obj(p.skip), about: obj(p.about), check: p.check ? obj(p.check) : null, doors: Array.isArray(p.doors) ? p.doors : [], places: p.places || null } : null; if (S.shown && S.tab === 'shells') render(true); }); }
  // How bright a plain shot came out, so the booth can turn its lamps up or down.
  // `around`: the shell is seen from above, so what has the colour of the picture's edge is left out.
  function stageLook(model, dataUri, around) {
    const img = new Image();
    img.onload = () => {
      const c = document.createElement('canvas'); c.width = 160; c.height = 90;
      const g = c.getContext('2d', { willReadFrequently: true }); g.drawImage(img, 0, 0, 160, 90);
      const px = g.getImageData(0, 0, 160, 90).data;
      let edge = null;
      if (around) {
        const mid = (c0) => { const v = []; for (let x = 0; x < 160; x += 2) v.push(px[(3 * 160 + x) * 4 + c0], px[(86 * 160 + x) * 4 + c0]); v.sort((a, b) => a - b); return v[v.length >> 1]; };
        edge = [mid(0), mid(1), mid(2)];
      }
      let sum = 0, sq = 0, blown = 0, dark = 0, n = 0;
      for (let o = 0; o < px.length; o += 4) {
        if (edge && Math.abs(px[o] - edge[0]) + Math.abs(px[o + 1] - edge[1]) + Math.abs(px[o + 2] - edge[2]) < 36) continue;
        const l = px[o] * 0.299 + px[o + 1] * 0.587 + px[o + 2] * 0.114; n++; sum += l; sq += l * l; if (l > 240) blown++; if (l < 28) dark++;
      }
      if (n < 140) { post('stageLookDone', { model, mean: 0, spread: 0, blown: 0, dark: 1 }); return; }
      const mean = sum / n;
      // How sharp it is: the difference between neighbours, on a bigger copy. It climbs while surfaces are still loading.
      const b = document.createElement('canvas'); b.width = 960; b.height = 540;
      const bg = b.getContext('2d', { willReadFrequently: true }); bg.drawImage(img, 0, 0, 960, 540);
      const bp = bg.getImageData(0, 0, 960, 540).data;
      let detail = 0;
      for (let o = 0; o < bp.length - 4; o += 4) detail += Math.abs(bp[o + 1] - bp[o + 5]);
      detail /= 960 * 540;
      post('stageLookDone', { model, detail, mean, spread: Math.sqrt(Math.max(0, sq / n - mean * mean)), blown: blown / n, dark: dark / n });
    };
    img.onerror = () => post('stageLookDone', { model });
    img.src = dataUri;
  }
  // A picture that came out dark, brightened: the dark parts the most, the bright ones hardly.
  function stageLift(model, dataUri, mean) {
    const done = (b64) => post('stageLiftDone', { model, b64 });
    const img = new Image();
    img.onload = () => {
      const c = document.createElement('canvas'); c.width = img.width; c.height = img.height;
      const g = c.getContext('2d'); g.drawImage(img, 0, 0);
      const im = g.getImageData(0, 0, c.width, c.height), px = im.data;
      const power = Math.min(1, Math.max(0.55, Math.log(105 / 255) / Math.log(Math.max(mean, 2) / 255)));
      const to = new Uint8ClampedArray(256).map((_, v) => Math.round(255 * Math.pow(v / 255, power)));
      for (let o = 0; o < px.length; o += 4) { px[o] = to[px[o]]; px[o + 1] = to[px[o + 1]]; px[o + 2] = to[px[o + 2]]; }
      g.putImageData(im, 0, 0);
      done(c.toDataURL('image/webp', 0.86));
    };
    img.onerror = () => done(false);
    img.src = dataUri;
  }
  // The vehicle booth's cut.
  function carShot(model, dataUri, bareUri) { cutShot(model, dataUri, bareUri, { W: 1920, H: 1080, w: 960, h: 540, quality: 0.86, done: 'carCropDone' }); }
  // The cut for furniture and peds (client/stage.lua). `out` is the finished picture's size.
  function stageShot(model, dataUri, bareUri, out) { cutShot(model, dataUri, bareUri, { W: 960, H: 540, w: out.w, h: out.h, quality: out.quality, fine: true, whole: out.whole === true, done: 'stageCutDone' }); }
  // Two shots of the same 16:9 view, with and without the subject, in front of a flat pink sheet.
  // What changed is the subject; the rest becomes clear.
  // `fine` is for thin things (flower stems, hair, chair legs) and glass: the outline is not
  // pulled in; instead a pixel is made as see-through as the share of the sheet's pink in it.
  function cutShot(model, dataUri, bareUri, o0) {
    const W = o0.W, H = o0.H, fine = o0.fine === true;
    let x0 = W, y0 = H, x1 = -1, y1 = -1;
    const load = (src) => new Promise((ok, no) => { const i = new Image(); i.onload = () => ok(i); i.onerror = no; i.src = src; });
    const draw = (img) => {
      const c = document.createElement('canvas'); c.width = W; c.height = H;
      const g = c.getContext('2d', { willReadFrequently: true }); g.drawImage(img, 0, 0, W, H);
      return { c, g, im: g.getImageData(0, 0, W, H) };
    };
    Promise.all([load(dataUri), load(bareUri)]).then(([a, b]) => {
      const A = draw(a), B = draw(b), px = A.im.data, bare = B.im.data, gain = [1, 1, 1];
      for (let k = 0; k < 3; k++) {   // match the bare shot's brightness to the first, from the frame's edge
        const r = [];
        for (let x = 0; x < W; x += 2) for (const y of [0, 1, H - 2, H - 1]) { const o = (y * W + x) * 4; r.push((px[o + k] + 4) / (bare[o + k] + 4)); }
        for (let y = 0; y < H; y += 2) for (const x of [0, 1, W - 2, W - 1]) { const o = (y * W + x) * 4; r.push((px[o + k] + 4) / (bare[o + k] + 4)); }
        r.sort((p, q) => p - q); gain[k] = r[r.length >> 1];
      }
      const al = new Uint8ClampedArray(W * H);
      for (let i = 0, o = 0; i < W * H; i++, o += 4) {
        const d = Math.abs(px[o] - bare[o] * gain[0]) + Math.abs(px[o + 1] - bare[o + 1] * gain[1]) + Math.abs(px[o + 2] - bare[o + 2] * gain[2]);
        al[i] = Math.max(0, Math.min(255, (d - 34) * 6));
      }
      for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
        const i = y * W + x;
        let v = al[i];
        if (v > 0) {   // a speck with no solid neighbours is noise, not the vehicle
          let n = 0;
          for (let dy = -1; dy <= 1; dy++) for (let dx = -1; dx <= 1; dx++) { const yy = y + dy, xx = x + dx; if (yy >= 0 && yy < H && xx >= 0 && xx < W && al[yy * W + xx] > 128) n++; }
          if (n < 3) v = 0;
        }
        al[i] = v;
      }
      // The sea far below glints differently in the two shots. Those are small separate patches;
      // the vehicle is the big one. Keep the biggest patch and any at least a tenth of its size.
      const lab = new Int32Array(W * H), sizes = [0], stack = [];
      for (let s = 0; s < W * H; s++) {
        if (al[s] <= 128 || lab[s]) continue;
        const id = sizes.length; let n = 0; lab[s] = id; stack.push(s);
        while (stack.length) {
          const p = stack.pop(); n++;
          const x = p % W, y = (p - x) / W;
          for (let dy = -2; dy <= 2; dy++) for (let dx = -2; dx <= 2; dx++) {
            const xx = x + dx, yy = y + dy;
            if (xx < 0 || yy < 0 || xx >= W || yy >= H) continue;
            const t = yy * W + xx;
            if (al[t] > 128 && !lab[t]) { lab[t] = id; stack.push(t); }
          }
        }
        sizes.push(n);
      }
      let big = 0;
      for (let i = 1; i < sizes.length; i++) if (sizes[i] > big) big = sizes[i];
      let kept = 0;
      for (let i = 0; i < W * H; i++) {
        let v = al[i];
        if (v > 0) {
          let id = lab[i];
          if (!id) {   // a soft edge pixel: it belongs to a solid neighbour's patch
            const x = i % W, y = (i - x) / W;
            for (let dy = -2; dy <= 2 && !id; dy++) for (let dx = -2; dx <= 2 && !id; dx++) { const xx = x + dx, yy = y + dy; if (xx >= 0 && yy >= 0 && xx < W && yy < H) id = lab[yy * W + xx]; }
          }
          if (!id || sizes[id] < big / (fine && !o0.whole ? 200 : 10)) v = 0;
          // the stage frames its subject in the middle: what sits far to the side is a message on screen
          if (fine && Math.abs(i % W - W / 2) > H * 0.55) v = 0;
        }
        al[i] = v;
      }
      // The sheet's colour bleeds into the vehicle's outline. Two steps take it off: the outline
      // is pulled in by one pixel, and the pixels next to the new outline lose any of the
      // sheet's pink (red and blue both well above green).
      const sheet = Math.max(40, Math.min(bare[0] * gain[0], bare[2] * gain[2]) - bare[1] * gain[1]);   // how pink the bare sheet is
      const fin = new Uint8ClampedArray(W * H);
      for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
        const i = y * W + x;
        let m = al[i];
        if (m > 0 && !fine) for (let dy = -1; dy <= 1 && m > 0; dy++) for (let dx = -1; dx <= 1; dx++) {
          const xx = x + dx, yy = y + dy;
          const n = (xx < 0 || yy < 0 || xx >= W || yy >= H) ? 0 : al[yy * W + xx];
          if (n < m) m = n;
        }
        fin[i] = m;
      }
      // Narrow gaps, as between fingers, are too blurred to read as bare sheet, but they are still
      // mostly its pink. They count as outline too.
      const gap = new Uint8Array(W * H);
      if (fine) for (let i = 0, o = 0; i < W * H; i++, o += 4) if (Math.min(px[o], px[o + 2]) - px[o + 1] > sheet * 0.42) gap[i] = 1;
      for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
        const i = y * W + x, v = fin[i], o = i * 4;
        px[o + 3] = v;
        if (v === 0) continue;
        let edge = false;
        for (let dy = -3; dy <= 3 && !edge; dy++) for (let dx = -3; dx <= 3; dx++) {
          const xx = x + dx, yy = y + dy;
          if (xx < 0 || yy < 0 || xx >= W || yy >= H || fin[yy * W + xx] === 0 || gap[yy * W + xx]) { edge = true; break; }
        }
        // Beside the outline any pink goes. Further in, only what is the sheet's own hue (red
        // and blue near equal, green far below): the sheet seen through glass. No booth paint
        // has that hue, so paint is left alone.
        const spill = Math.min(px[o], px[o + 2]) - px[o + 1];
        if (fine) {
          const top = Math.max(px[o], px[o + 2]);
          if (edge ? spill > 8 : (spill > 0.72 * top && Math.abs(px[o] - px[o + 2]) < 0.12 * top)) {
            const clear = 1 - Math.min(1, spill / sheet);
            px[o + 3] = Math.round(v * clear);
            for (let k = 0; k < 3; k++) px[o + k] = clear < 0.05 ? 0 : (px[o + k] - bare[o + k] * gain[k] * (1 - clear)) / clear;
            const rest = Math.min(px[o], px[o + 2]) - px[o + 1];   // what pink is still left beside the outline
            if (edge && rest > 0) { px[o] -= rest; px[o + 2] -= rest; }
          }
        } else if (edge ? spill > 12 : (spill > 24 && Math.abs(px[o] - px[o + 2]) < 0.3 * Math.max(px[o], px[o + 2]))) {
          px[o] -= spill; px[o + 2] -= spill;
        }
        if (v > 128) {
          kept++;
          if (x < x0) x0 = x; if (x > x1) x1 = x; if (y < y0) y0 = y; if (y > y1) y1 = y;
        }
      }
      if (big / (W * H) < (fine ? 0.0006 : 0.004) || x1 <= x0 || y1 <= y0) { post(o0.done, { model, empty: true, why: `biggest patch ${big} px of ${W * H}, ${sizes.length - 1} patches, shots ${a.width}x${a.height} and ${b.width}x${b.height}` }); return; }
      A.g.putImageData(A.im, 0, 0);
      // The subject wherever it sat in the shot, moved to the middle of the finished picture and
      // sized to fill it, so every one sits the same way in a list.
      const OW = o0.w, OH = o0.h,bw = x1 - x0 + 1, bh = y1 - y0 + 1;
      const k = Math.min(OW * 0.92 / bw, OH * 0.88 / bh, 1.25);
      const oc = document.createElement('canvas'); oc.width = OW; oc.height = OH;
      const og = oc.getContext('2d'); og.imageSmoothingQuality = 'high';
      og.drawImage(A.c, x0, y0, bw, bh, (OW - bw * k) / 2, (OH - bh * k) / 2, bw * k, bh * k);
      const out = oc.toDataURL('image/webp', o0.quality);
      post(o0.done, { model, b64: out.slice(out.indexOf(',') + 1) });
    }).catch(() => post(o0.done, { model, b64: false }));
  }
  function hiddenButton() {
    const n = Object.keys(S.hidden).length;
    if (!S.lib || S.src !== 'decorate' || (!n && !S.showHidden)) return '';
    return `<button class="btn${S.showHidden ? ' on' : ''}" data-a="toggleHidden"><i class="fa-solid fa-eye-slash"></i>&nbsp;${S.showHidden ? 'Back to the list' : 'Hidden · ' + n.toLocaleString('en-US')}</button>`;
  }
  function loadThumbs() { return post('thumbs').then((t) => { if (t && typeof t === 'object' && !Array.isArray(t)) { S.thumbs = obj(t.thumbs); S.hidden = obj(t.hidden); } if (S.shown && S.tab === 'place') render(true); }); }
  /* ---------- who can go in: one editor for doors, rooms and new rooms ---------- */
  const accCopy = (a) => {
    a = obj(a);
    return { open: a.open !== false && !(a.staff || Object.keys(obj(a.groups)).length || (a.items || []).length || (a.characters || []).length || a.passcode),
             staff: !!a.staff, groups: Object.assign({}, obj(a.groups)), items: Array.isArray(a.items) ? a.items.slice() : [],
             characters: Array.isArray(a.characters) ? a.characters.slice() : [], passcode: a.passcode || '' };
  };
  const pickLabel = (name) => { const j = S.pickers && S.pickers.jobs.find((x) => x.name === name); return j ? j.label : name; };
  const itemLabel = (name) => { const i = S.pickers && S.pickers.items.find((x) => x.name === name); return i ? i.label : name; };
  function accessSummary(a) {
    a = obj(a);
    if (a.open !== false && !(a.staff || Object.keys(obj(a.groups)).length || (a.items || []).length || (a.characters || []).length)) return 'Everyone';
    const parts = [];
    Object.keys(obj(a.groups)).forEach((g) => parts.push(`${pickLabel(g)} ${a.groups[g]}+`));
    (a.items || []).forEach((i) => parts.push('key: ' + itemLabel(i)));
    if ((a.characters || []).length) parts.push(a.characters.length + ' named');
    if (a.staff) parts.push('staff');
    return parts.join(', ') || 'Locked to everyone';
  }
  function accessHtml(key, withPasscode) {
    const a = S.acc[key];
    const jobs = (S.pickers && S.pickers.jobs) || [], items = (S.pickers && S.pickers.items) || [];
    let h = `<span class="lbl">Who can go in</span><div class="chips inl">
      <button class="chip${a.open ? ' on' : ''}" data-a="accOpen" data-k="${esc(key)}">Everyone</button>
      <button class="chip${!a.open ? ' on' : ''}" data-a="accLimit" data-k="${esc(key)}">Only some people</button></div>`;
    if (a.open) return h;
    const rows = Object.keys(a.groups).map((g) => {
      const j = jobs.find((x) => x.name === g);
      const opts = (j ? j.grades : [{ level: a.groups[g], name: '' }]).map((gr) => `<option value="${gr.level}"${gr.level === a.groups[g] ? ' selected' : ''}>${gr.level}${gr.name ? ' · ' + esc(gr.name) : ''} and up</option>`).join('');
      return `<div class="look"><span class="ln">${esc(pickLabel(g))}<small>${esc(g)}</small></span><select class="sel" data-a="accGrade" data-k="${esc(key)}" data-g="${esc(g)}">${opts}</select><button data-a="accDelGroup" data-k="${esc(key)}" data-g="${esc(g)}">Remove</button></div>`;
    }).join('');
    h += `<span class="lbl">Jobs and gangs</span><div class="looks">${rows}</div>
      <div class="addrow"><input list="dl-jobs" id="acc-job-${esc(key)}" placeholder="Type a job or gang, then Add"><button class="btn" data-a="accAddGroup" data-k="${esc(key)}">Add</button></div>
      <datalist id="dl-jobs">${jobs.map((j) => `<option value="${esc(j.name)}">${esc(j.label)} (${j.kind})</option>`).join('')}</datalist>`;
    h += `<span class="lbl">Key items</span><div class="chips inl">${a.items.map((i) => `<button class="chip on" data-a="accDelItem" data-k="${esc(key)}" data-i="${esc(i)}">${esc(itemLabel(i))} ✕</button>`).join('') || '<span class="hint2">None</span>'}</div>
      <div class="addrow"><input list="dl-items" id="acc-item-${esc(key)}" placeholder="Type an item, then Add"><button class="btn" data-a="accAddItem" data-k="${esc(key)}">Add</button></div>
      <datalist id="dl-items">${items.map((i) => `<option value="${esc(i.name)}">${esc(i.label)}</option>`).join('')}</datalist>`;
    h += `<span class="lbl">Named people (citizen IDs, with commas)</span><div class="addrow"><input id="acc-chars-${esc(key)}" value="${esc(a.characters.join(', '))}" placeholder="ABC12345, XYZ67890" data-a2="accChars" data-k="${esc(key)}"></div>`;
    h += `<div class="chips inl"><button class="chip${a.staff ? ' on' : ''}" data-a="accStaff" data-k="${esc(key)}">Staff can always go in</button></div>`;
    if (withPasscode) h += `<span class="lbl">Passcode (optional, letters and numbers)</span><div class="addrow"><input id="acc-pass-${esc(key)}" value="${esc(a.passcode)}" maxlength="12" data-a2="accPass" data-k="${esc(key)}"></div>`;
    return h;
  }
  function readAccessInputs(key) {
    const a = S.acc[key]; if (!a) return;
    const c = document.getElementById('acc-chars-' + key); if (c) a.characters = c.value.split(',').map((x) => x.trim()).filter(Boolean);
    const pw = document.getElementById('acc-pass-' + key); if (pw) a.passcode = pw.value.trim();
  }
  function accessOut(key) { readAccessInputs(key); const a = S.acc[key]; return a.open ? { open: true } : { open: false, staff: a.staff, groups: a.groups, items: a.items, characters: a.characters, passcode: a.passcode || undefined }; }
  function loadPickers() {
    if (S.pickers && S.pickers.jobs.length && S.pickers.items.length) return Promise.resolve();   // retry until both lists loaded
    return post('doorPickers').then((r) => { S.pickers = { jobs: Array.isArray(r && r.jobs) ? r.jobs : [], items: Array.isArray(r && r.items) ? r.items : [] }; });
  }
  // keep what was typed (citizen IDs, passcode, and the door number boxes) before a redraw
  function keepTyped(key, it) {
    readAccessInputs(key);
    if (it && it.door) {
      const auto = document.getElementById('door-auto'), dist = document.getElementById('door-dist');
      if (auto) it.autolock = Number(auto.value) || 0;
      if (dist) it.maxDistance = Number(dist.value) || 2;
      const orig = S.doors.find((d) => d.id === it.id);
      if (orig) { orig.state = it.state; orig.lockpick = it.lockpick; orig.autolock = it.autolock; orig.maxDistance = it.maxDistance; }
    }
  }
  function rerenderAccess(key) {
    select(S.sel, true, true);
  }
  function loadPieces() {
    return post('pieces').then((r) => { S.pieces = (r && r.ok && Array.isArray(r.pieces)) ? r.pieces : []; if (S.tab === 'place' && S.src === 'pieces') render(true); });
  }
  function setSrc(src) {
    S.src = src;
    if (src === 'decorate') S.chip.lib = 'all';
    q.value = '';   // a button shows its list, not the last search
    if (src !== 'pieces') { keep('dps-studio-src', src); post('highlight', { id: -1 }); }
    if (src === 'pieces') loadPieces();
    render(false);
  }
  function previewSoon(model) {
    clearTimeout(S.shellTimer);
    if (model === S.pv) return;   // already showing (for example after walking it)
    S.shellTimer = setTimeout(() => { S.pv = null; post('shell', { model }).then((r) => {
      if (r && r.ok) S.pv = model;
      else if (r && r.err) toast(r.err, true);   // no err: a newer pick replaced it
    }); }, 220);
  }

  /* ---------- actions ---------- */
  async function act(a, el) {
    const it = S.items[S.sel], t = S.tab;
    log(`pressed ${a} on ${t}${S.pick ? `, making ${S.pick.name}, step ${S.pick.step || 2}` : ''}`);
    switch (a) {
      case 'pickCancel': S.pick = null; post('pickCancel'); render(true); return;
      case 'newRoom': {
        let name;
        const v = await ask('New room at my spot', 'Stand at the door, facing it. Everyone can go in. You can change that later in the room.', [
          { label: 'Short name: letters, numbers, - or _', ph: 'greenroom', max: 32 }, { label: 'Door words players read', ph: 'Green Room', max: 40 }], 'Pick a shell',
        async (vals, closed) => {
          const r = await post('roomNew', { name: vals[0], label: vals[1], access: { open: true } });
          if (closed()) { if (r && r.ok) post('pickCancel'); return null; }
          if (!r || !r.ok) return (r && r.err) || 'That did not work';
          name = r.name; return null;
        });
        if (!v) return;
        S.pick = { name, label: v[1], step: 3 };
        S.shellSrc = 'shells'; S.q.shells = ''; S.chip.shells = S.chip.ipls = 'all'; S.iplCar = false;
        if (S.tab === 'shells') q.value = '';
        setTab('shells'); return;
      }
      case 'decorate': if (!it) return; S.here = it.name; post('decorate', { name: it.name }).then((r) => { if (result(r)) setTab('place'); }); return;
      case 'decorateRoom': { const n = el.dataset.n; S.here = n; post('decorate', { name: n }).then((r) => { if (result(r)) setTab('place'); }); return; }
      case 'goIn': case 'goDoor': post('roomGo', { name: it.name, inside: a === 'goIn' }).then((r) => result(r)); return;
      case 'lookShow': post('lookSwitch', { name: it.name, id: el.dataset.id }).then((r) => { if (result(r, 'Everyone now sees this look')) load(); }); return;
      case 'lookRename': {
        const l = it.looks.find((x) => String(x.id) === el.dataset.id);
        const v = await ask('Rename look', '', [{ label: 'Look name', value: l ? l.name : '', max: 30 }]); if (!v) return;
        post('lookRename', { name: it.name, id: el.dataset.id, look: v[0] }).then((r) => { if (result(r, 'Renamed')) load(); }); return;
      }
      case 'lookDelete': {
        if (!await confirmBox('Remove look', 'The look goes to History, so it can be put back.', 'Remove')) return;
        post('lookDelete', { name: it.name, id: el.dataset.id }).then((r) => { if (result(r, 'Removed')) load(); }); return;
      }
      case 'lookNewCopy': case 'lookNewEmpty': {
        const v = await ask(a === 'lookNewCopy' ? 'New look from this one' : 'New empty look', 'The new look shows straight away. The old one is kept.', [{ label: 'Look name', ph: 'Halloween', max: 30 }]); if (!v) return;
        post('lookNew', { name: it.name, look: v[0], copy: a === 'lookNewCopy' }).then((r) => { if (result(r, 'Look made')) load(); }); return;
      }
      case 'label': {
        const v = await ask('Change door words', '', [{ label: 'Door words players read', value: it.label, max: 40 }]); if (!v) return;
        post('roomLabel', { name: it.name, label: v[0] }).then((r) => { if (result(r, 'Saved')) load(); }); return;
      }
      case 'door': {
        if (!await confirmBox('Move the door to me', `The door of ${it.label} moves to where you stand now, facing your way. The room and its looks come with it.`, 'Move it')) return;
        post('roomDoor', { name: it.name }).then((r) => { if (result(r, 'Door moved')) load(); }); return;
      }
      case 'redo': {
        if (!await confirmBox('Change shell or way out', 'Pick a shell and mark the way out again. With the same shell every look stays. A different shell starts with one empty look, and the old room stays in History.', 'Go on')) return;
        const r = await post('roomNew', { name: it.name, label: it.label, keepDoor: true });
        if (!result(r)) return;
        S.pick = { name: it.name, label: it.label, step: 2, redo: true }; setTab('rooms'); return;
      }
      case 'copy': {
        const v = await ask('Copy room to my spot', 'A new door where you stand, with the same shell and every look.', [
          { label: 'Short name', ph: it.name + '2', max: 32 }, { label: 'Door words players read', value: it.label, max: 40 }], 'Copy');
        if (!v) return;
        post('roomCopy', { name: it.name, newName: v[0], label: v[1] }).then((r) => { if (result(r, 'Copied')) load(); }); return;
      }
      case 'delete': {
        if (!await confirmBox('Remove room', `${it.label} goes away for everyone. It stays in History and can be put back.`, 'Remove')) return;
        post('roomDelete', { name: it.name }).then((r) => { if (result(r, 'Removed')) load(); }); return;
      }
      case 'edit': case 'showPieces': S.swap = null; setSrc('pieces'); return;
      case 'pointClick': S.swap = null; post('edit').then((r) => result(r)); return;
      case 'pieceUndo': post('pieceUndo').then((r) => { if (result(r, r && r.ok ? 'Undone: ' + String(r.what).toLowerCase() : '') && S.src === 'pieces') loadPieces(); }); return;
      case 'swapCancel': S.swap = null; render(true); return;
      case 'accOpen': case 'accLimit': { const k = el.dataset.k; keepTyped(k, it); S.acc[k].open = a === 'accOpen'; rerenderAccess(k); return; }
      case 'accStaff': { const k = el.dataset.k; keepTyped(k, it); S.acc[k].staff = !S.acc[k].staff; rerenderAccess(k); return; }
      case 'accAddGroup': {
        const k = el.dataset.k, inp = document.getElementById('acc-job-' + k), v = inp ? inp.value.trim() : '';
        let j = S.pickers && S.pickers.jobs.find((x) => x.name === v || x.label.toLowerCase() === v.toLowerCase());
        if (!j && (!S.pickers || !S.pickers.jobs.length) && /^[\w-]+$/.test(v)) j = { name: v, grades: [{ level: 0 }] };   // list did not load: take the typed name
        if (!j) { toast('Pick a job or gang from the list', true); return; }
        keepTyped(k, it); S.acc[k].groups[j.name] = (j.grades[0] || { level: 0 }).level; rerenderAccess(k); return;
      }
      case 'accDelGroup': { const k = el.dataset.k; keepTyped(k, it); delete S.acc[k].groups[el.dataset.g]; rerenderAccess(k); return; }
      case 'accAddItem': {
        const k = el.dataset.k, inp = document.getElementById('acc-item-' + k), v = inp ? inp.value.trim() : '';
        let i = S.pickers && S.pickers.items.find((x) => x.name === v || x.label.toLowerCase() === v.toLowerCase());
        if (!i && (!S.pickers || !S.pickers.items.length) && /^[\w-]+$/.test(v)) i = { name: v };
        if (!i) { toast('Pick an item from the list', true); return; }
        keepTyped(k, it); if (!S.acc[k].items.includes(i.name)) S.acc[k].items.push(i.name); rerenderAccess(k); return;
      }
      case 'accDelItem': { const k = el.dataset.k; keepTyped(k, it); S.acc[k].items = S.acc[k].items.filter((x) => x !== el.dataset.i); rerenderAccess(k); return; }
      case 'doorLock': if (it && it.door) { keepTyped('door:' + it.id, it); it.state = Number(it.state) === 1 ? 0 : 1; keepTyped('door:' + it.id, it); select(S.sel, true, true); } return;
      case 'doorPick': if (it && it.door) { keepTyped('door:' + it.id, it); it.lockpick = !it.lockpick; keepTyped('door:' + it.id, it); select(S.sel, true, true); } return;
      case 'doorSave': {
        if (!it || !it.door) return;
        const auto = document.getElementById('door-auto'), dist = document.getElementById('door-dist');
        const f = { access: accessOut('door:' + it.id), state: Number(it.state) === 1, lockpick: !!it.lockpick,
                    autolock: auto ? Number(auto.value) || 0 : undefined, maxDistance: dist ? Number(dist.value) || 2 : undefined };
        post('doorSave', { id: it.id, f }).then((r) => { if (result(r, 'Door saved')) { delete S.acc['door:' + it.id]; load('doors'); } }); return;
      }
      case 'doorGo': if (it && it.door && it.coords) post('doorGo', it.coords); return;
      case 'doorRemove': {
        if (!it || !it.door) return;
        if (!await confirmBox('Remove door', `${it.name} leaves the lock system. A copy is kept in History, so it can be put back.`, 'Remove')) return;
        post('doorRemove', { id: it.id }).then((r) => { if (result(r, 'Removed. History can put it back.')) setTimeout(() => load('doors'), 400); }); return;
      }
      case 'doorNew': {
        const v = await ask('New door', 'Name it, then look at the door in the game and left click it. Set who can open it afterwards, here in Doors.', [{ label: 'Door name', ph: 'City Hall front', max: 40 }], 'Pick the door');
        if (!v) return;
        post('doorNew', { name: v[0], access: { open: true }, locked: false }).then((r) => result(r)); return;
      }
      case 'doorRestore': if (it) post('doorRestore', { id: it.id }).then((r) => { if (result(r, 'Door put back')) load(); }); return;
      case 'roomAccessSave': {
        if (!it || !it.name) return;
        post('roomAccess', { name: it.name, access: accessOut('room:' + it.name) }).then((r) => { if (result(r, 'Saved')) { delete S.acc['room:' + it.name]; load(); } }); return;
      }
      case 'useShell': case 'leadShell': if (S.pick) S.pick.step = 3; S.shellSrc = 'shells'; S.q.shells = ''; S.chip.shells = 'all'; setTab('shells'); return;
      case 'useIpl': case 'leadIpl': if (S.pick) S.pick.step = 3; S.shellSrc = 'ipls'; S.q.shells = ''; S.chip.ipls = 'all'; S.iplCar = false; post('previewStop'); S.pv = null; setTab('shells'); return;
      case 'usePlace': case 'leadPlace': if (S.pick) S.pick.step = 3; post('placeWalk').then((r) => { if (!result(r) && S.pick) { S.pick.step = 2; render(true); } }); return;
      case 'pickBack': {   // one step back, never out of the whole room without asking
        if (!S.pick) return;
        if ((S.pick.step || 2) >= 3) { S.pick.step = 2; post('previewStop'); S.pv = null; setTab('rooms'); return; }
        if (!S.pick.redo) {   // the first step again: the name, filled in. The door stays where it is
          let name;
          const v = await ask('Name of the room', 'The door stays where you marked it.', [
            { label: 'Short name: letters, numbers, - or _', value: S.pick.name, max: 32 }, { label: 'Door words players read', value: S.pick.label, max: 40 }], 'Next',
          async (vals) => {
            const r = await post('roomName', { name: vals[0], label: vals[1] });
            if (!r || !r.ok) return (r && r.err) || 'That did not work';
            name = r.name; return null;
          });
          if (v) { if (S.pick) Object.assign(S.pick, { name, label: v[1] }); render(true); return; }
        }
        if (!await confirmBox('Stop making this room?', `${S.pick.label} is not saved yet. Stop and forget it?`, 'Stop')) return;
        return act('pickCancel');
      }
      case 'iplGo': {
        if (!it || !it.ipl) return;
        const owner = S.pick && takenBy(it.export);
        if (owner) return result({ ok: false, err: `Taken by ${owner.label}. Pick another interior.` });
        post('iplVisit', { export: it.export, style: styleOf(it.export) }); return;
      }
      case 'iplPreset': {
        if (!it || !it.ipl) return;
        const st = styleOf(it.export); st.preset = el.dataset.v;
        post('iplStyle', { export: it.export, style: st }); select(S.sel, true, true); return;
      }
      case 'iplOpt': {
        if (!it || !it.ipl) return;
        const st = styleOf(it.export), g = el.dataset.g, o = el.dataset.o;
        st.on = obj(st.on); st.choice = obj(st.choice);
        if (el.dataset.k === 'many') { st.on[g] = obj(st.on[g]); if (st.on[g][o]) delete st.on[g][o]; else st.on[g][o] = true; }
        else if (o) st.choice[g] = o; else delete st.choice[g];
        post('iplStyle', { export: it.export, style: st }); select(S.sel, true, true); return;
      }
      case 'restyle': {
        if (!it || it.kind !== 'ipl') return;
        S.styling = { name: it.name, label: it.label, export: it.ipl };
        const base = JSON.parse(JSON.stringify(it.style || {}));
        const on = obj(base.on); Object.keys(on).forEach((g) => { on[g] = obj(on[g]); });
        S.iplStyle[it.ipl] = { preset: base.preset || 'default', choice: obj(base.choice), on };
        S.shellSrc = 'ipls'; q.value = ''; S.q.shells = ''; S.chip.ipls = 'all'; S.iplCar = false;
        setTab('shells');
        setTimeout(() => { const i = S.items.findIndex((x) => x.export === it.ipl); if (i >= 0) select(i, true); }, 60);
        return;
      }
      case 'saveStyle': {
        if (!S.styling) return;
        const st = styleOf(S.styling.export);
        post('roomStyle', { name: S.styling.name, style: st }).then((r) => { if (result(r, 'Style saved. Everyone inside sees it now.')) { S.styling = null; render(true); } });
        return;
      }
      case 'stylingCancel': S.styling = null; render(true); return;
      case 'booth': {
        let list = boothList();
        // the first run of a new set is a test of ten, to check the pictures look right
        const first = !S.lib.groups.some((g) => g.items.some((x) => x.src === '4bit_props_picnic' && S.thumbs[x.m]));
        if (first) list = list.slice(0, 10);
        const mins = Math.ceil(list.length * 5 / 60);
        const text = first
          ? 'First run: 10 pieces as a test, about a minute. Then look at their pictures in the list. If they look right, press Take photos again for the rest.'
          : `${list.length.toLocaleString('en-US')} pieces still need a picture, about ${mins} minutes. The panel closes and the booth runs on its own. Leave the game running. Backspace stops it, and it carries on next time.`;
        if (!await confirmBox('Photo booth', text, 'Start')) return;
        post('booth', { models: list }).then((r) => result(r)); return;
      }
      case 'pedBooth': {
        if (!S.peds || !S.peds.need.length) return;
        const first = S.peds.have === 0;
        const list = first ? S.peds.need.slice(0, 5) : S.peds.need;   // first run is a test of five
        const mins = Math.ceil(list.length * 6 / 60);
        const text = first
          ? 'First run: 5 peds as a test, under a minute. If their pictures look right, press Ped photos again for the rest.'
          : `${list.length.toLocaleString('en-US')} peds still need a picture, about ${mins} minutes. The panel closes and the booth runs on its own. Leave the game running. Backspace stops it, and it carries on next time.`;
        if (!await confirmBox('Ped booth', text, 'Start')) return;
        post('pedBooth', { models: list }).then((r) => result(r)); return;
      }
      case 'shellPic': {
        const box = el.closest('.det'), big = box && box.querySelector('.shot'), small = el.querySelector('img');
        if (!big || !small) return;
        big.src = small.src;
        box.querySelectorAll('.shots button').forEach((b) => b.classList.toggle('on', b === el));
        return;
      }
      case 'shellCheck': {
        const { list } = checkNeed();
        if (!list.length) return;
        const mins = Math.ceil(list.length * 5 / 60);
        const text = `${list.length.toLocaleString('en-US')} shells, about ${mins} minutes. The panel closes, and you are stood in each shell to see if the floor holds. Leave the game running. Backspace stops it, and it carries on next time.`;
        if (!await confirmBox('Check shells', text, 'Start')) return;
        post('shellCheck', { models: list }).then((r) => result(r)); return;
      }
      case 'doorFind': {
        const list = doorBatch();
        if (!list.length) return;
        const text = `${list.length} shells. The panel closes and you stand in each one, in front of the best guess, marked in orange. E takes it, the arrow keys show the next guess, and Enter takes the spot you stand on. Backspace stops.`;
        if (!await confirmBox('Find front doors', text, 'Start')) return;
        post('doorFind', { models: list }).then((r) => result(r)); return;
      }
      case 'placeBooth': {
        const P = S.shellPics && S.shellPics.places;
        if (!P) return;
        const text = P.first && P.rooms > 10
          ? `First run, as a test: 10 game interiors and ${P.fronts} street doors. The panel closes and the camera goes to each one. Backspace stops it. Then look at them on the real estate screen.`
          : `${P.rooms} interiors and ${P.fronts} street doors still need pictures. The panel closes and the booth runs on its own. Leave the game running. Backspace stops it, and it carries on next time.`;
        if (!await confirmBox('Interior and street photos', text, 'Start')) return;
        post('placeBooth').then((r) => result(r)); return;
      }
      case 'shellBooth': {
        const need = shellNeed();
        if (!need.length) return;
        const first = Object.keys(S.shellPics.have).length === 0;
        const test = need.filter((m) => SHELL_TEST.includes(m));
        const list = first ? (test.length ? test : need.slice(0, 10)) : need;
        const text = first
          ? `First run: ${list.length} shells as a test, a few minutes. The panel closes and the camera goes inside each one. Backspace stops it. Then look at their pictures here.`
          : `${list.length.toLocaleString('en-US')} shells still need pictures. The panel closes and the booth runs on its own. Leave the game running. Backspace stops it, and it carries on next time.`;
        if (!await confirmBox('Shell photos', text, 'Start')) return;
        post('shellBooth', { models: list }).then((r) => result(r)); return;
      }
      case 'carBooth': {
        if (!S.cars || !S.cars.need.length) return;
        const first = S.cars.have === 0;
        const list = first ? S.cars.need.slice(0, 5) : S.cars.need;   // first run is a test of five
        const mins = Math.ceil(list.length * 4 / 60);
        const text = first
          ? 'First run: 5 vehicles as a test, under a minute. Then look at their pictures. If they look right, press Vehicle photos again for the rest.'
          : `${list.length.toLocaleString('en-US')} vehicles still need a picture, about ${mins} minutes. The panel closes and the booth runs on its own. Leave the game running. Backspace stops it, and it carries on next time.`;
        if (!await confirmBox('Vehicle booth', text, 'Start')) return;
        post('carBooth', { models: list }).then((r) => result(r)); return;
      }
      case 'hide': if (it && it.lib) post('hide', { model: it.object, on: true }).then((r) => { if (result(r, 'Hidden from Place for every admin')) { S.hidden[it.object] = 'hand'; render(true); } }); return;
      case 'unhide': if (it && it.lib) post('hide', { model: it.object, on: false }).then((r) => { if (result(r, 'Back in Place')) { delete S.hidden[it.object]; render(true); } }); return;
      case 'toggleHidden': S.showHidden = !S.showHidden; S.sel = -1; S.open = false; render(true); return;
      case 'pieceMove': if (it && it.piece) post('pieceMove', { id: it.id }).then((r) => result(r)); return;
      case 'pieceRemove': if (it && it.piece) post('pieceRemove', { id: it.id }).then((r) => { if (result(r, 'Removed. History can put it back.')) loadPieces(); }); return;
      case 'openFound': if (it) { const want = keyOf(it); S.shellSrc = it.ipl ? 'ipls' : 'shells'; S.q.shells = q.value; setTab('shells'); setTimeout(() => { const i = S.items.findIndex((x) => keyOf(x) === want); if (i >= 0) select(i, true); }, 60); } return;
      case 'place': if (it && S.here) (S.swap ? post('swapWith', { id: S.swap.id, model: it.object }) : post('place', { model: it.object })).then((r) => result(r)); return;
      case 'walk': post('walk'); return;
      case 'stop': clearTimeout(S.shellTimer); S.pv = null; post('previewStop'); return;
      case 'copyName': if (it) copy(it.object || it.model || it.name); return;
      case 'copyHash': if (it && it.hash) copy(String(it.hash)); return;
      case 'copyV3': case 'copyV4': copy(el.dataset.v); return;
      /* ---- voices: the library of dps-voice ---- */
      case 'voicePlay': if (it) post('voicePlay', { id: it.pid ? it.line : it.id }).then((r) => result(r)); return;
      case 'voiceKeep': if (it) post('voiceKeep', { id: it.id }).then((r) => { if (result(r, 'Kept for good')) load('voices'); }); return;
      case 'voicePlace': if (it) post('voicePlace', { id: it.id }); return;
      case 'voiceUnplace': if (it) post('voiceUnplace', { id: it.pid }).then((r) => { if (result(r, 'Taken off')) load('voices'); }); return;
      case 'voiceLabels': {
        if (!it) return;
        const keys = ['who', 'type', 'mood', 'topic', 'area'];
        const names = { who: 'Who said it', type: 'Type of voice', mood: 'Mood', topic: 'Topic', area: 'Area' };
        const eg = { who: 'Sal Fontana', type: 'older New York man', mood: 'friendly', topic: 'greeting', area: 'Little Italy' };
        const v = await ask('Labels', 'Search and scripts find the line by these.', keys.map((k) => ({ label: names[k], value: it[k], ph: eg[k], required: false })), 'Save');
        if (!v) return;
        const labels = {}; keys.forEach((k, i) => { labels[k] = v[i]; });
        post('voiceLabels', { id: it.id, labels }).then((r) => { if (result(r, 'Labels saved')) load('voices'); }); return;
      }
      case 'voiceRemove': {
        if (!it || !await confirmBox('Remove this line', 'It is gone for good, and comes off every ped that has it. If someone says it again, it is paid for again.', 'Remove')) return;
        post('voiceRemove', { id: it.id }).then((r) => { if (result(r, 'Removed')) load('voices'); }); return;
      }
      case 'spotGo': if (it) post('spotGo', { x: it.x, y: it.y, z: it.z, h: it.h }); return;
      /* ---- portals (DPS 2026-11-12): buttons, not commands ---- */
      case 'portalNew': {
        const v = await ask('New portal', 'This saves ONE side, where you stand now, facing the way people should face when they arrive here. Then go to the other place by any means and add the other side from this tab.', [{ label: 'Name players read', ph: 'Cayo lift', max: 40 }], 'Save this side');
        if (!v) return;
        post('portalNew', { label: v[0] }).then((r) => { if (result(r, 'One side saved. Go to the other place, then come back to this tab.')) load('portals'); }); return;
      }
      case 'portalB': case 'portalA': {
        if (!it) return;
        const which = a === 'portalA' ? 'a' : 'b';
        if (it[which] && !await confirmBox('Move this side', `The ${which === 'a' ? 'first' : 'second'} side of ${it.label} moves to where you stand now, facing your way.`, 'Move it')) return;
        post('portalSet', { id: it.id, what: which, here: true }).then((r) => { if (result(r, it[which] ? 'Side moved' : it.label + ' is live. Walk up to it and press E.')) load('portals'); }); return;
      }
      case 'portalGoA': if (it) post('portalGo', it.a); return;
      case 'portalGoB': if (it && it.b) post('portalGo', it.b); return;
      case 'portalRename': {
        if (!it) return;
        const v = await ask('Rename portal', '', [{ label: 'Name players read', value: it.label, max: 40 }], 'Rename'); if (!v) return;
        post('portalSet', { id: it.id, what: 'label', value: v[0] }).then((r) => { if (result(r, 'Renamed')) load('portals'); }); return;
      }
      case 'portalWords': {
        if (!it) return;
        const v = await ask('Words on the prompts', 'Leave one empty to use Enter / Leave with the portal name.', [
          { label: 'At the first side', value: it.wordsA || '', ph: 'Enter ' + it.label, max: 40, required: false },
          { label: 'At the second side', value: it.wordsB || '', ph: 'Leave ' + it.label, max: 40, required: false }], 'Save');
        if (!v) return;
        post('portalSet', { id: it.id, what: 'wordsA', value: v[0] }).then(() => post('portalSet', { id: it.id, what: 'wordsB', value: v[1] })).then((r) => { if (result(r, 'Words saved')) load('portals'); }); return;
      }
      case 'portalCar': if (it) post('portalSet', { id: it.id, what: 'car', value: !it.car }).then((r) => { if (result(r, it.car ? 'On foot only' : 'Cars allowed')) load('portals'); }); return;
      case 'portalWho': if (it) post('portalWho', { id: it.id }); return;
      case 'portalOwner': if (it) post('portalOwner', { id: it.id }); return;
      case 'portalRemove': {
        if (!it || !await confirmBox('Remove portal', `${it.label} goes, both sides. It stays in History.`, 'Remove')) return;
        post('portalSet', { id: it.id, what: 'delete' }).then((r) => { if (result(r, 'Removed')) load('portals'); }); return;
      }
      /* ---- room tools as buttons (owner, managers, shell, extra doors) ---- */
      case 'roomOwner': case 'roomManage': case 'roomShell': case 'roomExitAdd': case 'roomExitRemove':
        if (it) post('roomTool', { name: it.name, tool: a }); return;
      case 'markSpot': {
        const v = await ask('Mark my spot', 'Saves where you stand now.', [{ label: 'Words (optional)', max: 80, required: false }], 'Mark'); if (!v) return;
        post('spotMark', { label: v[0] }).then(() => setTimeout(() => load('spots'), 400)); return;
      }
      case 'restore': {
        if (!await confirmBox('Put it back', it.summary, 'Put it back')) return;
        post('restore', { id: it.id }).then((r) => { if (result(r, 'Put back')) load(); }); return;
      }
      case 'doors': post('doors'); return;
    }
  }

  /* ---------- events ---------- */
  document.addEventListener('click', (e) => {
    const b = e.target.closest('[data-a]');
    if (b && (!modal.contains(b) || /^acc/.test(b.dataset.a))) { e.stopPropagation(); act(b.dataset.a, b); return; }
    const tbtn = e.target.closest('.mode'); if (tbtn) { setTab(tbtn.dataset.t); return; }
    const c = e.target.closest('.chip'); if (c && chips.contains(c)) {
      if (c.dataset.more) { S.allUses = !S.allUses; renderHead(); return; }
      if (c.dataset.k) { S.kind = c.dataset.k; render(false); return; }
      if (c.dataset.s) { setSrc(c.dataset.s); return; }
      if (c.dataset.im) { S.iplCar = !S.iplCar; S.chip.ipls = 'all'; q.value = ''; render(false); return; }
      if (S.tab === 'shells') q.value = '';   // a button shows its list, not the last search
      if (c.dataset.ss) { S.shellSrc = c.dataset.ss; if (S.shellSrc === 'ipls') post('previewStop'); S.pv = null; render(false); return; }
      if (S.tab === 'shells' && S.shellSrc === 'ipls') { S.chip.ipls = c.dataset.c; render(false); return; }
      S.chip[S.tab === 'place' && S.src !== 'housing' ? 'lib' : S.tab] = c.dataset.c; render(false); return;
    }
    const r = e.target.closest('.row'); if (r && list.contains(r) && !e.target.closest('.det')) { const i = +r.dataset.i; select(i, i === S.sel ? !S.open : true); }
  });
  document.addEventListener('change', (e) => {
    const sel = e.target.closest('select[data-a="accGrade"]'); if (!sel) return;
    const k = sel.dataset.k; if (S.acc[k]) S.acc[k].groups[sel.dataset.g] = Number(sel.value) || 0;
  });
  list.addEventListener('dblclick', (e) => { const r = e.target.closest('.row'); if (r && !e.target.closest('.det')) primary(); });
  list.addEventListener('error', (e) => { if (e.target.tagName === 'IMG') e.target.parentNode.innerHTML = '<i class="fa-solid fa-couch"></i>'; }, true);
  function closeModal() { if (!modal.hidden) { const n = modal.querySelector('#fno'); if (n) n.click(); else { modal.hidden = true; modal.innerHTML = ''; } } }
  // DPS 2026-10-18: leaving the menu drops a half-made room or style, so it opens fresh next time
  function leave() { closeModal(); if (S.pick) post('pickCancel'); clearTimeout(S.shellTimer); S.pv = null; S.pick = null; S.styling = null; S.open = false; post('close'); }
  $('#close').addEventListener('click', leave);
  $('#quit').addEventListener('click', async () => {
    if (!await confirmBox('Leave game', 'You go back to where you stood, then out to the FiveM menu. Anything not saved yet is lost.', 'Leave')) return;
    leave(); post('quit');
  });
  $('#fleet').addEventListener('click', () => post('fleet'));
  $('#portals').addEventListener('click', () => setTab('portals'));   // DPS 2026-11-12: the door button jumps to the Portals tab
  let qt = null; q.addEventListener('input', () => { clearTimeout(qt); qt = setTimeout(() => {
    qt = null; if (!q.value.trim()) S.kind = 'all';
    // making a room, before a choice is made: typing goes straight to the search over every place
    if (S.tab === 'rooms' && S.pick && (S.pick.step || 2) === 2 && q.value.trim()) { S.pick.step = 3; S.shellSrc = 'ipls'; S.chip.ipls = 'all'; S.iplCar = false; S.q.shells = q.value; q.value = ''; setTab('shells'); return; }
    render(false);
  }, 140); });
  q.addEventListener('focus', () => bar.classList.add('focus'));
  q.addEventListener('blur', () => bar.classList.remove('focus'));

  function primary() {
    const t = S.tab;
    if (t === 'rooms') return act('decorate');
    const at = S.items[S.sel], mine = tabOf(at);
    if (t === 'place') return act(S.src === 'pieces' ? 'pieceMove' : mine === 'shells' ? 'openFound' : 'place');
    if (t === 'shells') return act(mine === 'place' ? 'place' : at && at.ipl ? 'iplGo' : 'walk');
    if (t === 'portals') { const it = S.items[S.sel]; if (it && !it.b) return act('portalB'); return; }
    if (t === 'spots') { const it = S.items[S.sel]; if (it) copy(`vector4(${f2(it.x)}, ${f2(it.y)}, ${f2(it.z)}, ${Number(it.h || 0).toFixed(1)})`); return; }
    if (t === 'history') return select(S.sel, true);
    if (t === 'inspect') return act('copyName');
    if (t === 'voices') return act('voicePlay');
    if (t === 'doors') return S.open ? act('doorSave') : select(S.sel, true);
  }

  document.addEventListener('keydown', (e) => {
    if (app.hidden) return;
    // DPS 2026-10-20: the key that brought the panel back from the game must not act here too
    if (Date.now() < (S.calmUntil || 0) && (e.key === 'Escape' || e.key === 'Backspace' || e.key === 'Enter')) { e.preventDefault(); return; }
    if (!modal.hidden) { if (e.key === 'Escape') { e.preventDefault(); modal.querySelector('#fno') && modal.querySelector('#fno').click(); } return; }
    const ae = document.activeElement;
    const inBox = ae && ae !== q && /^(INPUT|TEXTAREA|SELECT)$/.test(ae.tagName);
    if (inBox) { if (e.key === 'Escape') { e.preventDefault(); ae.blur(); } return; }   // typing in a form box stays in the box
    const typing = ae === q;
    const onButton = document.activeElement && document.activeElement.tagName === 'BUTTON';
    if (e.key === 'Escape') {   // DPS 2026-10-18: one step back per press, like any menu
      e.preventDefault();
      if (typing && q.value) { q.value = ''; render(false); return; }
      if (S.pick) return act('pickBack');
      if (S.styling) return act('stylingCancel');
      if (S.swap && S.tab === 'place') return act('swapCancel');
      if (S.open) { S.open = false; render(true); list.focus(); return; }
      return leave();
    }
    if (onButton && (e.key === 'Enter' || e.key === ' ')) return;   // a focused button presses itself
    if (e.key === 'ArrowDown') { e.preventDefault(); select(S.sel + 1, S.tab === 'shells' ? undefined : S.open); if (typing) list.focus(); return; }
    if (e.key === 'ArrowUp') { e.preventDefault(); select(S.sel - 1, S.tab === 'shells' ? undefined : S.open); if (typing) list.focus(); return; }
    if (e.key === 'Enter') { e.preventDefault(); if (qt) { clearTimeout(qt); qt = null; render(false); } if (S.tab === 'rooms' && !S.open) select(S.sel, true); else primary(); return; }
    if (e.key === 'Tab') return;   // Tab walks through the buttons as normal
    if (typing) return;
    if (/^[1-9]$/.test(e.key)) { e.preventDefault(); setTab(TABS[Number(e.key) - 1]); return; }
    const k = e.key.toLowerCase();
    if (S.tab === 'shells') {
      if (k === 'arrowleft') { e.preventDefault(); return post('cam', { turn: -8 }); }
      if (k === 'arrowright') { e.preventDefault(); return post('cam', { turn: 8 }); }
      if (k === 'pageup') { e.preventDefault(); return post('cam', { tilt: 0.08 }); }
      if (k === 'pagedown') { e.preventDefault(); return post('cam', { tilt: -0.08 }); }
    }
    if (S.tab === 'rooms' && k === 'n') { e.preventDefault(); return act('newRoom'); }
    if (S.tab === 'place' && S.here && k === 'm') { e.preventDefault(); return act('pointClick'); }
    if (S.tab === 'place' && S.here && k === 'l') { e.preventDefault(); return act('showPieces'); }
    if (S.tab === 'place' && S.src === 'pieces' && e.key === 'Delete') { e.preventDefault(); return act('pieceRemove'); }
    if (k.length === 1 && k !== ' ' && !e.ctrlKey && !e.altKey && !e.metaKey && S.tab !== 'doors') q.focus();
  });

  /* stage: drag to turn, wheel to zoom (shell preview only) */
  let drag = null;
  stage.addEventListener('pointerdown', (e) => { drag = { x: e.clientX, y: e.clientY, t: 0 }; stage.setPointerCapture(e.pointerId); });
  stage.addEventListener('pointermove', (e) => {
    if (!drag) return;
    const now = Date.now(); if (now - drag.t < 30) return;
    const dx = e.clientX - drag.x, dy = e.clientY - drag.y; drag.x = e.clientX; drag.y = e.clientY; drag.t = now;
    if (dx || dy) post('cam', { turn: dx * 0.35, tilt: dy * 0.004 });
  });
  stage.addEventListener('pointerup', () => { drag = null; });
  stage.addEventListener('wheel', (e) => { e.preventDefault(); post('cam', { zoom: e.deltaY > 0 ? 1 : -1 }); }, { passive: false });

  /* move and resize, remembered per player */
  const geo = store('dps-studio-geo', { x: 24, y: null, w: 600, h: 66 });
  function applyGeo() {
    const vw = window.innerWidth, vh = window.innerHeight;
    const w = Math.max(420, Math.min(vw - 20, geo.w)); geo.w = w;
    document.documentElement.style.setProperty('--w', w + 'px');
    document.documentElement.style.setProperty('--h', Math.max(30, Math.min(88, geo.h)) + 'vh');
    // the whole panel stays on screen: left edge, top edge and bottom edge
    const x = Math.max(0, Math.min(vw - w, geo.x));
    const top = geo.y == null ? Math.round(vh * 0.06) : Math.max(0, Math.min(vh - 260, geo.y));
    app.style.left = x + 'px';
    app.style.top = top + 'px';
    document.documentElement.style.setProperty('--maxh', Math.max(200, vh - top - 50 - 8 - 12) + 'px');
  }
  function dragger(handle, onMove) {
    let sx = 0, sy = 0, active = false, base = null;
    handle.addEventListener('pointerdown', (e) => { sx = e.clientX; sy = e.clientY; active = true; base = Object.assign({}, geo, { top: app.offsetTop }); handle.setPointerCapture(e.pointerId); handle.classList.add('on'); e.preventDefault(); });
    handle.addEventListener('pointermove', (e) => { if (active) { onMove(e.clientX - sx, e.clientY - sy, base); applyGeo(); } });
    handle.addEventListener('pointerup', () => { active = false; handle.classList.remove('on'); keep('dps-studio-geo', geo); });
  }
  dragger($('#grip'), (dx, dy, b) => { geo.x = b.x + dx; geo.y = b.top + dy; });
  dragger($('#wgrip'), (dx, _, b) => { geo.w = b.w + dx; });
  dragger($('#hgrip'), (_, dy, b) => { geo.h = b.h + (dy / window.innerHeight) * 100; });
  applyGeo();
  window.addEventListener('resize', applyGeo);

  /* ---------- no-focus overlays ---------- */
  function showKeys(m) {
    const k = $('#keys');
    if (!m.keys) { k.hidden = true; k.innerHTML = ''; return; }
    k.innerHTML = `<h5>${esc([m.title, m.model && PW.nameOf(m.model)].filter(Boolean).join(' · '))}</h5><div class="ks">${m.keys.map(([a, b]) => `<span class="k"><kbd>${esc(a)}</kbd>${esc(b)}</span>`).join('')}</div>`;
    k.hidden = false;
  }
  function showPrompt(m) {
    const p = $('#prompt');
    if (!m.text) { p.hidden = true; return; }
    p.innerHTML = `${m.key === '' ? '<i class="fa-solid fa-lock"></i>' : `<kbd>${esc(m.key || 'E')}</kbd>`}<span>${esc(m.text)}</span>`; p.hidden = false;
  }
  let cardT;
  function showCard(html, ms) {
    const c = $('#card'); clearTimeout(cardT);
    if (html == null) { c.hidden = true; return; }
    c.innerHTML = html; c.hidden = false;
    if (ms) cardT = setTimeout(() => { c.hidden = true; }, ms);
  }
  function inspectCard(d) {
    const v4 = d.x != null ? `vector4(${f2(d.x)}, ${f2(d.y)}, ${f2(d.z)}, ${Number(d.h || 0).toFixed(1)})` : '';
    return `<h5>INSPECT</h5><div class="big">${esc(d.name)}</div><dl>
      ${d.where ? `<dt>You</dt><dd>${esc(d.where)}</dd>` : ''}
      ${d.kind ? `<dt>Kind</dt><dd>${esc(d.kind)}</dd>` : ''}${d.hash ? `<dt>Hash</dt><dd>${esc(d.hash)}</dd>` : ''}${v4 ? `<dt>Spot</dt><dd>${esc(v4)}</dd>` : ''}</dl>
      ${d.note ? `<p>${esc(d.note)}</p>` : ''}<p>Open /studio, Inspect tab, to copy it.</p>`;
  }

  /* ---------- messages from the game ---------- */
  window.addEventListener('message', (e) => {
    const m = e.data || {};
    switch (m.action) {
      case 'open':
        S.shown = true; app.hidden = false;
        S.calmUntil = Date.now() + 450;
        S.here = m.here || null;
        S.swap = null;
        if (m.pick !== undefined) {
          // keep the step the panel was on; the game says which step when it knows better
          const same = S.pick && m.pick && S.pick.name === m.pick.name;
          S.pick = m.pick ? { name: m.pick.name, label: m.pick.label, step: m.pick.step || (same ? S.pick.step : 2) || 2, redo: m.pick.redo } : null;
        }
        S.pv = m.previewing || null;
        loadThumbs();
        loadCars();
        loadPeds();
        loadShellPics();
        if (!S.ipls) post('ipls').then((r) => {
          S.ipls = Array.isArray(r) ? r : (r && Array.isArray(r.list) ? r.list : []);
          S.iplTotal = r && typeof r.total === 'number' ? r.total : S.ipls.length;
          if (S.shown && (S.tab === 'shells' || S.tab === 'rooms')) render(true);
        });
        S.src = store('dps-studio-src', 'decorate'); if (!['decorate', 'housing'].includes(S.src)) S.src = 'decorate';
        if (!S.lib) fetch('library.json').then((r) => r.json()).then((d) => {
          if (!d || !Array.isArray(d.groups)) throw new Error('bad');
          // label and search words worked out once, not on every key press
          for (const g of d.groups) {
            // off: not a practical prop. Left out of the list, the group chips and the photo booth;
            // a search by name still finds it, and rooms that already hold one keep it.
            g.items = g.items.map(([m, src, use]) => {
              const label = PW.nameOf(m), uses = PW.usesOf(m), names = uses.map((k) => PW.uses.find((u) => u.key === k).label);
              return { m, src, use: use === 'd' ? 'decorate' : 'build', label, uses, cat: names.slice(0, 2).join(', ') || g.label, off: libOff(g.key, m, uses), name: PW.flat(`${m} ${label}`), rest: PW.flat(`${names.join(' ')} ${src === 'Game' ? '' : src}`), len: Math.min(6, label.split(' ').length) };
            });
          }
          d.all = d.groups.flatMap((g) => g.items);
          S.lib = d; if (S.shown && S.tab === 'place') render(true);
        }).catch(() => { S.src = 'housing'; toast('The library did not load, showing housing furniture', true); if (S.shown && S.tab === 'place') render(true); });
        (S.boot && !S.boot.missing ? Promise.resolve({ ok: true }) : post('boot').then((r) => {
          if (r && r.ok) {
            r.shells = Array.isArray(r.shells) ? r.shells : [];
            r.furniture = Array.isArray(r.furniture) ? r.furniture : [];
            S.boot = r;
            if (r.missing) toast('Could not read the housing ' + r.missing.trim() + ' list. Close and open again in a moment.', true);
          } else toast('Studio did not load. Are you an admin?', true);
        }))
          .then(() => { setTab(m.tab || store('dps-studio-tab', 'rooms')); list.focus(); });
        break;
      case 'stageCut': if (m.model && m.data && m.bare && m.out) stageShot(m.model, m.data, m.bare, m.out); break;
      case 'stageLift': if (m.model && m.data) stageLift(m.model, m.data, m.mean); break;
      case 'stageLook': if (m.model && m.data) stageLook(m.model, m.data, m.around === true); break;
      case 'carCrop': if (m.model && m.data && m.bare) carShot(m.model, m.data, m.bare); break;
      case 'libBad': S.bad = new Set(Array.isArray(m.names) ? m.names : []); if (S.shown && S.tab === 'place') render(true); break;
      case 'hide': S.shown = false; clearTimeout(S.shellTimer); closeModal(); app.hidden = true; stage.hidden = true; break;
      case 'keys': showKeys(m); break;
      case 'swap': {   // the piece looked at in the room, to be swapped: open the list on its own kind
        S.swap = { id: m.id, model: m.model };
        S.q.place = ''; S.sel = -1; S.open = false;
        setSrc('decorate');
        S.chip.lib = PW.usesOf(m.model)[0] || 'all';
        render(false);
        break;
      }
      case 'prompt': showPrompt(m); break;
      case 'inspect':
        if (m.card) showCard(inspectCard(m.card));
        else if (m.linger) { clearTimeout(cardT); cardT = setTimeout(() => showCard(null), m.linger); }
        break;
      case 'pos': showCard(`<h5>F3 COORDS · #${esc(m.id)}</h5><div class="big">${esc(m.text)}</div>${m.where ? `<dl><dt>You</dt><dd>${esc(m.where)}</dd></dl>` : ''}<p>Saved. Open /studio, Spots tab, to copy it.</p>`, 12000); break;
      case 'changed':
        if (m.here !== undefined) S.here = m.here || null;
        if (S.shown && (!m.what || m.what === S.tab)) load();
        break;
    }
  });
})();
