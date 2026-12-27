/** Just enough of a page to draw in. Its window shows a view box mirrored, at twice the size, 100 from the left. */
export function page() {
  const frames: ((at: number) => void)[] = [];
  const setting = { matches: false, addEventListener: (_: string, f: () => void) => (it.changed = f), removeEventListener: () => (it.changed = () => {}) };
  const defaultView = {
    matchMedia: () => setting,
    getComputedStyle: () => ({ colorScheme: 'light' }),
    addEventListener: () => {},
    removeEventListener: () => {},
    clearTimeout: () => {},
    clearInterval: () => {},
    requestAnimationFrame: (f: (at: number) => void) => frames.push(f), cancelAnimationFrame: () => (frames.length = 0),
  };
  const element = () => ({
    namespaceURI: 'http://www.w3.org/2000/svg',
    ownerDocument: { defaultView, createElementNS: element, createElement: element },
    style: { transform: '', setProperty: () => {} },
    clientWidth: 200,
    get firstElementChild() { return this.children[0]; },
    addEventListener: () => {},
    attributes: new Map<string, string>(),
    children: [] as unknown[],
    parentNode: null as unknown,
    setAttribute(k: string, v: string) { this.attributes.set(k, v); },
    removeAttribute(k: string) { this.attributes.delete(k); },
    append(c: { parentNode: unknown }) {
      if (this.children.includes(c)) this.children.splice(this.children.indexOf(c), 1);
      this.children.push(c);
      c.parentNode = this;
    },
    remove() {},
    // Of a transform only the moves count.
    getScreenCTM() {
      const moves = [...(this.attributes.get('transform') ?? '').matchAll(/translate\((\S+) (\S+)\)/g)];
      const [x, y] = [1, 2].map((i) => moves.reduce((sum, m) => sum + Number(m[i]), 0));
      return { a: -2, b: 0, c: 0, d: 2, e: 100 - 2 * x!, f: 2 * y! };
    },
    isPointInStroke: () => false,
    // Curves count as lines through their points.
    isPointInFill({ x, y }: { x: number; y: number }) {
      const n = this.attributes.get('d')!.match(/-?[\d.]+/g)!.map(Number);
      let inside = false;
      for (let i = 0, j = n.length - 2; i < n.length; j = i, i += 2) {
        const [ax, ay, bx, by] = [n[i]!, n[i + 1]!, n[j]!, n[j + 1]!];
        if (ay > y !== by > y && x < ax + ((bx - ax) * (y - ay)) / (by - ay)) inside = !inside;
      }
      return inside;
    },
  });
  let at = 0;
  const it = { setting, frames, element, changed: () => {}, frame: () => frames.splice(0).forEach((f) => f((at += 20))) };
  return it;
}
