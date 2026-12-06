// Copyright (C) 2026 RexShackGaming
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY. See LICENSE.
const resource = typeof GetParentResourceName === 'function' ? GetParentResourceName() : 'rsg-scratchcards';
const $ = id => document.getElementById(id);
const post = name => fetch(`https://${resource}/${name}`, { method: 'POST', body: '{}' }).catch(() => {});

const S = d => `<svg viewBox="0 0 64 64" fill="none" stroke="#3b2413" stroke-width="3" stroke-linejoin="round" stroke-linecap="round">${d}</svg>`;
const ICONS = {
  horseshoe: S('<path d="M14 56 C2 28 10 6 32 6 S62 28 50 56 L41 54 C49 32 47 16 32 16 S15 32 23 54 Z" fill="#8d8578"/><path d="M15 40h.1M17 24h.1M32 11h.1M47 24h.1M49 40h.1"/>'),
  wheel: S('<circle cx="32" cy="32" r="26" stroke-width="6" stroke="#7a4a22"/><circle cx="32" cy="32" r="6" fill="#7a4a22"/><path d="M32 8V56M8 32H56M15 15L49 49M49 15L15 49"/>'),
  bottle: S('<path d="M27 5H37V18C45 23 46 27 46 33V59H18V33C18 27 19 23 27 18Z" fill="#a8662a"/><rect x="22" y="36" width="20" height="14" fill="#f4e8c8"/>'),
  hat: S('<path d="M18 40C17 20 21 12 27 14L32 18L37 14C43 12 47 20 46 40Z" fill="#6b4226"/><path d="M3 38C12 52 52 52 61 38C52 44 12 44 3 38Z" fill="#6b4226"/><path d="M18 35H46"/>'),
  star: S('<path d="M32 4L39 23L60 24L44 37L49 58L32 46L15 58L20 37L4 24L25 23Z" fill="#d6a23a"/><circle cx="32" cy="33" r="6"/>'),
  gold: S('<g fill="#e3b02f"><path d="M5 52L12 36H28L33 52Z"/><path d="M31 52L36 36H52L59 52Z"/><path d="M18 34L24 18H40L46 34Z"/></g>'),
};

let cells = [], card = null, text = {}, finished = false, drawing = false;

function foil(canvas) {
  const ctx = canvas.getContext('2d', { willReadFrequently: true });
  const g = ctx.createLinearGradient(0, 0, 92, 92);
  g.addColorStop(0, '#8f8a80'); g.addColorStop(0.5, '#c9c3b5'); g.addColorStop(1, '#77726a');
  ctx.fillStyle = g;
  ctx.fillRect(0, 0, 92, 92);
  ctx.fillStyle = '#3b2413';
  ctx.font = '34px Rye, serif';
  ctx.textAlign = 'center';
  ctx.textBaseline = 'middle';
  ctx.fillText('$', 46, 48);
  ctx.globalCompositeOperation = 'destination-out';
}

function scratch(cell, e) {
  if (cell.done) return;
  const r = cell.canvas.getBoundingClientRect();
  const ctx = cell.canvas.getContext('2d');
  ctx.beginPath();
  ctx.arc((e.clientX - r.left) * 92 / r.width, (e.clientY - r.top) * 92 / r.height, 13, 0, Math.PI * 2);
  ctx.fill();
  const data = ctx.getImageData(0, 0, 92, 92).data;
  let clear = 0;
  for (let i = 3; i < data.length; i += 16) if (data[i] === 0) clear++;
  if (clear / (data.length / 16) > 0.5) open(cell);
}

function open(cell) {
  if (cell.done) return;
  cell.done = true;
  cell.canvas.classList.add('done');
  if (cells.every(c => c.done)) finish();
}

function finish() {
  if (finished) return;
  finished = true;
  if (card.win) cells.filter(c => c.symbol === card.win.symbol).forEach(c => c.el.classList.add('match'));
  $('result').textContent = card.win ? text.win : text.lose;
  $('reveal').disabled = true;
  post('revealed');
}

function show(data) {
  card = data.card; text = data.text; finished = false; drawing = false;
  $('title').textContent = text.title;
  $('subtitle').textContent = text.subtitle;
  $('hint').textContent = text.hint;
  $('prizeTitle').textContent = text.prizes;
  $('reveal').textContent = text.reveal;
  $('close').textContent = text.close;
  $('reveal').disabled = false;
  $('result').textContent = '';
  $('grid').innerHTML = '';
  cells = card.grid.map(symbol => {
    const el = document.createElement('div');
    el.className = 'cell';
    el.innerHTML = ICONS[symbol] || '';
    const canvas = document.createElement('canvas');
    canvas.width = canvas.height = 92;
    el.appendChild(canvas);
    $('grid').appendChild(el);
    foil(canvas);
    const cell = { el, canvas, symbol, done: false };
    canvas.addEventListener('mousedown', e => { drawing = true; scratch(cell, e); });
    canvas.addEventListener('mousemove', e => { if (drawing) scratch(cell, e); });
    return cell;
  });
  $('table').innerHTML = card.prizes.map(p => `<div>${(ICONS[p.symbol] || '').repeat(1)}<span>$${Number(p.prize)}</span></div>`).join('');
  $('app').classList.remove('hidden');
  fit();
}

// shrink on small screens
function fit() {
  const panel = document.querySelector('.panel');
  panel.style.setProperty('--scale', 1);
  panel.style.setProperty('--scale', Math.min(1, (window.innerHeight - 20) / panel.offsetHeight));
}

window.addEventListener('message', ({ data }) => {
  if (data.action === 'open') show(data);
  if (data.action === 'close') $('app').classList.add('hidden');
});
window.addEventListener('mouseup', () => { drawing = false; });
$('reveal').addEventListener('click', () => cells.forEach(open));
$('close').addEventListener('click', () => post('close'));
document.addEventListener('keydown', e => { if (e.key === 'Escape') post('close'); });
