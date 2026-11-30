const RES = typeof GetParentResourceName === 'function' ? GetParentResourceName() : 'rsg-wardrobe';
const $ = (id) => document.getElementById(id);
let T = {}, LABELS = {}, STATE = { slots: [] }, modalAction = null;

const post = (name, data = {}) =>
    fetch(`https://${RES}/${name}`, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(data) })
        .then((r) => r.json()).catch(() => null);

const esc = (s) => String(s).replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));

function applyText() {
    document.querySelectorAll('[data-t]').forEach((el) => { el.textContent = T[el.dataset.t] || el.dataset.t; });
}

function renderSlots() {
    const box = $('slots');
    const slots = [...STATE.slots].sort((a, b) => (LABELS[a.name] || a.name).localeCompare(LABELS[b.name] || b.name));
    box.innerHTML = slots.map((s) => {
        const cls = s.removed ? 'off' : s.worn ? 'on' : '';
        const txt = s.removed ? T.ui_off : s.worn ? T.ui_worn : T.ui_none;
        return `<div class="slot ${s.available ? '' : 'disabled'}" data-slot="${esc(s.name)}">
            <span class="slot-name">${esc(LABELS[s.name] || s.name)}</span><span class="pill ${cls}">${esc(txt)}</span></div>`;
    }).join('');
}

function renderDirt() {
    const v = Math.max(0, Math.min(100, STATE.dirt || 0));
    const f = $('dirt-fill');
    f.style.width = v + '%';
    f.className = 'fill ' + (v < 35 ? 'stat-good' : v < 70 ? 'stat-warn' : 'stat-bad');
    $('dirt-val').textContent = v + '%';
}

async function loadOutfits() {
    const [saved, carried] = await Promise.all([post('getOutfits'), STATE.outfitItems ? post('getPackedOutfits') : []]);
    const list = Array.isArray(saved) ? saved : [];
    const packed = Array.isArray(carried) ? carried : [];
    const box = $('outfits');
    let html = list.length ? list.map((o) => `
        <div class="row outfit" style="cursor:default">
            <div class="badge"><i class="fa-solid ${o.is_default ? 'fa-star' : 'fa-shirt'}"></i></div>
            <div class="row-text"><div class="row-title">${esc(o.name)}</div>${o.is_default ? `<div class="row-desc">${esc(T.ui_default)}</div>` : ''}</div>
            <div class="row-btns">
                <button class="wood-btn small" data-wear="${o.id}">${esc(T.ui_wear)}</button>
                ${STATE.share ? `<button class="wood-btn small" data-share="${o.id}">${esc(T.ui_share)}</button>` : ''}
                ${o.is_default || !STATE.outfitItems ? '' : `<button class="wood-btn small" data-pack="${o.id}" data-name="${esc(o.name)}">${esc(T.ui_pack)}</button>`}
                ${o.is_default ? '' : `<button class="wood-btn small" data-rename="${o.id}" data-name="${esc(o.name)}">${esc(T.ui_rename)}</button>`}
                ${o.is_default ? '' : `<button class="wood-btn small muted" data-del="${o.id}" data-name="${esc(o.name)}">${esc(T.ui_delete)}</button>`}
            </div>
        </div>`).join('') : `<div class="empty">${esc(T.ui_no_outfits)}</div>`;

    if (packed.length) {
        html += `<div class="section-title">${esc(T.ui_in_inventory)}</div>` + packed.map((p) => `
        <div class="row" style="cursor:default">
            <div class="badge"><i class="fa-solid fa-box"></i></div>
            <div class="row-text"><div class="row-title">${esc(p.name || '')}</div>${p.mine ? '' : `<div class="row-desc">${esc(T.ui_not_yours)}</div>`}</div>
            <div class="row-btns">
                ${p.mine ? `<button class="wood-btn small" data-return="${Number(p.slot)}" data-uid="${esc(p.uid)}">${esc(T.ui_return)}</button>` : ''}
            </div>
        </div>`).join('');
    }
    box.innerHTML = html;
}

