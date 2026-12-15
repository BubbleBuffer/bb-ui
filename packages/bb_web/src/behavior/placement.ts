// Where floating surfaces go. Plain functions over rectangles.
// Mirrors _PopoverLayout (menu.dart) and _Below (tooltip.dart).

export interface Rect {
  readonly left: number;
  readonly top: number;
  readonly width: number;
  readonly height: number;
}
export interface Size {
  readonly width: number;
  readonly height: number;
}
export interface Point {
  readonly x: number;
  readonly y: number;
}

const bottom = (r: Rect) => r.top + r.height;
const clamp = (v: number, lo: number, hi: number) => Math.min(Math.max(v, lo), Math.max(lo, hi));

/**
 * A popover under the anchor, left edges aligned, kept `margin` inside the
 * window; above the anchor when there is no room below.
 */
export function placePopover(anchor: Rect, child: Size, window: Size, margin: number, gap: number): Point {
  const x = Math.max(margin, Math.min(anchor.left, window.width - child.width - margin));
  const below = bottom(anchor) + gap;
  const y = below + child.height <= window.height - margin ? below : Math.max(margin, anchor.top - gap - child.height);
  return { x, y };
}

/** A tooltip centred under the anchor, above when there is no room, kept `margin` inside the window. */
export function placeBelow(anchor: Rect, child: Size, window: Size, margin: number, gap: number): Point {
  const x = clamp(anchor.left + anchor.width / 2 - child.width / 2, margin, window.width - margin - child.width);
  const below = bottom(anchor) + gap;
  const fitsBelow = below + child.height <= window.height - margin;
  const above = anchor.top - gap - child.height;
  const y = fitsBelow || above < margin ? below : above;
  return { x, y: clamp(y, margin, window.height - margin - child.height) };
}
