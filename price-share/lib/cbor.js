// Minimal CBOR (RFC 8949) decoder for the data Auctionator saves.
// Maps become JS Map objects (keys keep their type), arrays become arrays,
// byte and text strings become JS strings (bytes as latin1, so nothing is lost).
'use strict';

function decode(buf) {
  let pos = 0;
  const need = (n) => { if (pos + n > buf.length) throw new Error('CBOR data ends early'); };
  const u8 = () => { need(1); return buf[pos++]; };

  function readLength(info) {
    if (info < 24) return info;
    if (info === 24) return u8();
    if (info === 25) { need(2); const v = buf.readUInt16BE(pos); pos += 2; return v; }
    if (info === 26) { need(4); const v = buf.readUInt32BE(pos); pos += 4; return v; }
    if (info === 27) { need(8); const v = Number(buf.readBigUInt64BE(pos)); pos += 8; return v; }
    if (info === 31) return -1; // indefinite
    throw new Error('bad CBOR length ' + info);
  }

  function readString(major, len) {
    if (len === -1) {
      let s = '';
      for (;;) {
        if (buf[pos] === 0xff) { pos++; return s; }
        const ib = u8();
        s += readString(ib >> 5, readLength(ib & 31));
      }
    }
    need(len);
    const s = buf.toString(major === 3 ? 'utf8' : 'latin1', pos, pos + len);
    pos += len;
    return s;
  }

  function item() {
    const ib = u8();
    const major = ib >> 5, info = ib & 31;
    switch (major) {
      case 0: return readLength(info);
      case 1: return -1 - readLength(info);
      case 2: case 3: return readString(major, readLength(info));
      case 4: {
        const len = readLength(info), arr = [];
        if (len === -1) { while (buf[pos] !== 0xff) arr.push(item()); pos++; }
        else for (let i = 0; i < len; i++) arr.push(item());
        return arr;
      }
      case 5: {
        const len = readLength(info), map = new Map();
        if (len === -1) { while (buf[pos] !== 0xff) { const k = item(); map.set(k, item()); } pos++; }
        else for (let i = 0; i < len; i++) { const k = item(); map.set(k, item()); }
        return map;
      }
      case 6: readLength(info); return item(); // tag: ignore, keep the value
      case 7: {
        if (info === 20) return false;
        if (info === 21) return true;
        if (info === 22 || info === 23) return null;
        if (info === 25) { need(2); const v = halfToFloat(buf.readUInt16BE(pos)); pos += 2; return v; }
        if (info === 26) { need(4); const v = buf.readFloatBE(pos); pos += 4; return v; }
        if (info === 27) { need(8); const v = buf.readDoubleBE(pos); pos += 8; return v; }
        if (info < 24) return null;
        if (info === 24) { u8(); return null; }
        throw new Error('bad CBOR simple value ' + info);
      }
    }
  }

  const v = item();
  return v;
}

function halfToFloat(h) {
  const s = (h & 0x8000) ? -1 : 1, e = (h >> 10) & 0x1f, f = h & 0x3ff;
  if (e === 0) return s * Math.pow(2, -14) * (f / 1024);
  if (e === 31) return f ? NaN : s * Infinity;
  return s * Math.pow(2, e - 15) * (1 + f / 1024);
}

module.exports = { decode };
