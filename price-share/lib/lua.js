// Reads WoW SavedVariables files (Lua assignments of plain data) byte for byte,
// and writes Lua tables back out.
// Tables become JS Map objects so number and string keys stay distinct.
// Strings are latin1 JS strings: one char per byte, so binary data survives.
'use strict';

class LuaParser {
  constructor(buf) { this.b = buf; this.p = 0; }

  error(msg) { throw new Error(`${msg} at byte ${this.p}`); }

  skip() {
    const b = this.b;
    for (;;) {
      const c = b[this.p];
      if (c === 0x20 || c === 0x09 || c === 0x0a || c === 0x0d || c === 0x0b || c === 0x0c) { this.p++; continue; }
      if (c === 0x2d && b[this.p + 1] === 0x2d) { // comment
        this.p += 2;
        const lvl = this.longBracketLevel();
        if (lvl >= 0) { this.readLongBracket(lvl); continue; }
        while (this.p < b.length && b[this.p] !== 0x0a) this.p++;
        continue;
      }
      if (c === 0xef && b[this.p + 1] === 0xbb && b[this.p + 2] === 0xbf) { this.p += 3; continue; } // BOM
      return;
    }
  }

  // If at "[" "="* "[", return the number of "="; else -1. Doesn't move.
  longBracketLevel() {
    if (this.b[this.p] !== 0x5b) return -1;
    let q = this.p + 1, lvl = 0;
    while (this.b[q] === 0x3d) { q++; lvl++; }
    return this.b[q] === 0x5b ? lvl : -1;
  }

  readLongBracket(lvl) {
    this.p += lvl + 2;
    if (this.b[this.p] === 0x0d) this.p++;
    if (this.b[this.p] === 0x0a) this.p++;
    const close = ']' + '='.repeat(lvl) + ']';
    const end = this.b.indexOf(close, this.p, 'latin1');
    if (end < 0) this.error('unclosed long string');
    const s = this.b.toString('latin1', this.p, end);
    this.p = end + close.length;
    return s;
  }

  name() {
    const m = /^[A-Za-z_][A-Za-z0-9_]*/.exec(this.b.toString('latin1', this.p, this.p + 256));
    if (!m) return null;
    this.p += m[0].length;
    return m[0];
  }

  value() {
    this.skip();
    const c = this.b[this.p];
    if (c === 0x7b) return this.table();
    if (c === 0x22 || c === 0x27) return this.string();
    if (c === 0x5b && this.longBracketLevel() >= 0) return this.readLongBracket(this.longBracketLevel());
    if (c === 0x2d || c === 0x2e || (c >= 0x30 && c <= 0x39)) return this.number();
    const start = this.p, n = this.name();
    if (n === 'true') return true;
    if (n === 'false') return false;
    if (n === 'nil') return null;
    this.p = start;
    this.error('unexpected value');
  }

  number() {
    const m = /^-?\s*(0[xX][0-9a-fA-F]+|(\d+\.?\d*|\.\d+)([eE][+-]?\d+)?|inf|nan)/.exec(this.b.toString('latin1', this.p, this.p + 64));
    if (!m) this.error('bad number');
    this.p += m[0].length;
    const t = m[0].replace(/\s/g, '');
    if (/0[xX]/.test(t)) return (t[0] === '-' ? -1 : 1) * parseInt(t.replace('-', ''), 16);
    return Number(t);
  }

  string() {
    const b = this.b, q = b[this.p++];
    const out = [];
    for (;;) {
      if (this.p >= b.length) this.error('unclosed string');
      let c = b[this.p++];
      if (c === q) break;
      if (c !== 0x5c) { out.push(c); continue; }
      c = b[this.p++];
      switch (c) {
        case 0x6e: out.push(10); break;   // n
        case 0x72: out.push(13); break;   // r
        case 0x74: out.push(9); break;    // t
        case 0x61: out.push(7); break;    // a
        case 0x62: out.push(8); break;    // b
        case 0x66: out.push(12); break;   // f
        case 0x76: out.push(11); break;   // v
        case 0x0a: out.push(10); if (b[this.p] === 0x0d) this.p++; break; // backslash-newline
        case 0x0d: out.push(10); if (b[this.p] === 0x0a) this.p++; break;
        case 0x78: { // \xXX
          out.push(parseInt(b.toString('latin1', this.p, this.p + 2), 16)); this.p += 2; break;
        }
        case 0x7a: // \z skips whitespace
          while ([0x20, 0x09, 0x0a, 0x0d, 0x0b, 0x0c].includes(b[this.p])) this.p++;
          break;
        default:
          if (c >= 0x30 && c <= 0x39) { // \ddd
            let n = c - 0x30, k = 1;
            while (k < 3 && b[this.p] >= 0x30 && b[this.p] <= 0x39) { n = n * 10 + b[this.p++] - 0x30; k++; }
            out.push(n & 0xff);
          } else out.push(c); // \\ \" \' and anything else
      }
    }
    return Buffer.from(out).toString('latin1');
  }

