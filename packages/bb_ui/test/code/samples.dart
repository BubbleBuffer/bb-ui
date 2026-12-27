// A short text in each language, with the things that are hard to read right.

/// The language's name, a text, and pieces of it with the token each must get.
const samples = <(String, String, Map<String, String>)>[
  (
    'Dart',
    r'''
/* a /* nested */ comment */
@override
Future<int> load(String name) async {
  final path = '$name/${files[0] + "x"}.dart'; // done
  const raw = r'\d+', n = 0xFF, d = 1.5e3;
  return """
$path and 'quotes'
""".length;
}''',
    {
      ' comment */': 'comment',
      '@override': 'meta',
      'Future': 'type',
      'load': 'function',
      'final': 'keyword',
      r'$name': 'property',
      '"x"': 'string',
      '.dart': 'string',
      '// done': 'comment',
      '0xFF': 'number',
      "'quotes'": 'string',
      'length': 'plain',
    },
  ),
  (
    'Rust',
    r'''
#[derive(Debug)]
fn main<'a>(x: &'a str) -> Vec<u8> {
    let s = r#"raw "text" here"#; /* one /* two */ still */
    println!("{} \n", 'x');
    let c = '\''; 1_000u32
}''',
    {
      '#[derive(Debug)]': 'meta',
      'fn': 'keyword',
      'main': 'function',
      "'a": 'meta',
      '"text" here': 'string',
      ' still */': 'comment',
      'println!': 'function',
      "'x'": 'string',
      '1_000u32': 'number',
    },
  ),
  (
    'Lua',
    '''
--[==[ long
]] comment ]==]
local t = [[ a
text ]]
function t.run(x) return x ~= nil and "y" or 1 end -- end''',
    {
      ']] comment ]==]': 'comment',
      'local': 'keyword',
      'text ]]': 'string',
      'run': 'function',
      'nil': 'number',
      '"y"': 'string',
      '-- end': 'comment',
    },
  ),
  (
    'JavaScript',
    r'''
const re = /[/"]+/g, half = a / b / c;
const s = `sum ${fn({a: 1})} of
two lines`;
class Dog extends Animal {}''',
    {
      '/[/"]+/g': 'string',
      ' / b / c;': 'plain',
      'fn': 'function',
      'two lines`': 'string',
      'Dog': 'type',
      'extends': 'keyword',
    },
  ),
  (
    'TypeScript',
    '''
interface Box<T> { readonly size: number }
@Component() export type A = string | null;''',
    {
      'interface': 'keyword',
      'readonly': 'keyword',
      'number': 'type',
      '@Component': 'meta',
      'null': 'number',
    },
  ),
  (
    'JSON',
    r'{"key": "a \"b\" c", "n": [-1.5e3, true, null]}',
    {
      '"key"': 'property',
      '-1.5e3': 'number',
      'true': 'number',
      ' c"': 'string',
    },
  ),
  (
    'YAML',
    '''
# top
name: "bb" # end
on: [push, 12]
url: http://a.b/c#d
text: |
  some: text
  # kept

next: true''',
    {
      '# top': 'comment',
      'name': 'property',
      ' # end': 'comment',
      '12': 'number',
      'some: text': 'string',
      '# kept': 'string',
      'next': 'property',
      'true': 'number',
    },
  ),
  (
    'TOML',
    "[package.meta]\nname = 'x' # end\nwhen = 2026-01-02\nt = \"\"\"\nlong\"\"\"",
    {
      '[package.meta]': 'type',
      'name': 'property',
      "'x'": 'string',
      '# end': 'comment',
      '2026-01-02': 'number',
      'long"""': 'string',
    },
  ),
  (
    'Markdown',
    '''
# Title
Some `code` and [a link](http://a.b).
```dart
final x = 1;
```
- item''',
    {
      '# Title': 'heading',
      '`code`': 'string',
      '[a link](http://a.b)': 'link',
      'final': 'keyword',
      '-': 'keyword',
    },
  ),
  (
    'Shell',
    r'''
#!/bin/bash
for f in "$HOME"/*.txt; do echo "n: $(wc -l < "$f")"; done
cat <<'EOF' > out
if this is text
EOF
if [ -f x ]; then exit 1; fi''',
    {
      '#!/bin/bash': 'comment',
      'for': 'keyword',
      r'$HOME': 'property',
      'wc': 'function',
      'if this is text': 'string',
      'then': 'keyword',
    },
  ),
  (
    'PowerShell',
    r'''
<# help
text #>
FUNCTION Get-Thing([string]$Name) {
  if ($Name -eq 'x') { Write-Host "Hi $($Name.Length)" -NoNewline }
}''',
    {
      'text #>': 'comment',
      'FUNCTION': 'keyword',
      'Get-Thing': 'function',
      '[string]': 'type',
      r'$Name': 'property',
      '-eq': 'keyword',
      '-NoNewline': 'meta',
    },
  ),
  (
    'Python',
    '''
@cache
def run(self, n: int) -> str:
    """Says
    hi."""
    return f"{n!r} of {len(self.items)}" if n else None  # end''',
    {
      '@cache': 'meta',
      'run': 'function',
      'hi."""': 'string',
      'len': 'function',
      ' of ': 'string',
      'None': 'number',
      '# end': 'comment',
    },
  ),
  (
    'C++',
    '''
#include <vector>
template <typename T> class Box { /* a
b */ T* at(int i) { return "x"[0] + 1'000; } };
auto r = R"d(raw )" text)d";''',
    {
      '#include <vector>': 'meta',
      'template': 'keyword',
      'Box': 'type',
      'b */': 'comment',
      'int': 'type',
      "1'000": 'number',
      ' text)d"': 'string',
    },
  ),
  (
    'C',
    'static int add(int a) { return a + 0x1F; } // end',
    {'static': 'keyword', 'add': 'function', '0x1F': 'number'},
  ),
  (
    'Kotlin',
    r'''
@Test fun go(): Unit = println("a ${b.map { it + 1 }} $c")
val s = """
raw "x" $d"""''',
    {
      '@Test': 'meta',
      'fun': 'keyword',
      'println': 'function',
      'map': 'plain',
      r'$c': 'property',
      'raw "x" ': 'string',
    },
  ),
  (
    'HTML',
    '''
<!-- a
note --><div class="big" id=x>Text &amp; more</div>
<script>const a = "</b>";</script>
<style>p { color: #fff }</style>''',
    {
      'note -->': 'comment',
      '<div': 'tag',
      'class': 'property',
      '"big"': 'string',
      '&amp;': 'number',
      'const': 'keyword',
      'color': 'property',
      '#fff': 'number',
      '</style': 'tag',
    },
  ),
  (
    'CSS',
    '''
.card:hover > a { color: rgb(1, 2, 3); --gap: 4px !important }
/* x
y */ @media (min-width: 3em) { h1 { margin: 0 } }''',
    {
      '.card': 'type',
      ':hover': 'meta',
      'color': 'property',
      'rgb': 'function',
      '4px': 'number',
      '--gap': 'property',
      'y */': 'comment',
      '@media': 'keyword',
      'margin': 'property',
    },
  ),
];
