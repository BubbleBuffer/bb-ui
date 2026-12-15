import assert from "node:assert/strict";
import { test } from "node:test";
import { check, checkAgainstBase, readDart, readScenarios, readWeb } from "./pairs.mjs";

const dartButton = `
enum Size { sm(28), lg(36); const Size(this.px); final double px; }
/// class Fake extends StatelessWidget {
class Button extends StatelessWidget {
  const Button({super.key, required this.label, required this.intent, this.size = Size.sm, this.onDone});
  final String label;
  final Intent intent;
  final Size size;
  final void Function(String, int)? onDone;
  @override
  Widget build(BuildContext context) => Button(label: '}', intent: intent);
}
class _Private extends StatelessWidget {}
Future<T?> showPanel<T>(BuildContext context, {double width = 3}) async {}
`;
const webButton = `
export interface ButtonProps {
  id?: string;
  label: string; // the { text
  intent: Intent;
  size?: Size;
  onDone?: (value: string, count: number) => void;
}
export function Button(props: ButtonProps) { return <button />; }
export interface PanelOptions { width?: number }
export function showPanel<T>(options: PanelOptions): Promise<T | null> {}
`;
const scenario = {
  component: "Button",
  cases: [
    {
      name: "all",
      disabled: ["Off"],
      child: {
        Column: {
          children: [
            { Button: { key: "a", label: "A", intent: "Go", size: "sm", onDone: true } },
            { Button: { label: "B", intent: "Off", size: "lg" } },
          ],
        },
      },
      opens: { Go: { showPanel: { width: 4 } } },
      steps: [{ hover: "a" }, { press: "a" }, { key: "Tab" }],
    },
  ],
};

function run({ dart = dartButton, web = webButton, example = scenario, exceptions = {}, backlog = [] } = {}) {
  return check({
    dart: readDart([["kit.dart", dart]]),
    web: readWeb([["kit.tsx", web]]),
    scenarios: readScenarios([["Button.json", example]]),
    exceptions,
    backlog: { components: backlog },
  });
}

const change = (edit) => {
  const copy = structuredClone(scenario);
  edit(copy.cases[0]);
  return copy;
};

test("matching kits with full scenarios pass", () => {
  assert.deepEqual(run(), []);
});

const extraDart = `${dartButton}\nclass Chip extends Button { const Chip(this.text, {super.key}); final String text; }`;
const extraWeb = `${webButton}\nexport function Chip(props: ButtonProps) {}`;

for (const [name, input, expected] of [
  ["a component only in Flutter", { dart: extraDart }, /^Chip .*only in the Flutter kit/],
  ["a component only on the web", { web: extraWeb }, /^Chip .*only in the web kit/],
  ["a prop only in Flutter", { web: webButton.replace("  size?: Size;\n", "") }, /^Button\.size is only in the Flutter kit/],
  ["a prop only on the web", { web: webButton.replace("label:", "tone: string;\n  label:") }, /^Button\.tone is only in the web kit/],
  ["a ported component still on the backlog", { backlog: ["Button"] }, /lists Button, which the web kit has now/],
  ["a needless exception", { exceptions: { props: { Button: { flutter: { size: "why" } } } } }, /needs no exception/],
  ["a component without a scenario", { dart: extraDart, web: extraWeb.replace("Chip(props: ButtonProps)", "Chip(props: ChipProps)\nexport interface ChipProps { text: string }") }, /^No scenario uses Chip/],
  ["a prop no scenario sets", { example: change((c) => delete c.child.Column.children[0].Button.onDone) }, /^No scenario sets Button\.onDone/],
  ["an excuse for a prop a scenario does set", { exceptions: { scenarios: { Button: { onDone: "why" } } } }, /but one does/],
  ["an enum value no scenario uses", { example: change((c) => (c.child.Column.children[1].Button.size = "sm")) }, /^No scenario uses Size lg/],
  ["a state no scenario shows", { example: change((c) => (c.disabled = [])) }, /^No scenario shows Button in the state "disabled"/],
  ["an unknown step", { example: change((c) => c.steps.push({ click: "a" })) }, /unknown step/],
]) {
  test(`fails for ${name}`, () => {
    const problems = run(input);
    assert.equal(problems.length, 1, problems.join("\n"));
    assert.match(problems[0], expected);
  });
}

test("the backlog and an exception with a reason excuse a missing component", () => {
  assert.deepEqual(run({ dart: extraDart, backlog: ["Chip"] }), []);
  assert.deepEqual(run({ dart: extraDart, exceptions: { components: { flutter: { Chip: "why" } } } }), []);
  const example = change((c) => delete c.child.Column.children[0].Button.onDone);
  assert.deepEqual(run({ example, exceptions: { scenarios: { Button: { onDone: "why" } } } }), []);
});

test("against the base, the backlog never grows and exceptions need approval", () => {
  const files = (backlog, exceptions) => ({ "backlog.json": JSON.stringify({ components: backlog }), "exceptions.json": exceptions, "tolerance.json": "{}" });
  const base = files(["A", "B"], "{}");
  const problems = (now, approved = false) => checkAgainstBase({ now, base, approved });
  assert.deepEqual(problems(files(["A"], "{}")), []);
  assert.match(problems(files(["A", "B", "C"], "{}"), true)[0], /^C was added/);
  assert.match(problems(files(["A", "B"], '{"x":1}'))[0], /exceptions\.json changed/);
  assert.deepEqual(problems(files(["A", "B"], '{"x":1}'), true), []);
  assert.deepEqual(checkAgainstBase({ now: base, base: {}, approved: false }), []);
});
