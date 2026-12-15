// Which Lucide stroke weight an icon is drawn in. Mirrors lucideWeight (lucide.dart).

/** Lucide's three stroke weights on its 24-unit grid. */
export const lucideStrokes = [1.55, 2, 2.5] as const;
const grid = 24;

/** The weight whose stroke at `size` px comes closest to `stroke` px. */
export function lucideWeight(size: number, stroke: number): (typeof lucideStrokes)[number] {
  const k = size / grid;
  const [light = 0, regular = 0, bold = 0] = lucideStrokes.map((s) => Math.abs(s * k - stroke));
  if (light < regular && light < bold) return lucideStrokes[0];
  return bold < regular ? lucideStrokes[2] : lucideStrokes[1];
}