function showTab(tab) {
    document.querySelectorAll('.tab').forEach((t) => t.classList.toggle('active', t.dataset.tab === tab));
    document.querySelectorAll('.view').forEach((v) => v.classList.toggle('hidden', v.id !== 'view-' + tab));
    if (tab === 'outfits') loadOutfits();
}

function openModal(title, okText, withInput, action) {
    $('modal-title').textContent = title;
    $('modal-ok').textContent = okText;
    $('modal-input').classList.toggle('hidden', !withInput);
    $('modal-input').value = '';
    $('modal-input').placeholder = T.ui_outfit_name || '';
    modalAction = action;
    $('modal').classList.remove('hidden');
    if (withInput) $('modal-input').focus();
}
const closeModal = () => { $('modal').classList.add('hidden'); modalAction = null; };

function close() { closeModal(); $('app').classList.add('hidden'); post('close'); }

window.addEventListener('message', (e) => {
    const d = e.data;
    if (d.action === 'open') {
        T = d.text || {}; LABELS = d.labels || {}; STATE = d.state || STATE;
        applyText();
        $('tab-outfits').classList.toggle('hidden', !STATE.outfits);
        $('tab-care').classList.toggle('hidden', !STATE.care);
        renderSlots(); renderDirt(); showTab(d.tab === 'outfits' && STATE.outfits ? 'outfits' : 'clothing');
        $('app').classList.remove('hidden');
    } else if (d.action === 'state') {
        STATE = d.state || STATE; renderSlots(); renderDirt();
    } else if (d.action === 'close') {
        closeModal(); $('app').classList.add('hidden');
    }
});

document.addEventListener('click', async (e) => {
    const t = e.target.closest('[data-slot],[data-tab],[data-care],[data-wear],[data-del],[data-pack],[data-return],[data-share],[data-rename],button');
    if (!t) return;
    if (t.dataset.tab) return showTab(t.dataset.tab);
    if (t.dataset.slot) { if (!t.classList.contains('disabled')) post('toggle', { name: t.dataset.slot }); return; }
    if (t.dataset.care) { $('app').classList.add('hidden'); return post('care', { action: t.dataset.care }); }
    if (t.dataset.wear) { await post('wearOutfit', { id: Number(t.dataset.wear) }); return; }
    if (t.dataset.share) return post('shareOutfit', { id: Number(t.dataset.share) });
    if (t.dataset.rename) {
        const id = Number(t.dataset.rename);
        openModal(T.ui_rename_title, T.ui_save, true, async (name) => { await post('renameOutfit', { id, name }); loadOutfits(); });
        $('modal-input').value = t.dataset.name;
        $('modal-input').select();
        return;
    }
    if (t.dataset.pack) {
        const id = Number(t.dataset.pack);
        return openModal(`${T.ui_pack_confirm} "${t.dataset.name}"?`, T.ui_pack, false, async () => { await post('packOutfit', { id }); loadOutfits(); });
    }
    if (t.dataset.return) {
        await post('returnOutfit', { slot: Number(t.dataset.return), uid: t.dataset.uid });
        return loadOutfits();
    }
    if (t.dataset.del) {
        const id = Number(t.dataset.del);
        return openModal(`${T.ui_delete_confirm} "${t.dataset.name}"?`, T.ui_delete, false, async () => { await post('deleteOutfit', { id }); loadOutfits(); });
    }
    switch (t.id) {
        case 'close': return close();
        case 'undress': return post('undress');
        case 'dress': return post('dress');
        case 'save-open': return openModal(T.ui_save_outfit, T.ui_save, true, async (name) => { await post('saveOutfit', { name }); loadOutfits(); });
        case 'modal-cancel': return closeModal();
        case 'modal-ok': { const a = modalAction, v = $('modal-input').value.trim(); closeModal(); if (a) a(v); return; }
    }
});

document.addEventListener('keydown', (e) => {
    if (e.key === 'Escape') { if (!$('modal').classList.contains('hidden')) closeModal(); else if (!$('app').classList.contains('hidden')) close(); }
    if (e.key === 'Enter' && !$('modal').classList.contains('hidden')) $('modal-ok').click();
});
