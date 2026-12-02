// Browser side: read each file, decode it with the right encoding, show it,
// and ask the web function (POST /api/validate) whether it passes.
const MAX_BYTES = 1024 * 1024;
const MAX_LINES = 2000; // lines rendered in the viewer; validation still sees the whole file

const files = []; // { id, name, size, encoding, text, state, message, result }
let selectedId = null;
const $ = (id) => document.getElementById(id);

// Works out the text encoding from the bytes themselves.
// Returns { text, encoding } or { error } for files that are not text.
export function decode(bytes) {
  const has = (...b) => b.every((v, i) => bytes[i] === v);
  if (has(0x1f, 0x8b)) return { error: 'Compressed (.gz) file. Unzip it first.' };
  if (has(0xef, 0xbb, 0xbf)) return { text: new TextDecoder('utf-8').decode(bytes), encoding: 'UTF-8 with BOM' };
  if (has(0xff, 0xfe)) return { text: new TextDecoder('utf-16le').decode(bytes), encoding: 'UTF-16 LE' };
  if (has(0xfe, 0xff)) return { text: new TextDecoder('utf-16be').decode(bytes), encoding: 'UTF-16 BE' };
  if (bytes.includes(0)) return { error: 'Not a text file.' };
  try {
    const text = new TextDecoder('utf-8', { fatal: true }).decode(bytes);
    return { text, encoding: bytes.every((b) => b < 0x80) ? 'ASCII' : 'UTF-8' };
  } catch {
    // Not valid UTF-8: older tools on Windows write Latin-1 / Windows-1252.
    return { text: new TextDecoder('windows-1252').decode(bytes), encoding: 'Windows-1252' };
  }
}

async function addFiles(list) {
  const added = [...list].map((f) => {
    const entry = { id: crypto.randomUUID(), name: f.name, size: f.size, state: 'checking' };
    files.push(entry);
    return [entry, f];
  });
  if (!added.length) return;
  selectedId = added[0][0].id;
  render();
  await Promise.all(added.map(([entry, f]) => check(entry, f)));
}

async function check(entry, file) {
  if (file.size > MAX_BYTES) return finish(entry, 'error', 'File is larger than 1 MB.');
  const decoded = decode(new Uint8Array(await file.arrayBuffer()));
  if (decoded.error) return finish(entry, 'error', decoded.error);
  Object.assign(entry, decoded);
  render();
  try {
    const res = await fetch('api/validate', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ text: entry.text }),
    });
    const data = await res.json().catch(() => ({ error: `The server answered ${res.status}.` }));
    if (!res.ok) return finish(entry, 'error', data.error);
    entry.result = data;
    finish(entry, data.valid ? 'valid' : 'invalid');
  } catch {
    finish(entry, 'error', 'Could not reach the server. Check your connection and try again.');
  }
}

function finish(entry, state, message) {
  Object.assign(entry, { state, message });
  render();
}

// ---- rendering (textContent only: file content is never parsed as HTML) ----

const LABELS = { checking: 'Checking…', valid: 'Passed', invalid: 'Failed', error: 'Not checked' };

function el(tag, className, text) {
  const node = document.createElement(tag);
  if (className) node.className = className;
  if (text !== undefined) node.textContent = text;
  return node;
}

function render() {
  $('workspace').hidden = files.length === 0;
  renderList();
  const entry = files.find((f) => f.id === selectedId);
  if (entry) { renderContent(entry); renderReport(entry); }
}

function renderList() {
  const list = $('file-list');
  list.replaceChildren(...files.map((f) => {
    const item = $('file-item').content.cloneNode(true);
    const button = item.querySelector('button');
    button.dataset.state = f.state;
    button.setAttribute('aria-current', f.id === selectedId);
    button.querySelector('.file-name').textContent = f.name;
    button.querySelector('.file-state').textContent = LABELS[f.state];
    button.addEventListener('click', () => { selectedId = f.id; render(); });
    return item;
  }));
  const done = files.filter((f) => f.state !== 'checking');
  const passed = done.filter((f) => f.state === 'valid').length;
  $('summary').textContent = `${passed} of ${files.length} passed${done.length < files.length ? ' · checking…' : ''}`;
}

