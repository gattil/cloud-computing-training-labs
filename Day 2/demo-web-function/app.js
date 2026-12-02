// The web app: serves the page in public/ and one API route, POST /api/validate.
// It does not validate DNA itself. For every sequence in a file it calls the
// Lab 1 function (an *event* function) and reads its answer.
import express from 'express';
import helmet from 'helmet';
import { fileURLToPath } from 'node:url';

const MAX_RECORDS = 100; // sequences per file; each one is a Lambda call
const BATCH = 10; // Lambda calls in flight at once

// Splits FASTA text into records: a ">name" line followed by sequence lines.
// A file with no ">" line is treated as one unnamed sequence.
export function parseFasta(text) {
  const records = [];
  let current = null;
  for (const raw of text.split(/\r?\n/)) {
    const line = raw.trim();
    if (!line || line.startsWith(';')) continue;
    if (line.startsWith('>')) {
      current = { header: line.slice(1).trim() || '(no name)', sequence: '' };
      records.push(current);
    } else {
      if (!current) records.push((current = { header: '(no name)', sequence: '' }));
      current.sequence += line.replace(/\s+/g, '');
    }
  }
  return records;
}

// Lab 1 only counts A, C, G and T. If the counts do not add up to the
// length, the sequence contains letters that are not DNA.
export function verdict(body) {
  const { A = 0, C = 0, G = 0, T = 0 } = body.nucleotide_counts ?? {};
  const length = body.sequence_length ?? 0;
  const other = length - (A + C + G + T);
  if (length === 0) return { valid: false, reason: 'Empty sequence' };
  if (other > 0) return { valid: false, reason: `${other} character${other === 1 ? ' is' : 's are'} not A, C, G or T` };
  return { valid: true, gc: (G + C) / length };
}

// invoke(sequence) returns the Lab 1 body: { sequence_length, nucleotide_counts }.
export function createApp({ invoke }) {
  const app = express();
  // The Lambda endpoint is HTTPS-only already; upgrading would break plain-http localhost in some browsers.
  app.use(helmet({ contentSecurityPolicy: { directives: { upgradeInsecureRequests: null } } }));
  app.use(express.static(fileURLToPath(new URL('./public', import.meta.url))));
  app.use(express.json({ limit: '2mb' })); // a 1 MB file grows when escaped as JSON

  app.post('/api/validate', async (req, res) => {
    const text = req.body?.text;
    if (typeof text !== 'string') return res.status(400).json({ error: 'Send JSON: { "text": "<file content>" }' });

    const records = parseFasta(text);
    if (records.length === 0) return res.status(422).json({ error: 'No sequence found in this file' });
    if (records.length > MAX_RECORDS) {
      return res.status(413).json({ error: `Too many sequences (${records.length}); the demo accepts up to ${MAX_RECORDS} per file` });
    }

    try {
      const results = [];
      for (let i = 0; i < records.length; i += BATCH) {
        const batch = records.slice(i, i + BATCH);
        // Uppercase first: soft-masked bases (acgt) are valid DNA, and Lab 1 counts capitals only.
        const bodies = await Promise.all(batch.map((r) => invoke(r.sequence.toUpperCase())));
        bodies.forEach((body, j) => results.push({
          header: batch[j].header,
          length: body.sequence_length,
          counts: body.nucleotide_counts,
          ...verdict(body),
        }));
      }
      res.json({ valid: results.every((r) => r.valid), records: results });
    } catch (err) {
      console.error('validator call failed', err);
      res.status(502).json({ error: 'The validator function did not answer. Try again in a moment.' });
    }
  });

  // Malformed or oversized JSON: answer in JSON, never with a stack trace.
  app.use((err, req, res, next) => {
    if (err.type === 'entity.too.large') return res.status(413).json({ error: 'File too large (limit 1 MB)' });
    if (err.type === 'entity.parse.failed') return res.status(400).json({ error: 'Request body is not valid JSON' });
    next(err);
  });

  return app;
}
