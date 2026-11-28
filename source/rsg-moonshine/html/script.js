const app = document.getElementById('app');
const $ = (id) => document.getElementById(id);

let state = null;
let T = {};
let imagePath = '';
let batchEndsAt = null;  // local ms timestamp
let batchTotal = 0;
let batchPaused = null;  // {remaining,total} when the fire is out mid batch
let tickTimer = null;
let fuelEndsAt = null;  // local ms timestamp while burning
let fuelStatic = 0;     // seconds when not burning
const qtyMemory = {};    // item -> last typed amount
const drawn = {};        // list id -> data it was last built from

const t = (k, fb) => T[k] || fb || k;
const resName = typeof GetParentResourceName === 'function' ? GetParentResourceName() : 'rsg-moonshine';

function post(endpoint, data = {}) {
    return fetch(`https://${resName}/${endpoint}`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json; charset=UTF-8' },
        body: JSON.stringify(data),
    }).catch(() => {});
}
const act = (action, data = {}) => post('action', { action, data });

function fmt(sec) {
    sec = Math.max(0, Math.floor(sec));
    const h = Math.floor(sec / 3600), m = Math.floor((sec % 3600) / 60), s = sec % 60;
    const mm = String(m).padStart(2, '0'), ss = String(s).padStart(2, '0');
    return h > 0 ? `${h}:${mm}:${ss}` : `${mm}:${ss}`;
}