  // Returns a Map. With track = true, also records each entry's value span.
  table(track) {
    this.p++; // {
    const t = new Map(), spans = track ? new Map() : null;
    let n = 1;
    for (;;) {
      this.skip();
      const c = this.b[this.p];
      if (c === 0x7d) { this.p++; break; }
      let key;
      if (c === 0x5b && this.longBracketLevel() < 0) {
        this.p++; key = this.value(); this.skip();
        if (this.b[this.p] !== 0x5d) this.error('expected ]');
        this.p++; this.skip();
        if (this.b[this.p] !== 0x3d) this.error('expected =');
        this.p++;
      } else {
        const start = this.p, nm = this.name();
        this.skip();
        if (nm && !['true', 'false', 'nil'].includes(nm) && this.b[this.p] === 0x3d) { key = nm; this.p++; }
        else { this.p = start; key = n++; }
      }
      this.skip();
      const vStart = this.p;
      const v = this.value();
      if (spans) spans.set(key, [vStart, this.p]);
      if (v !== null) t.set(key, v);
      this.skip();
      if (this.b[this.p] === 0x2c || this.b[this.p] === 0x3b) this.p++;
    }
    if (spans) t.spans = spans;
    return t;
  }

  // Top level: NAME = value, repeated. Returns { name: {value, start, end} }.
  file(trackNames) {
    const out = {};
    for (;;) {
      this.skip();
      if (this.p >= this.b.length) return out;
      const nm = this.name();
      if (!nm) this.error('expected a variable name');
      this.skip();
      if (this.b[this.p] !== 0x3d) this.error('expected =');
      this.p++; this.skip();
      const start = this.p;
      const track = trackNames.includes(nm) && this.b[this.p] === 0x7b;
      const value = track ? this.table(true) : this.value();
      out[nm] = { value, start, end: this.p };
    }
  }
}

function parseSavedVariables(buf, trackNames = []) {
  return new LuaParser(buf).file(trackNames);
}

// --- writing ---
function quote(s) {
  let out = '"';
  for (let i = 0; i < s.length; i++) {
    const c = s.charCodeAt(i);
    if (c === 0x22) out += '\\"';
    else if (c === 0x5c) out += '\\\\';
    else if (c < 0x20 || c === 0x7f) out += '\\' + c.toString().padStart(3, '0');
    else out += s[i];
  }
  return out + '"';
}

function num(n) {
  if (Number.isInteger(n)) return String(n);
  if (!Number.isFinite(n)) return n > 0 ? '1/0' : n < 0 ? '-1/0' : '0/0';
  return String(n);
}

// Writes a value as Lua text. Plain objects and Maps both become tables.
function toLua(v, indent = '') {
  if (v === null || v === undefined) return 'nil';
  if (typeof v === 'boolean') return v ? 'true' : 'false';
  if (typeof v === 'number') return num(v);
  if (typeof v === 'string') return quote(v);
  const entries = v instanceof Map ? [...v.entries()] : Object.entries(v);
  if (entries.length === 0) return '{}';
  const inner = indent + '\t';
  const parts = entries.map(([k, val]) => {
    const key = typeof k === 'number' ? `[${num(k)}]` : `[${quote(String(k))}]`;
    return `${inner}${key} = ${toLua(val, inner)},`;
  });
  return '{\n' + parts.join('\n') + '\n' + indent + '}';
}

module.exports = { parseSavedVariables, toLua, quote };
