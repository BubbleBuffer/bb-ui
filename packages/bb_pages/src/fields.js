// The front matter: which fields each template has, and what is allowed in them.
import { parseDocument } from 'yaml';

export const TINTS = ['sky', 'lilac', 'mint', 'butter', 'peach', 'rose'];
export const TEMPLATES = ['home', 'project', 'post', 'wiki'];

const text = { allowed: 'text', ok: (v) => typeof v === 'string' && v.trim() !== '' };
const number = { allowed: 'a number', ok: (v) => typeof v === 'number' && Number.isFinite(v) };
const flag = { allowed: 'true or false', ok: (v) => typeof v === 'boolean' };
const names = {
  allowed: 'a list of texts, such as [one, two]',
  ok: (v) => Array.isArray(v) && v.every((item) => text.ok(item)),
};
const date = {
  allowed: 'a date written as 2026-05-31',
  ok: (v) => typeof v === 'string' && /^\d{4}-\d\d-\d\d$/.test(v)
    && !Number.isNaN(Date.parse(v)) && new Date(v).toISOString().startsWith(v),
};
const links = {
  allowed: 'one "label: address" per line',
  ok: (v) => isMap(v) && Object.values(v).every((item) => text.ok(item)),
};
const template = { allowed: TEMPLATES.join(', '), ok: (v) => TEMPLATES.includes(v) };
const tint = { allowed: TINTS.join(', '), ok: (v) => TINTS.includes(v) };

const FIELDS = {
  home: { template, title: text, tagline: text },
  project: {
    template, title: text, tagline: text, stage: text, icon: text, tint, order: number,
    links, related: names, published: flag,
  },
  post: { template, title: text, description: text, date, tags: names, published: flag },
  wiki: { template, title: text, menu: text, order: number },
  // The blog's own page, blog/index.md.
  blog: { title: text },
};

const isMap = (v) => typeof v === 'object' && v !== null && !Array.isArray(v);

/**
 * Takes the front matter off a file. The body keeps its line numbers.
 * @param {string} source
 * @returns {{data: Record<string, any>, body: string, lines: Record<string, number>, problem?: {line: number, message: string}}}
 */
export function splitFrontMatter(source) {
  const body = source.replace(/^\uFEFF/, '').replace(/\r\n?/g, '\n');
  const match = /^---[ \t]*\n([\s\S]*?)(?:^|\n)---[ \t]*(?:\n|$)/.exec(body);
  if (!match) return { data: {}, body, lines: {} };
  const blank = '\n'.repeat(match[0].split('\n').length - 1);
  const rest = { body: blank + body.slice(match[0].length), lines: {} };
  match[1].split('\n').forEach((line, i) => {
    const key = /^["']?([\w-]+)["']?\s*:/.exec(line);
    if (key) rest.lines[key[1]] ??= i + 2;
  });
  const parsed = readYaml(match[1], 1);
  if (parsed.problem) return { data: {}, ...rest, problem: parsed.problem };
  const data = parsed.data ?? {};
  if (!isMap(data)) return { data: {}, ...rest, problem: { line: 2, message: 'the front matter must be "field: value" lines' } };
  return { data, ...rest };
}

/** @param {string} source @param {number} before the lines of the file above it */
export function readYaml(source, before) {
  const doc = parseDocument(source);
  const error = doc.errors[0];
  if (error) {
    const line = before + (error.linePos?.[0].line ?? 1);
    return { problem: { line, message: `not valid YAML: ${error.message.split('\n')[0].replace(/ at line .*$/, '')}` } };
  }
  try {
    return { data: doc.toJS() };
  } catch (e) {
    return { problem: { line: before + 1, message: `not valid YAML: ${e.message}` } };
  }
}

/**
 * What is wrong with the fields of one file.
 * @param {string} kind @param {Record<string, any>} data @param {Record<string, number>} lines
 */
export function checkFields(kind, data, lines) {
  const fields = FIELDS[kind];
  const problems = [];
  for (const [name, value] of Object.entries(data)) {
    const line = lines[name];
    const field = Object.hasOwn(fields, name) ? fields[name] : null;
    if (!field) {
      problems.push({ line, message: `unknown field "${name}"; a ${kind} page has: ${Object.keys(fields).join(', ')}` });
    } else if (!field.ok(value)) {
      problems.push({ line, message: `"${name}" must be ${field === template || field === tint ? 'one of: ' : ''}${field.allowed}` });
    }
  }
  return problems;
}