function img(name) { return imagePath + name; }
const esc = (v) => String(v).replace(/[&<>"']/g, (c) => `&#${c.charCodeAt(0)};`);

// lists are only rebuilt when their data changes, so the 3s refresh can't swallow clicks or reset focus
function hasChanged(id, data) {
    const sig = JSON.stringify(data);
    if (drawn[id] === sig) return false;
    drawn[id] = sig;
    return true;
}

const clamp = (value, max) => Math.max(0, Math.min(max, value));

// the -, amount, + and Max controls shared by the hopper and firebox rows
function qtyHtml(key, qty, max) {
    return `
        <div class="qty">
            <button data-d="-1">−</button>
            <input type="number" min="0" max="${max}" value="${qty}" data-item="${esc(key)}">
            <button data-d="1">+</button>
        </div>
        <button class="wood-btn small muted" data-max>${t('ui_load_all')}</button>`;
}

const startQty = (key, fallback, max) => clamp(qtyMemory[key] !== undefined ? qtyMemory[key] : fallback, max);

function bindQty(row, key, step, max, submitSelector, submit) {
    const input = row.querySelector('input');
    const setQty = (v) => {
        v = clamp(parseInt(v, 10) || 0, max);
        input.value = v;
        qtyMemory[key] = v;
    };
    const send = () => {
        setQty(input.value);
        const amount = qtyMemory[key];
        if (amount <= 0) return;
        delete qtyMemory[key];
        submit(amount);
    };
    row.querySelectorAll('[data-d]').forEach((b) =>
        b.addEventListener('click', () => setQty((parseInt(input.value, 10) || 0) + Number(b.dataset.d) * step)));
    input.addEventListener('input', () => { qtyMemory[key] = parseInt(input.value, 10) || 0; });
    input.addEventListener('change', () => setQty(input.value));
    input.addEventListener('keydown', (e) => { if (e.key === 'Enter') send(); });
    row.querySelector('[data-max]').addEventListener('click', () => setQty(max));
    row.querySelector(submitSelector).addEventListener('click', send);
}

const focusedKey = () => (document.activeElement ? document.activeElement.dataset.item : undefined);

function restoreFocus(list, key) {
    if (!key) return;
    const input = [...list.querySelectorAll('input')].find((el) => el.dataset.item === key);
    if (input) input.focus();
}

function applyLocale() {
    document.querySelectorAll('[data-t]').forEach((el) => {
        const k = el.getAttribute('data-t');
        if (T[k]) el.textContent = T[k];
    });
    document.querySelectorAll('[data-t-title]').forEach((el) => {
        const k = el.getAttribute('data-t-title');
        if (T[k]) el.title = T[k];
    });
}

/* ---------------- drag ---------------- */
// the panel is moved by its header; the offset from centre is remembered for each player
const POS_KEY = 'rsg-moonshine:position';
const panel = document.querySelector('.panel');
const header = document.querySelector('.panel-header');
let pos = { x: 0, y: 0 };
let drag = null;

try {
    const saved = JSON.parse(localStorage.getItem(POS_KEY));
    if (saved && Number.isFinite(saved.x) && Number.isFinite(saved.y)) pos = saved;
} catch (e) { /* storage unavailable: start centred */ }

function savePos() {
    try { localStorage.setItem(POS_KEY, JSON.stringify(pos)); } catch (e) { /* not remembered */ }
}

// keeps the whole panel on screen (also covers a resolution change since it was saved)
function movePanel(x, y) {
    const maxX = Math.max(0, (app.clientWidth - panel.offsetWidth) / 2);
    const maxY = Math.max(0, (app.clientHeight - panel.offsetHeight) / 2);
    pos = { x: Math.max(-maxX, Math.min(maxX, x)), y: Math.max(-maxY, Math.min(maxY, y)) };
    panel.style.left = pos.x + 'px';
    panel.style.top = pos.y + 'px';
}

function endDrag() {
    if (!drag) return;
    drag = null;
    header.classList.remove('dragging');
    savePos();
}

header.addEventListener('mousedown', (e) => {
    if (e.button !== 0 || e.target.closest('button')) return;
    drag = { x: e.clientX - pos.x, y: e.clientY - pos.y };
    header.classList.add('dragging');
    e.preventDefault();
});
document.addEventListener('mousemove', (e) => {
    if (!drag) return;
    if (!(e.buttons & 1)) return endDrag(); // button released outside the window
    movePanel(e.clientX - drag.x, e.clientY - drag.y);
});
document.addEventListener('mouseup', endDrag);
header.addEventListener('dblclick', (e) => {
    if (e.target.closest('button')) return;
    movePanel(0, 0);
    savePos();
});
window.addEventListener('resize', () => { if (state) movePanel(pos.x, pos.y); });

/* ---------------- tabs ---------------- */
let activeTab = 'recipe';
function showTab(name) {
    const switched = name !== activeTab;
    activeTab = name;
    document.querySelectorAll('.tab').forEach((b) => b.classList.toggle('active', b.dataset.tab === name));
    document.querySelectorAll('.tab-pane').forEach((p) => p.classList.toggle('hidden', p.dataset.pane !== name));
    if (switched) $('tab-body').scrollTop = 0;
}
document.querySelectorAll('.tab').forEach((b) => b.addEventListener('click', () => showTab(b.dataset.tab)));

/* ---------------- render ---------------- */
function render() {
    if (!state) return;
    const recipe = state.recipes.find((r) => r.key === state.recipe);

    $('recipe-picker').classList.toggle('hidden', !!recipe);
    $('recipe-active').classList.toggle('hidden', !recipe);
    if (!recipe) renderPicker();
    else renderActive(recipe);

    renderStatus(recipe);
}

function renderPicker() {
    if (!hasChanged('recipe-list', state.recipes.map((r) => r.key))) return;
    const list = $('recipe-list');
    list.innerHTML = '';
    state.recipes.forEach((r) => {
        const row = document.createElement('div');
        row.className = 'row clickable';
        const tags = r.ingredients.map((i) => `<span class="pill">${i.perBatch}x ${esc(i.label)}</span>`).join('');
        row.innerHTML = `
            <div class="badge-icon"><img src="${esc(img(r.output.image))}" alt=""></div>
            <div class="row-main">
                <div class="row-title">${esc(r.label)}</div>
                <div class="row-desc">${t('ui_makes')} ${r.output.amount}x ${esc(r.output.label)} · ${t('ui_batch_time')} ${fmt(r.time)}</div>
                <div class="ing-tags">${tags}</div>
            </div>
            <button class="wood-btn small">${t('ui_select')}</button>`;
        row.addEventListener('click', () => act('selectRecipe', { recipe: r.key }));
        list.appendChild(row);
    });
}

function renderActive(recipe) {
    $('ra-img').src = img(recipe.output.image);
    $('ra-label').textContent = recipe.label;
    $('ra-desc').textContent = `${t('ui_makes')} ${recipe.output.amount}x ${recipe.output.label} · ${t('ui_batch_time')} ${fmt(recipe.time)}`;
    $('btn-change').disabled = !isIdle();

    if (!hasChanged('hopper', recipe.ingredients)) return;
    const hopper = $('hopper');
    const focused = focusedKey();
    hopper.innerHTML = '';

    recipe.ingredients.forEach((ing) => {
        const pct = Math.min(100, (ing.loaded / ing.capacity) * 100);
        const cls = ing.loaded < ing.perBatch ? 'stat-bad' : (pct < 35 ? 'stat-warn' : 'stat-good');
        const max = Math.max(0, Math.min(ing.capacity - ing.loaded, ing.have));

        const row = document.createElement('div');
        row.className = 'row hopper-row';
        row.innerHTML = `
            <div class="badge-icon"><img src="${esc(img(ing.image))}" alt=""></div>
            <div class="row-main">
                <div class="row-title">${esc(ing.label)}</div>
                <div class="row-desc">${ing.perBatch} ${t('ui_per_batch')}</div>
                <div class="track"><div class="fill ${cls}" style="width:${pct}%"></div></div>
                <div class="meta">
                    <span>${t('ui_loaded')} <b>${ing.loaded} / ${ing.capacity}</b></span>
                    <span>${t('ui_have')} <b>${ing.have}</b></span>
                </div>
            </div>
            <div class="controls">
                ${qtyHtml(ing.item, startQty(ing.item, ing.perBatch, max), max)}
                <button class="wood-btn small" data-load ${max <= 0 ? 'disabled' : ''}>${t('ui_load')}</button>
                <span class="spacer"></span>
                <button class="wood-btn small muted" data-unload ${ing.loaded <= 0 ? 'disabled' : ''}>${t('ui_unload')}</button>
            </div>`;

        bindQty(row, ing.item, ing.perBatch, max, '[data-load]', (amount) => act('load', { item: ing.item, amount }));
        row.querySelector('[data-unload]').addEventListener('click', () => act('unload', { item: ing.item }));
        hopper.appendChild(row);
    });
    restoreFocus(hopper, focused);
}

const isIdle = () => state.hopperEmpty && state.output === 0 && !state.batch;

function renderStatus(recipe) {
    const pill = $('status-pill');
    const map = {
        idle:    ['ui_idle', ''],
        brewing: ['ui_brewing', 'warn'],
        waiting: ['ui_waiting', 'bad'],
        full:    ['ui_full', 'good'],
        nofuel:  ['ui_nofuel', 'bad'],
    };
    const [key, cls] = map[state.status] || map.idle;
    pill.textContent = t(key);
    pill.className = 'pill ' + cls;
    $('still-art').classList.toggle('lit', state.status === 'brewing');
    $('queued').textContent = state.queued || 0;

    batchPaused = null;
    const work = state.batch;
    if (work && work.running) {
        batchEndsAt = Date.now() + work.remaining * 1000;
        batchTotal = work.total;
    } else {
        batchEndsAt = null;
        if (work) { batchPaused = work; }
    }
    // fuel only burns while a batch is cooking
    if (state.status === 'brewing') { fuelEndsAt = Date.now() + state.fuel * 1000; }
    else { fuelEndsAt = null; fuelStatic = state.fuel; }
    tickBatch();
    renderFuel();

    // tank
    const out = recipe ? recipe.output : null;
    if (out) $('out-img').src = img(out.image);
    $('out-img').style.visibility = out ? 'visible' : 'hidden';
    $('out-label').textContent = out ? out.label : '—';
    const tankPct = Math.min(100, (state.output / state.outputCap) * 100);
    const tank = $('tank-fill');
    tank.style.width = tankPct + '%';
    tank.className = 'fill ' + (tankPct >= 100 ? 'stat-bad' : tankPct >= 75 ? 'stat-warn' : 'stat-good');
    $('tank-text').textContent = `${state.output} / ${state.outputCap}`;

    const jugEl = $('jug-count');
    jugEl.textContent = state.jugs;
    jugEl.className = state.jugs > 0 ? '' : 'none';
    const btn = $('btn-collect');
    btn.disabled = state.output <= 0 || state.jugs <= 0;
    btn.textContent = (state.output > 0 && state.jugs <= 0)
        ? t('ui_need_jugs')
        : `${t('ui_collect')}${state.output > 0 ? ` (${Math.min(state.output, state.jugs)})` : ''}`;
    $('btn-pickup').disabled = !isIdle();
}

function renderFuel() {
    const fuels = state.fuels.map((f) => ({
        ...f, max: Math.max(0, Math.min(Math.floor((state.maxFuel - state.fuel) / f.burnTime), f.have)),
    }));
    if (!hasChanged('fuel-list', fuels)) return;
    const list = $('fuel-list');
    const focused = focusedKey();
    list.innerHTML = '';

    fuels.forEach((f) => {
        const key = 'fuel:' + f.item;
        const row = document.createElement('div');
        row.className = 'row fuel-row';
        row.innerHTML = `
            <div class="badge-icon"><img src="${esc(img(f.image))}" alt=""></div>
            <div class="row-main">
                <div class="row-title">${esc(f.label)}</div>
                <div class="row-desc">${t('ui_burns')} ${fmt(f.burnTime)} ${t('ui_each')} · ${t('ui_have')} ${f.have}</div>
            </div>
            <div class="controls">
                ${qtyHtml(key, startQty(key, 1, f.max), f.max)}
                <button class="wood-btn small" data-add ${f.max <= 0 ? 'disabled' : ''}>${t('ui_add')}</button>
            </div>`;

        bindQty(row, key, 1, f.max, '[data-add]', (amount) => act('loadFuel', { item: f.item, amount }));
        list.appendChild(row);
    });
    restoreFocus(list, focused);
}

function tickFuel() {
    const secs = fuelEndsAt ? Math.max(0, (fuelEndsAt - Date.now()) / 1000) : fuelStatic;
    $('fuel-time').textContent = fmt(secs);
    const pct = state && state.maxFuel ? Math.min(100, (secs / state.maxFuel) * 100) : 0;
    const fill = $('fuel-fill');
    fill.style.width = pct + '%';
    fill.className = 'fill ' + (pct < 15 ? 'stat-bad' : pct < 40 ? 'stat-warn' : 'stat-good');
}

function tickBatch() {
    tickFuel();
    const fill = $('batch-fill');
    if (!batchEndsAt) {
        if (batchPaused) {
            $('batch-time').textContent = `${t('ui_paused')} ${fmt(batchPaused.remaining)}`;
            fill.style.width = (1 - batchPaused.remaining / batchPaused.total) * 100 + '%';
        } else {
            $('batch-time').textContent = '--:--';
            fill.style.width = '0%';
        }
        return;
    }
    const remaining = Math.max(0, (batchEndsAt - Date.now()) / 1000);
    $('batch-time').textContent = fmt(remaining);
    fill.style.width = (batchTotal > 0 ? (1 - remaining / batchTotal) * 100 : 0) + '%';
}

/* ---------------- open / close ---------------- */
function fail(err) {
    console.error(err);
    close();
    post('uiError', { msg: String(err && err.stack || err) });
}

function open(data) {
    try {
        state = data.state;
        T = data.locale || {};
        imagePath = data.imagePath || '';
        applyLocale();
        app.classList.remove('hidden');
        movePanel(pos.x, pos.y);
        Object.keys(qtyMemory).forEach((k) => delete qtyMemory[k]);
        Object.keys(drawn).forEach((k) => delete drawn[k]);
        showTab('recipe');
        render();
        clearInterval(tickTimer);
        tickTimer = setInterval(tickBatch, 1000);
        post('opened');
    } catch (err) {
        fail(err);
    }
}

function close() {
    endDrag();
    app.classList.add('hidden');
    clearInterval(tickTimer);
    state = null;
    batchEndsAt = null;
}

window.addEventListener('message', (e) => {
    const d = e.data || {};
    if (d.action === 'open') open(d);
    else if (d.action === 'update' && state) { try { state = d.state; render(); } catch (err) { fail(err); } }
    else if (d.action === 'close') close();
});

$('btn-close').addEventListener('click', () => post('close'));
$('btn-change').addEventListener('click', () => act('clearRecipe'));
$('btn-collect').addEventListener('click', () => act('collect'));
$('btn-pickup').addEventListener('click', () => act('pickup'));

document.addEventListener('keydown', (e) => {
    if (e.key === 'Escape' && state) post('close');
});
