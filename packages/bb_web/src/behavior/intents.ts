// Intents and the action scope tree: how a control says what it does.
// Plain TypeScript, no Solid. Mirrors packages/bb_ui/lib/actions.dart.

/** What a control asks for. Two intents of one type with equal props are one action. */
export interface Intent {
  readonly type: string;
  readonly props?: readonly unknown[];
  /** The closure of a local intent (see localIntent). */
  readonly run?: () => void;
}

/** An intent with value equality: `valueIntent('Open', id)`. */
export function valueIntent(type: string, ...props: unknown[]): Intent {
  return Object.freeze({ type, props: Object.freeze(props) });
}

/** Picks a value. Inside a popover it closes the popover with the value. */
export function pickIntent<T>(value: T): Intent {
  return valueIntent('PickIntent', value);
}

/** Closes the route a control is in. */
export const dismissIntent: Intent = valueIntent('DismissIntent');

/** An intent that carries the closure its owner runs (the kit's own widgets). */
export function localIntent(run: () => void): Intent {
  return Object.freeze({ type: 'LocalIntent', run });
}

export function intentsEqual(a: Intent, b: Intent): boolean {
  if (a === b) return true;
  if (a.type !== b.type || a.run || b.run) return false;
  const x = a.props ?? [];
  const y = b.props ?? [];
  return x.length === y.length && x.every((v, i) => Object.is(v, y[i]));
}

/** The value of a PickIntent, or undefined for any other intent. */
export function pickedValue(intent: Intent): unknown {
  return intent.type === 'PickIntent' ? intent.props?.[0] : undefined;
}

export interface ActionHandler {
  /** Whether the action answers this intent now. Without it the action is always enabled. */
  enabled?(intent: Intent): boolean;
  run(intent: Intent): void;
}

export type ActionMap = Readonly<Record<string, ActionHandler>>;

/** Where a route came from and how it ends. */
export interface RouteInfo {
  /** The scope that opened the route. */
  readonly opener: ActionScope;
  /** Whether a PickIntent nothing answers closes the route with its value. */
  readonly answersPick: boolean;
  close(result?: unknown): void;
}

/** A node of the tree of Actions. */
export class ActionScope {
  readonly parent: ActionScope | null;
  readonly actions: ActionMap;
  readonly route: RouteInfo | null;

  constructor(parent: ActionScope | null, actions: ActionMap = {}, route: RouteInfo | null = null) {
    this.parent = parent;
    this.actions = actions;
    this.route = route;
  }

  /** A scope below this one. */
  child(actions: ActionMap = {}, route: RouteInfo | null = null): ActionScope {
    return new ActionScope(this, actions, route);
  }

  /** The nearest route marker at or above this scope. */
  nearestRoute(): RouteInfo | null {
    for (let s: ActionScope | null = this; s; s = s.parent) if (s.route) return s.route;
    return null;
  }
}

/** The scope the last control ran an intent from: routes opened next are opened from it. */
let lastScope: ActionScope | null = null;
export function lastRunScope(): ActionScope | null {
  return lastScope;
}

function nearestEnabled(scope: ActionScope, intent: Intent): ActionHandler | null {
  for (let s: ActionScope | null = scope; s; s = s.parent) {
    const action = s.actions[intent.type];
    if (action && (action.enabled?.(intent) ?? true)) return action;
  }
  return null;
}

/** The action for the intent's type that a scope between `scope` and its route placed (the route's own content). */
function actionInRoute(scope: ActionScope, intent: Intent): ActionHandler | null {
  for (let s: ActionScope | null = scope; s; s = s.parent) {
    const action = s.actions[intent.type];
    if (action) return action;
    if (s.route) return null;
  }
  return null;
}

function find(scope: ActionScope, intent: Intent, pick: boolean): (() => void) | null {
  const route = scope.nearestRoute();
  if (!route) {
    const own = nearestEnabled(scope, intent);
    return own ? () => own.run(intent) : null;
  }
  // An action the route itself placed answers, enabled or not: a disabled one does not hand over to the opener.
  const inRoute = actionInRoute(scope, intent);
  if (inRoute) return inRoute.enabled?.(intent) ?? true ? () => inRoute.run(intent) : null;
  if (pick && route.answersPick && intent.type === 'PickIntent') {
    return () => route.close(pickedValue(intent));
  }
  const fromOpener = find(route.opener, intent, false);
  return fromOpener ? () => fromOpener() : null;
}

/**
 * The callback that runs `intent` through the nearest enabled action at or
 * above `scope`, or null. Inside a route an intent nothing answers is looked
 * up again from the scope that opened the route.
 */
export function intentHandler(scope: ActionScope, intent: Intent | undefined): (() => void) | null {
  if (!intent) return null;
  const found = find(scope, intent, true);
  if (!found) return null;
  return () => {
    lastScope = scope;
    found();
  };
}

/** The answers the kit's own widgets give: local intents run their closure. */
export const localActions: ActionMap = {
  LocalIntent: { run: (intent) => intent.run?.() },
};

export const rootScope = new ActionScope(null);
