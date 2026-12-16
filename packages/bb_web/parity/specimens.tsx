// Builds the nodes of a parity scenario (parity/scenarios/*.json, format in
// parity/README.md) out of bb-web components.
import type { JSX } from '@solidjs/web';
import {
  AppTooltip, ConfirmBox, DialogButton, FieldFrame, IconBtn, InputBox, MenuHeader, MenuItem, MenuList, MenuSeparator,
  MenuSurface, ObscuredField, PlainField, PrimaryButton, ResizeHandle, SearchField, SecondaryButton, SystemInsets,
  TabStrip, TextBtn,
  pickIntent, showConfirm, showModalPanel, showPopover, valueIntent,
  type Intent,
} from '../src/index.ts';

type Json = Record<string, any>;

/** What a scenario run shares with the nodes it builds. */
export interface RunContext {
  log(line: string): void;
  disabled: Set<string>;
  opens: Json;
  /** The control that was activated last, which a route opens from. */
  opener(): Element;
}

const component = (v: unknown): v is Json =>
  !!v && typeof v === 'object' && !Array.isArray(v) && Object.keys(v).length === 1 && /^([A-Z]|show[A-Z])/.test(Object.keys(v)[0]!);

function intentOf(spec: string): Intent {
  return spec.startsWith('pick:') ? pickIntent(spec.slice(5)) : valueIntent('ProbeIntent', spec);
}

/** A callback argument as Dart prints it: doubles keep their `.0`, so `16` logs as `16.0`. */
function callbackValue(value: unknown): string {
  return typeof value === 'number' && Number.isInteger(value) ? `${value}.0` : String(value);
}

/** The scenario's props as bb-web props: `key` is `id`, `text` is `value`, `true` callbacks log, nodes are built. */
function convert(name: string, raw: Json, run: RunContext): Json {
  const out: Json = {};
  for (const [k, v] of Object.entries(raw)) {
    if (k === 'key') out.id = v;
    else if (k === 'text' && /Field$/.test(name)) out.value = v;
    else if (k === 'intent' && name === 'TabStrip') {
      const base = String(v);
      out.intent = (value: string) => valueIntent('ProbeIntent', `${base}:${value}`);
    }
    else if (k === 'intent') out.intent = intentOf(v);
    else if (k === 'header' && component(v)) out.header = Object.values(v)[0]!.text;
    else if (k.startsWith('on') && v === true) {
      out[k] = (...args: unknown[]) => run.log(args.length > 0 ? `${k} ${callbackValue(args[0])}` : k);
    } else if (component(v)) out[k] = build(v, run);
    else if (Array.isArray(v) && v.every(component)) out[k] = v.map((n) => build(n, run));
    else out[k] = v;
  }
  if (name === 'FieldFrame' || name === 'MenuSurface') {
    // `padding` is one number: horizontal on a FieldFrame, all sides on a surface.
  }
  return out;
}

const layout = (direction: 'column' | 'row', gap: number | undefined, children: JSX.Element[]) => (
  <div style={{ display: 'flex', 'flex-direction': direction, 'align-items': 'flex-start', gap: `${gap ?? 0}px`, 'max-width': '100%' }}>
    {children}
  </div>
);

const registry: Record<string, (p: Json) => JSX.Element> = {
  PrimaryButton: (p) => <PrimaryButton {...(p as any)} />,
  SecondaryButton: (p) => <SecondaryButton {...(p as any)} />,
  TextBtn: (p) => <TextBtn {...(p as any)} />,
  IconBtn: (p) => <IconBtn {...(p as any)} />,
  DialogButton: (p) => <DialogButton {...(p as any)} />,
  MenuSurface: (p) => <MenuSurface {...(p as any)} />,
  MenuHeader: (p) => <MenuHeader {...(p as any)} />,
  MenuItem: (p) => <MenuItem {...(p as any)} />,
  MenuSeparator: () => <MenuSeparator />,
  MenuList: (p) => <MenuList {...(p as any)}>{p.children}</MenuList>,
  TabStrip: (p) => <TabStrip<string> {...(p as any)} />,
  ResizeHandle: (p) => <ResizeHandle {...(p as any)} />,
  AppTooltip: (p) => <AppTooltip {...(p as any)} />,
  ConfirmBox: (p) => <ConfirmBox {...(p as any)} onDone={p.onDone ?? (() => {})} />,
  FieldFrame: (p) => <FieldFrame {...(p as any)} />,
  InputBox: (p) => <InputBox {...(p as any)} />,
  SystemInsets: (p) => <SystemInsets {...(p as any)} />,
  PlainField: (p) => <PlainField {...(p as any)} placeholder={p.placeholder ?? ''} />,
  ObscuredField: (p) => <ObscuredField {...(p as any)} />,
  SearchField: (p) => <SearchField {...(p as any)} onChanged={p.onChanged ?? (() => {})} />,
};

let context: RunContext;

export function build(node: Json, run: RunContext = context): JSX.Element {
  context = run;
  const name = Object.keys(node)[0]!;
  const raw: Json = node[name] ?? {};
  switch (name) {
    case 'Text':
      return <div class="bb-type-ui" style={{ color: 'var(--bb-text-primary)' }}>{raw.text}</div>;
    case 'Box':
      return (
        <div style={{ width: raw.width === undefined ? undefined : `${raw.width}px`, height: raw.height === undefined ? undefined : `${raw.height}px` }}>
          {raw.child ? build(raw.child, run) : null}
        </div>
      );
    case 'Column':
    case 'Row':
      return layout(name === 'Column' ? 'column' : 'row', raw.gap, (raw.children ?? []).map((c: Json) => build(c, run)));
    default: {
      const make = registry[name];
      if (!make) throw new Error(`No specimen for ${name}`);
      return make(convert(name, raw, run));
    }
  }
}

/** Shows the route an intent opens (`opens` of the case). */
export function openRoute(spec: Json, run: RunContext): void {
  const kind = Object.keys(spec)[0]!;
  const props: Json = spec[kind];
  const anchor = run.opener();
  const result = (value: unknown) => run.log(`result ${value ?? 'null'}`);
  const child = () => build(props.child, run);
  if (kind === 'showPopover') void showPopover({ anchor, builder: child }).then(result);
  else if (kind === 'showModalPanel') {
    void showModalPanel({ builder: child, width: props.width, height: props.height, shrink: props.shrink }).then(result);
  } else if (kind === 'showConfirm') void showConfirm(props as any).then(result);
  else throw new Error(`Unknown route ${kind}`);
}