function renderContent(entry) {
  $('viewer-title').textContent = entry.name;
  $('viewer-meta').textContent = [formatSize(entry.size), entry.encoding].filter(Boolean).join(' · ');
  const pre = $('content');
  if (entry.text === undefined) {
    pre.replaceChildren(el('span', 'placeholder', entry.state === 'checking' ? 'Reading file…' : entry.message));
    $('truncated').hidden = true;
    return;
  }
  const lines = entry.text.split(/\r?\n/);
  if (lines.at(-1) === '') lines.pop();
  pre.replaceChildren(...lines.slice(0, MAX_LINES).map(renderLine));
  $('truncated').hidden = lines.length <= MAX_LINES;
  $('truncated').textContent = `Showing the first ${MAX_LINES.toLocaleString()} of ${lines.length.toLocaleString()} lines.`;
}

// Header lines are styled; letters that are not A, C, G or T are highlighted.
function renderLine(line) {
  const row = el('span', 'line');
  if (line.startsWith('>') || line.startsWith(';')) {
    row.append(el('span', 'hdr', line));
    return row;
  }
  for (const part of line.split(/([^ACGTacgt\s]+)/)) {
    if (!part) continue;
    row.append(/[^ACGTacgt\s]/.test(part) ? el('mark', 'bad', part) : document.createTextNode(part));
  }
  return row;
}

function renderReport(entry) {
  const box = $('report');
  const head = el('div', `verdict verdict-${entry.state}`);
  head.append(el('span', 'verdict-icon'), el('span', 'verdict-label', LABELS[entry.state]));
  const parts = [head];

  if (entry.message) parts.push(el('p', 'verdict-text', entry.message));

  const records = entry.result?.records;
  if (records) {
    const bad = records.filter((r) => !r.valid).length;
    parts.push(el('p', 'verdict-text', bad
      ? `${bad} of ${records.length} sequence${records.length === 1 ? '' : 's'} failed.`
      : records.length === 1 ? 'The sequence contains only A, C, G and T.' : `All ${records.length} sequences contain only A, C, G and T.`));
    const facts = el('dl', 'facts');
    for (const [k, v] of [['Encoding', entry.encoding], ['Sequences', records.length], ['Total bases', sum(records.map((r) => r.length)).toLocaleString()]]) {
      facts.append(el('dt', '', k), el('dd', '', String(v)));
    }
    parts.push(facts, el('h3', 'records-title', 'Sequences'), renderRecords(records));
  }
  box.replaceChildren(...parts);
}

function renderRecords(records) {
  const ul = el('ul', 'records');
  ul.setAttribute('role', 'list');
  for (const r of records) {
    const li = el('li', `record ${r.valid ? 'ok' : 'bad'}`);
    const top = el('div', 'record-top');
    const name = el('span', 'record-name', r.header);
    name.title = r.header;
    top.append(name, el('span', 'record-badge', r.valid ? 'Pass' : 'Fail'));
    li.append(top, el('div', 'record-meta', r.valid
      ? `${r.length.toLocaleString()} bp · GC ${(r.gc * 100).toFixed(1)}%`
      : `${r.length.toLocaleString()} bp · ${r.reason}`));
    ul.append(li);
  }
  return ul;
}

const sum = (xs) => xs.reduce((a, b) => a + b, 0);
const formatSize = (n) => (n < 1024 ? `${n} B` : n < 1024 ** 2 ? `${(n / 1024).toFixed(1)} KB` : `${(n / 1024 ** 2).toFixed(2)} MB`);

// ---- upload wiring (skipped when the module is imported by the tests) ----

if (typeof document !== 'undefined') {
  const input = $('files');
  const zone = $('dropzone');
  input.addEventListener('change', () => { addFiles(input.files); input.value = ''; });
  zone.addEventListener('dragover', (e) => { e.preventDefault(); zone.classList.add('over'); });
  zone.addEventListener('dragleave', () => zone.classList.remove('over'));
  zone.addEventListener('drop', (e) => { e.preventDefault(); zone.classList.remove('over'); addFiles(e.dataTransfer.files); });
}
