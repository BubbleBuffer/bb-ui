"""Writes lib/icons/bubble_paths.g.dart from the Bubble icon set.

    python tool/bubble_icons.py <design checkout>

Every icon is a few round-capped, mitred strokes and filled pads on a 24-unit
grid. Paths come out as
absolute M, L, C and Z only, so the painter needs no SVG parser.
"""
import math
import pathlib
import re
import sys
import xml.etree.ElementTree as ET

ACCENT = '#DE945F'
design = pathlib.Path(sys.argv[1])
out = pathlib.Path(__file__).parents[1] / 'lib/icons/bubble_paths.g.dart'


def arc(x1, y1, rx, ry, phi, large, sweep, x2, y2):
    """An SVG arc as cubic curves (SVG 1.1, appendix F.6)."""
    c, s = math.cos(math.radians(phi)), math.sin(math.radians(phi))
    dx, dy = (x1 - x2) / 2, (y1 - y2) / 2
    xp, yp = c * dx + s * dy, -s * dx + c * dy
    k = max(1, math.sqrt((xp / rx) ** 2 + (yp / ry) ** 2))
    rx, ry = rx * k, ry * k
    den = (rx * yp) ** 2 + (ry * xp) ** 2
    q = math.sqrt(max(0, (rx * ry) ** 2 / den - 1)) * (-1 if large == sweep else 1)
    cxp, cyp = q * rx * yp / ry, -q * ry * xp / rx
    cx, cy = c * cxp - s * cyp + (x1 + x2) / 2, s * cxp + c * cyp + (y1 + y2) / 2
    a = math.atan2((yp - cyp) / ry, (xp - cxp) / rx)
    d = math.atan2((-yp - cyp) / ry, (-xp - cxp) / rx) - a
    d += math.tau if sweep and d < 0 else -math.tau if not sweep and d > 0 else 0
    n = math.ceil(abs(d) / (math.pi / 2) - 1e-9)
    t = 4 / 3 * math.tan(d / n / 4)

    def at(u, v):
        return cx + c * rx * u - s * ry * v, cy + s * rx * u + c * ry * v

    for i in range(n):
        p, r = a + d * i / n, a + d * (i + 1) / n
        yield (*at(math.cos(p) - t * math.sin(p), math.sin(p) + t * math.cos(p)),
               *at(math.cos(r) + t * math.sin(r), math.sin(r) - t * math.cos(r)),
               *at(math.cos(r), math.sin(r)))


def absolute(d):
    tok = re.findall(r'[A-Za-z]|-?(?:\d+\.\d*|\.\d+|\d+)', d)
    i, x, y, sx, sy, cmd, last = 0, 0., 0., 0., 0., '', None
    res = []

    def num():
        nonlocal i
        i += 1
        return float(tok[i - 1])

    def put(op, *v):
        res.append(op + ' '.join(f'{n:.2f}'.rstrip('0').rstrip('.').replace('-0', '0', 1)
                                 if f'{n:.2f}' == '-0.00' else f'{n:.2f}'.rstrip('0').rstrip('.')
                                 for n in v))

    while i < len(tok):
        if tok[i].isalpha():
            cmd = tok[i]
            i += 1
        rel = cmd.islower()
        ox, oy = (x, y) if rel else (0., 0.)
        op, ctrl = cmd.upper(), None
        if op == 'Z':
            x, y = sx, sy
            put('Z')
        elif op == 'M':
            x, y = ox + num(), oy + num()
            sx, sy = x, y
            put('M', x, y)
            cmd = 'l' if rel else 'L'
        elif op in 'LHV':
            if op != 'V':
                x = ox + num()
            if op != 'H':
                y = oy + num()
            put('L', x, y)
        elif op in 'CS':
            if op == 'C':
                a = (ox + num(), oy + num())
            else:
                a = (2 * x - last[0], 2 * y - last[1]) if last else (x, y)
            ctrl = (ox + num(), oy + num())
            x, y = ox + num(), oy + num()
            put('C', *a, *ctrl, x, y)
        elif op == 'A':
            rx, ry, phi, large, sweep = (num() for _ in range(5))
            ex, ey = ox + num(), oy + num()
            for seg in arc(x, y, rx, ry, phi, bool(large), bool(sweep), ex, ey):
                put('C', *seg)
            x, y = ex, ey
        else:
            raise SystemExit(f'unsupported path command {cmd}')
        last = ctrl
    return ''.join(res)


def icon(path):
    strokes = []
    for p in ET.parse(path).iter('{http://www.w3.org/2000/svg}path'):
        fill, stroke = p.get('fill'), p.get('stroke')
        if fill == 'none':
            assert p.get('stroke-linecap') == 'round'
            assert p.get('stroke-linejoin') == 'miter' and p.get('stroke-miterlimit') == '1.25'
        else:
            assert stroke == 'none'
        width = p.get('stroke-width') if fill == 'none' else '0'
        bean = (stroke if fill == 'none' else fill) == ACCENT
        strokes.append(f"    ({width}, '{absolute(p.get('d'))}', bean: {str(bean).lower()}),")
    return '\n'.join(strokes)


root = design / 'iconography/glyphs/bubble'
text = [
    '// GENERATED CODE by tool/bubble_icons.py, DO NOT EDIT.',
    '// dart format off',
    '',
    '/// One round-capped stroke: its width (0 for a filled shape), its path',
    '/// (absolute M, L, C and Z on a 24-unit grid) and whether it is a bean, the',
    '/// part drawn in apricot when the icon is in plain ink.',
    'typedef BubbleStroke = (double width, String path, {bool bean});',
    '',
    '/// An icon for 24 px and up, and the one for below: chunkier, with fewer',
    '/// corners.',
    'typedef BubbleDrawing = ({',
    '  List<BubbleStroke> regular,',
    '  List<BubbleStroke> small,',
    '});',
    '',
    '// One constant per icon, never a map of them: a build then carries only the',
    '// drawings it uses.',
]
sets = [{f.stem: f for f in (root / size / 'svg').glob('*.svg')}
        for size in ('regular', 'small')]
assert sets[0].keys() == sets[1].keys(), sets[0].keys() ^ sets[1].keys()
for name in sorted(sets[0]):
    const = re.sub('-(.)', lambda m: m[1].upper(), name)
    text += ['', f'const BubbleDrawing {const} = (']
    for size, files in zip(('regular', 'small'), sets):
        text += [f'  {size}: [', icon(files[name]), '  ],']
    text += [');']
out.write_text('\n'.join(text) + '\n', encoding='utf8', newline='\n')
