// Both kits have the same components, with the same props, and shared scenarios
// use all of them. Reads the Dart and TypeScript source as text, so it needs
// neither toolchain.
//
//   node parity/pairs.mjs [--root DIR] [--base REF] [--approved]
//
// --base compares exceptions.json, tolerance.json and backlog.json with REF:
// the backlog can only get shorter, and the other two change only with the
// owner's approval (--approved, set by CI from the pull request's label).

import { execFileSync } from "node:child_process";
import { existsSync, readFileSync, readdirSync } from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const approvalLabel = "parity-exception-approved";

/** Blanks comments and string contents, keeping every other character in place. */
export function mask(source) {
  return source.replace(
    /\/\*[\s\S]*?\*\/|\/\/[^\n]*|'''[\s\S]*?'''|"""[\s\S]*?"""|'(?:\\.|[^'\\\n])*'|"(?:\\.|[^"\\\n])*"/g,
    (match) => match.replace(/[^\n]/g, " "),
  );
}

const closers = { "(": ")", "{": "}", "[": "]" };

/** The index of the bracket that closes the one at `open`. */
function closing(text, open) {
  const stack = [];
  for (let i = open; i < text.length; i++) {
    const c = text[i];
    if (closers[c]) stack.push(closers[c]);
    else if (c === stack.at(-1)) {
      stack.pop();
      if (stack.length === 0) return i;
    }
  }
  throw new Error(`Unclosed ${text[open]} in: ${text.slice(open, open + 60)}`);
}

/** Splits at `separator` outside brackets and type arguments. */
function splitTop(text, separators) {
  const parts = [];
  let depth = 0;
  let start = 0;
  for (let i = 0; i < text.length; i++) {
    const c = text[i];
    if ("({[<".includes(c)) depth++;
    else if (")}]".includes(c) || (c === ">" && text[i - 1] !== "=")) depth--;
    else if (depth === 0 && separators.includes(c)) {
      parts.push(text.slice(start, i));
      start = i + 1;
    }
  }
  parts.push(text.slice(start));
  return parts.map((part) => part.trim()).filter(Boolean);
}

/** Names in a Dart parameter list, `{...}` and `[...]` groups included. */
function dartParameters(list) {
  return splitTop(list, ",").flatMap((part) => {
    if (part.startsWith("{") || part.startsWith("[")) return dartParameters(part.slice(1, -1));
    const name = part.split(/\s=[^=>]|=(?![=>])/)[0].trim().match(/(\w+)(?:\([^()]*\)\??)?$/)?.[1];
    return name ? [name] : [];
  });
}

const widgetRoots = ["StatelessWidget", "StatefulWidget", "InheritedWidget", "LeafRenderObjectWidget", "SingleChildRenderObjectWidget", "MultiChildRenderObjectWidget", "CustomPainterWidget"];

