// Runs without AWS: the Lab 1 call is replaced by the same counting, done locally.
// Run with: npm test
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { createApp, parseFasta } from '../app.js';
import { decode } from '../public/main.js';

const count = async (sequence) => ({
  sequence_length: sequence.length,
  nucleotide_counts: Object.fromEntries([...'ACGT'].map((b) => [b, sequence.split(b).length - 1])),
});

async function post(invoke, body) {
  const server = createApp({ invoke }).listen(0);
  try {
    const res = await fetch(`http://127.0.0.1:${server.address().port}/api/validate`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: typeof body === 'string' ? body : JSON.stringify(body),
    });
    return { status: res.status, data: await res.json() };
  } finally {
    server.close();
  }
}

test('parseFasta joins wrapped lines and keeps one record per header', () => {
  assert.deepEqual(parseFasta('>a desc\r\nACGT\nac\n\n>b\nTT\n'), [
    { header: 'a desc', sequence: 'ACGTac' },
    { header: 'b', sequence: 'TT' },
  ]);
  assert.deepEqual(parseFasta('ACGT\n'), [{ header: '(no name)', sequence: 'ACGT' }]);
});

test('valid file passes, lowercase counts as DNA', async () => {
  const { status, data } = await post(count, { text: '>x\nACGTacgt\n>y\nGGCC\n' });
  assert.equal(status, 200);
  assert.equal(data.valid, true);
  assert.equal(data.records[1].gc, 1);
});

test('one bad record fails the file and says why', async () => {
  const { data } = await post(count, { text: '>ok\nACGT\n>bad\nACXGTN\n' });
  assert.equal(data.valid, false);
  assert.deepEqual(data.records.map((r) => r.valid), [true, false]);
  assert.equal(data.records[1].reason, '2 characters are not A, C, G or T');
});

test('errors come back as JSON with a readable message', async () => {
  assert.equal((await post(count, { text: '\n\n' })).status, 422);
  assert.equal((await post(count, { nope: 1 })).status, 400);
  assert.equal((await post(count, '{not json')).status, 400);
  assert.equal((await post(count, { text: '>x\nA\n'.repeat(101) })).status, 413);
  const failing = async () => { throw new Error('boom'); };
  const { status, data } = await post(failing, { text: 'ACGT' });
  assert.equal(status, 502);
  assert.doesNotMatch(data.error, /boom/);
});

test('decode picks the right encoding', () => {
  const bytes = (...b) => new Uint8Array(b);
  assert.equal(decode(new TextEncoder().encode('>a\nACGT')).encoding, 'ASCII');
  assert.equal(decode(new TextEncoder().encode('>Müller\nACGT')).encoding, 'UTF-8');
  assert.deepEqual(decode(bytes(0x3e, 0xfc, 0x0a, 0x41)), { text: '>ü\nA', encoding: 'Windows-1252' });
  assert.deepEqual(decode(bytes(0xff, 0xfe, 0x41, 0x00)), { text: 'A', encoding: 'UTF-16 LE' });
  assert.ok(decode(bytes(0x1f, 0x8b, 0x08)).error);
  assert.ok(decode(bytes(0x41, 0x00, 0x42)).error);
});
