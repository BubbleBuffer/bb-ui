// A strip of tabs: an underline marks the selected one, an optional count
// follows the label, and the arrow keys move between tabs.
// Mirrors packages/bb_ui/lib/layout/tab_strip.dart.
import type { JSX } from '@solidjs/web';
import { intentHandler, type Intent } from '../behavior/intents.ts';
import type { Ico } from '../generated/icons.ts';
import { Glyph } from '../internal/glyph.tsx';
import { keepFocus } from '../internal/names.ts';
import { useScope } from '../internal/scope.ts';
import { slidingMark } from './dom.ts';

export interface TabOption<T> {
  /** The value the strip selects. */
  value: T;
  label: string;
  /** Drawn before the label. */
  icon?: Ico;
  /** A number after the label, such as the items behind the tab; read out with the label. */
  count?: number;
  /** Placed on the tab's interactive surface. */
  key?: string;
}

export interface TabStripProps<T> {
  id?: string;
  value: T;
  tabs: ReadonlyArray<TabOption<T>>;
  /** The Intent for a tab that is activated. */
  intent: (value: T) => Intent;
  /** What the tabs choose between, for assistive technology. */
  semanticLabel?: string;
}

export function TabStrip<T>(props: TabStripProps<T>): JSX.Element {
  const scope = useScope();
  const nodes: (HTMLButtonElement | undefined)[] = [];
  const slide = slidingMark('.bb-tabs');
  // With no enabled action for the current value every tab is drawn disabled.
  const canSelect = () => intentHandler(scope, props.intent(props.value)) !== null;
  const focusTab = (index: number) => {
    const target = nodes[index];
    // Only the selected tab is a tab stop, as ExcludeFocus does in Flutter.
    if (target && target.tabIndex === 0) target.focus({ preventScroll: true });
  };
  const select = (index: number) => {
    const option = props.tabs[index];
    if (!option || !canSelect()) return;
    intentHandler(scope, props.intent(option.value))?.();
    focusTab(index);
  };
  const onKeyDown = (event: KeyboardEvent) => {
    if (!canSelect() || props.tabs.length < 2) return;
    const at = props.tabs.findIndex((option) => option.value === props.value);
    if (at < 0) return;
    let next: number;
    if (event.key === 'ArrowRight') next = (at + 1) % props.tabs.length;
    else if (event.key === 'ArrowLeft') next = (at - 1 + props.tabs.length) % props.tabs.length;
    else if (event.key === 'Home') next = 0;
    else if (event.key === 'End') next = props.tabs.length - 1;
    else return;
    event.preventDefault();
    select(next);
  };
  return (
    <div class="bb-tabs" role="tablist" aria-label={props.semanticLabel} onKeyDown={onKeyDown}>
      {props.tabs.map((tab, index) => {
        const selected = tab.value === props.value;
        const label = tab.count === undefined ? tab.label : `${tab.label}, ${tab.count}`;
        return (
          <button
            type="button"
            role="tab"
            id={tab.key}
            class="bb-hover bb-tab"
            aria-selected={selected ? 'true' : 'false'}
            aria-label={label}
            tabindex={selected ? 0 : -1}
            disabled={!canSelect()}
            ref={(el) => {
              nodes[index] = el;
            }}
            onMouseDown={keepFocus}
            onClick={() => {
              if (!selected) select(index);
            }}
          >
            <span class="bb-tab-inner">
              <span class="bb-tab-row">
                {tab.icon === undefined ? null : (
                  <span class="bb-tab-icon">
                    <Glyph icon={tab.icon} size="xs" />
                  </span>
                )}
                <span class="bb-tab-label bb-type-ui bb-w-strong">{tab.label}</span>
                {tab.count === undefined ? null : (
                  <span class="bb-tab-count bb-type-caption bb-w-strong">{tab.count}</span>
                )}
              </span>
              <span class="bb-tab-line" ref={(el) => selected && slide(el)} />
            </span>
          </button>
        );
      })}
    </div>
  );
}