/** Public widgets and `show…` functions, each with its props; and enums. */
export function readDart(sources) {
  const classes = [];
  const components = new Map();
  const enums = new Map();
  for (const [file, source] of sources) {
    const text = mask(source);
    for (const match of text.matchAll(/^(?:abstract |final |base |sealed |interface )*class (\w+)(?:<[^{]*?>)?\s+extends\s+(\w+)[^{]*\{/gm)) {
      const open = match.index + match[0].length - 1;
      classes.push({ file, name: match[1], parent: match[2], body: text.slice(open + 1, closing(text, open)) });
    }
    for (const match of text.matchAll(/^enum (\w+)[^{]*\{/gm)) {
      const open = match.index + match[0].length - 1;
      const values = splitTop(text.slice(open + 1, closing(text, open)).split(";")[0], ",");
      enums.set(match[1], values.map((value) => value.match(/\w+/)[0]));
    }
    for (const match of text.matchAll(/^\w[\w<>?, ]* (show[A-Z]\w*)(?:<[^(]*>)?\(/gm)) {
      const open = match.index + match[0].length - 1;
      const props = dartParameters(text.slice(open + 1, closing(text, open)));
      components.set(match[1], { file, props: props.filter((name) => name !== "context"), types: {} });
    }
  }
  const widgets = new Set(widgetRoots);
  for (let grew = true; grew; ) {
    grew = false;
    for (const { name, parent } of classes) {
      if (widgets.has(parent) && !widgets.has(name)) grew = Boolean(widgets.add(name));
    }
  }
  for (const { file, name, body } of classes) {
    if (!widgets.has(name) || name.startsWith("_")) continue;
    const props = new Set();
    const types = {};
    for (const match of body.matchAll(new RegExp(`(?<![\\w.])${name}(?:\\.(\\w+))?\\(`, "g"))) {
      // A constructor starts a member: nothing but modifiers stand before it.
      const before = body.slice(0, match.index).match(/(?:^|[;}])\s*(?:const\s+|factory\s+)*$/);
      if (!before || match[1]?.startsWith("_")) continue;
      const open = match.index + match[0].length - 1;
      for (const prop of dartParameters(body.slice(open + 1, closing(body, open)))) props.add(prop);
    }
    for (const match of body.matchAll(/\bfinal ([\w<>]+)\?? ([\w, ]+);/g)) {
      for (const field of match[2].split(",")) types[field.trim()] = match[1];
    }
    components.set(name, { file, props: [...props], types });
  }
  return { components, enums };
}

/** Exported components and `show…` functions of the web kit, with their props. */
export function readWeb(sources) {
  const components = new Map();
  const interfaces = new Map();
  for (const [, source] of sources) {
    const text = mask(source);
    for (const match of text.matchAll(/^export interface (\w+)(?:<[^{]*>)?[^{]*\{/gm)) {
      const open = match.index + match[0].length - 1;
      const members = splitTop(text.slice(open + 1, closing(text, open)), ";\n");
      interfaces.set(match[1], members.flatMap((member) => member.match(/^(?:readonly )?(\w+)\??\s*[:(]/)?.[1] ?? []));
    }
  }
  for (const [file, source] of sources) {
    const text = mask(source);
    for (const match of text.matchAll(/^export (?:async )?function ([A-Z]\w*|show[A-Z]\w*)(?:<[^(]*>)?\(/gm)) {
      const open = match.index + match[0].length - 1;
      const parameters = text.slice(open + 1, closing(text, open));
      const props = [...parameters.matchAll(/:\s*(\w+)/g)].flatMap((type) => interfaces.get(type[1]) ?? []);
      components.set(match[1], { file, props: [...new Set(props)] });
    }
  }
  return components;
}

const steps = new Set(["tap", "tapAt", "hover", "press", "release", "type", "key", "wait"]);

/** Which components, props, enum values and states the scenarios use. */
export function readScenarios(scenarios) {
  const used = new Map();
  const problems = [];
  const visit = (node, states) => {
    if (Array.isArray(node)) return node.forEach((child) => visit(child, states));
    if (!node || typeof node !== "object") return;
    for (const [name, value] of Object.entries(node)) {
      if (/^([A-Z]|show[A-Z])/.test(name) && value && typeof value === "object") {
        const entry = used.get(name) ?? used.set(name, { props: new Map(), states: new Set() }).get(name);
        for (const [prop, set] of Object.entries(value)) {
          const values = entry.props.get(prop) ?? entry.props.set(prop, new Set()).get(prop);
          values.add(set);
        }
        for (const state of states(value)) entry.states.add(state);
      }
      visit(value, states);
    }
  };
  for (const [file, scenario] of scenarios) {
    for (const example of scenario.cases) {
      const taken = example.steps ?? [];
      for (const step of taken) {
        if (Object.keys(step).length !== 1 || !steps.has(Object.keys(step)[0])) {
          problems.push(`${file}: "${example.name}" has an unknown step ${JSON.stringify(step)}`);
        }
      }
      const targets = (props, value) => value === props.key || value === `label:${props.label ?? props.semanticLabel}`;
      const states = (props) => [
        ...(taken.some((step) => targets(props, step.hover)) ? ["hover"] : []),
        ...(taken.some((step) => targets(props, step.press)) ? ["press"] : []),
        ...(taken.some((step) => step.key?.endsWith("Tab")) ? ["focus"] : []),
        ...(example.disabled?.includes(props.intent) ? ["disabled"] : []),
      ];
      visit(example.child, states);
      visit(Object.values(example.opens ?? {}), states);
    }
  }
  return { used, problems };
}

const controlStates = { hover: "a hover step", press: "a press step", focus: "a Tab step", disabled: "a case with its intent in `disabled`" };

/** Every way the two kits and the scenarios disagree, one line each. */
export function check({ dart, web, scenarios, exceptions, backlog }) {
  const problems = [...scenarios.problems];
  const onlyFlutter = exceptions.components?.flutter ?? {};
  const onlyWeb = exceptions.components?.web ?? {};
  const waiting = new Set(backlog.components);

  for (const [name, { file }] of dart.components) {
    if (web.has(name) || waiting.has(name) || name in onlyFlutter) continue;
    problems.push(`${name} (${file}) is only in the Flutter kit. Add \`export function ${name}(props: ${name}Props)\` to packages/bb_web/src/components and cover it in parity/scenarios/${name}.json.`);
  }
  for (const [name, { file }] of web) {
    if (dart.components.has(name) || name in onlyWeb) continue;
    problems.push(`${name} (${file}) is only in the web kit. Add the widget ${name} to packages/bb_ui/lib and cover it in parity/scenarios/${name}.json.`);
  }
  for (const name of waiting) {
    if (!dart.components.has(name)) problems.push(`parity/backlog.json lists ${name}, which the Flutter kit does not have. Remove it.`);
    else if (web.has(name)) problems.push(`parity/backlog.json lists ${name}, which the web kit has now. Remove it.`);
  }
  for (const [name, known, kit] of [
    ...Object.keys(onlyFlutter).map((name) => [name, dart.components.has(name) && !web.has(name), "Flutter"]),
    ...Object.keys(onlyWeb).map((name) => [name, web.has(name) && !dart.components.has(name), "web"]),
  ]) {
    if (!known) problems.push(`parity/exceptions.json says ${name} is only in the ${kit} kit, which is not so. Remove it.`);
  }

  const enumValues = new Map();
  for (const [name, { props: flutterProps, types }] of dart.components) {
    const component = web.get(name);
    if (!component) continue;
    const excused = exceptions.props?.[name] ?? {};
    const flutter = new Set(flutterProps.filter((prop) => prop !== "key"));
    const webProps = new Set(component.props.filter((prop) => prop !== "id"));
    for (const [side, own, other, where] of [
      ["flutter", flutter, webProps, component.file],
      ["web", webProps, flutter, dart.components.get(name).file],
    ]) {
      for (const prop of own) {
        if (!other.has(prop) && !excused[side]?.[prop]) {
          problems.push(`${name}.${prop} is only in the ${side === "flutter" ? "Flutter" : "web"} kit. Add it to ${where}.`);
        }
      }
      for (const prop of Object.keys(excused[side] ?? {})) {
        if (!own.has(prop) || other.has(prop)) problems.push(`parity/exceptions.json excuses ${name}.${prop} (${side}), which needs no exception. Remove it.`);
      }
    }

    const use = scenarios.used.get(name);
    if (!use) {
      problems.push(`No scenario uses ${name}. Add parity/scenarios/${name}.json.`);
      continue;
    }
    for (const prop of flutter) {
      if (!webProps.has(prop)) continue;
      const unscripted = exceptions.scenarios?.[name]?.[prop];
      if (!use.props.has(prop) && !unscripted) problems.push(`No scenario sets ${name}.${prop}. Add a case that does.`);
      if (use.props.has(prop) && unscripted) problems.push(`parity/exceptions.json says no scenario can set ${name}.${prop}, but one does. Remove it.`);
      const values = dart.enums.get(types[prop]);
      if (values && types[prop] !== "Ico") {
        const seen = enumValues.get(types[prop]) ?? enumValues.set(types[prop], new Set()).get(types[prop]);
        for (const value of use.props.get(prop) ?? []) seen.add(value);
      }
    }
    if (flutter.has("intent")) {
      for (const [state, need] of Object.entries(controlStates)) {
        if (!use.states.has(state)) problems.push(`No scenario shows ${name} in the state "${state}". Add ${need}.`);
      }
    }
  }
  for (const [type, seen] of enumValues) {
    const missing = dart.enums.get(type).filter((value) => !seen.has(value));
    if (missing.length) problems.push(`No scenario uses ${type} ${missing.join(", ")}. Add a case that does.`);
  }
  return problems;
}

/** What changed in the parity lists against the base branch that must not. */
export function checkAgainstBase({ now, base, approved }) {
  const problems = [];
  if (base["backlog.json"]) {
    const before = new Set(JSON.parse(base["backlog.json"]).components);
    for (const name of JSON.parse(now["backlog.json"]).components) {
      if (!before.has(name)) problems.push(`${name} was added to parity/backlog.json. That list only gets shorter: build the web component instead.`);
    }
  }
  for (const file of ["exceptions.json", "tolerance.json"]) {
    if (!approved && base[file] && base[file] !== now[file]) {
      problems.push(`parity/${file} changed. Only the owner approves that, with the label "${approvalLabel}" on the pull request. Agents never set it.`);
    }
  }
  return problems;
}

function walk(directory, extensions) {
  if (!existsSync(directory)) return [];
  return readdirSync(directory, { recursive: true, withFileTypes: true })
    .filter((entry) => entry.isFile() && extensions.some((extension) => entry.name.endsWith(extension)))
    .map((entry) => path.join(entry.parentPath, entry.name))
    .sort();
}

/** Reads everything the checks need from a checkout. */
export function load(root) {
  const read = (files) => files.map((file) => [path.relative(root, file).replaceAll("\\", "/"), readFileSync(file, "utf8").replaceAll("\r\n", "\n")]);
  const list = (name) => JSON.parse(readFileSync(path.join(root, "parity", name), "utf8"));
  const kit = path.join(root, "packages/bb_ui/lib");
  const widgets = read(walk(kit, [".dart"])).filter(
    ([file]) => !file.endsWith("/lib/foundation/local_intent.dart"),
  );
  // The tokens package has the enums (ControlSize, IconSize) but no components.
  const { enums } = readDart(read(walk(path.join(root, "packages/bb_tokens/lib"), [".dart"])));
  const dart = readDart(widgets);
  return {
    dart: { components: dart.components, enums: new Map([...enums, ...dart.enums]) },
    web: readWeb(read(walk(path.join(root, "packages/bb_web/src/components"), [".ts", ".tsx"]))),
    scenarios: readScenarios(read(walk(path.join(root, "parity/scenarios"), [".json"])).map(([file, text]) => [file, JSON.parse(text)])),
    exceptions: list("exceptions.json"),
    backlog: list("backlog.json"),
  };
}

function main() {
  const argument = (name) => {
    const index = process.argv.indexOf(name);
    return index < 0 ? undefined : process.argv[index + 1];
  };
  const root = path.resolve(argument("--root") ?? path.join(path.dirname(fileURLToPath(import.meta.url)), ".."));
  const problems = check(load(root));
  const ref = argument("--base");
  if (ref) {
    const files = ["backlog.json", "exceptions.json", "tolerance.json"];
    const normal = (text) => text?.replaceAll("\r\n", "\n");
    const git = (...args) => execFileSync("git", ["-C", root, ...args], { encoding: "utf8", stdio: ["ignore", "pipe", "ignore"] });
    git("rev-parse", "--verify", `${ref}^{commit}`);
    const tracked = new Set(git("ls-tree", "--name-only", ref, "parity/").split("\n"));
    const at = (file) => (tracked.has(`parity/${file}`) ? git("show", `${ref}:parity/${file}`) : undefined);
    problems.push(
      ...checkAgainstBase({
        now: Object.fromEntries(files.map((file) => [file, normal(readFileSync(path.join(root, "parity", file), "utf8"))])),
        base: Object.fromEntries(files.map((file) => [file, normal(at(file))])),
        approved: process.argv.includes("--approved"),
      }),
    );
  }
  if (problems.length) {
    console.error(problems.map((problem) => `- ${problem}`).join("\n"));
    console.error(`\n${problems.length} problem(s). How this works: parity/README.md`);
    process.exit(1);
  }
  console.log("Both kits have the same components, and the scenarios cover them.");
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) main();
