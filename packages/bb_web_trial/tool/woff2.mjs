// woff2.mjs <in.ttf> <out.woff2>: a TrueType font as WOFF2. The tables are
// compressed as they are; glyf and loca are not transformed.
import fs from 'node:fs';
import zlib from 'node:zlib';

// The tags WOFF2 names by number.
const known = ('cmap head hhea hmtx maxp name OS/2 post cvt_ fpgm glyf loca prep CFF_ VORG EBDT EBLC gasp hdmx kern LTSH PCLT VDMX vhea vmtx BASE GDEF GPOS GSUB EBSC JSTF MATH CBDT CBLC COLR CPAL SVG_ sbix acnt avar bdat bloc bsln cvar fdsc feat fmtx fvar gvar hsty just lcar mort morx opbd prop trak Zapf Silf Glat Gloc Feat Sill')
  .split(' ').map((tag) => tag.replace('_', ' '));

const [from, to] = process.argv.slice(2);
const font = fs.readFileSync(from);
const tables = Array.from({ length: font.readUInt16BE(4) }, (_, i) => {
  const at = 12 + i * 16, start = font.readUInt32BE(at + 8);
  return { tag: font.toString('latin1', at, at + 4), data: font.subarray(start, start + font.readUInt32BE(at + 12)) };
});
// loca follows glyf at once, as the format asks.
const loca = tables.findIndex((t) => t.tag === 'loca');
if (loca >= 0) {
  const [table] = tables.splice(loca, 1);
  tables.splice(tables.findIndex((t) => t.tag === 'glyf') + 1, 0, table);
}

const base128 = (n) => {
  const bytes = [n & 127];
  for (let rest = n >>> 7; rest; rest >>>= 7) bytes.unshift((rest & 127) | 128);
  return bytes;
};
const directory = Buffer.from(tables.flatMap(({ tag, data }) => {
  const number = known.indexOf(tag);
  // Version 3 says of glyf and loca that they are as they were.
  const version = tag === 'glyf' || tag === 'loca' ? 3 : 0;
  return [(version << 6) | (number < 0 ? 63 : number), ...(number < 0 ? Buffer.from(tag, 'latin1') : []), ...base128(data.length)];
}));
const whole = Buffer.concat(tables.map((t) => t.data));
const packed = zlib.brotliCompressSync(whole, {
  params: {
    [zlib.constants.BROTLI_PARAM_MODE]: zlib.constants.BROTLI_MODE_FONT,
    [zlib.constants.BROTLI_PARAM_QUALITY]: 11,
    [zlib.constants.BROTLI_PARAM_SIZE_HINT]: whole.length,
  },
});
const length = Math.ceil((48 + directory.length + packed.length) / 4) * 4;
const out = Buffer.alloc(length);
out.write('wOF2', 0, 'latin1');
font.copy(out, 4, 0, 4);
out.writeUInt32BE(length, 8);
out.writeUInt16BE(tables.length, 12);
out.writeUInt32BE(tables.reduce((sum, t) => sum + Math.ceil(t.data.length / 4) * 4, 12 + 16 * tables.length), 16);
out.writeUInt32BE(packed.length, 20);
out.writeUInt16BE(1, 24);
directory.copy(out, 48);
packed.copy(out, 48 + directory.length);
fs.writeFileSync(to, out);
