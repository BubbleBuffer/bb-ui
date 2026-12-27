// Builds this repository's Markdown as a wiki; see packages/bb_pages/README.md.
const fonts = 'apps/gallery/assets/fonts';

export default {
  name: 'bb-ui',
  template: 'wiki',
  include: ['README.md', 'docs/**', 'packages/*/README.md', 'packages/bb_ui/CHANGELOG.md', 'apps/*/README.md', 'parity/**'],
  source: 'https://github.com/BubbleBuffer/bb-ui/blob/main',
  // The component pages show light and dark pictures with <picture>.
  html: true,
  nav: { GitHub: 'https://github.com/BubbleBuffer/bb-ui' },
  fonts: [
    { family: 'Atkinson Hyperlegible Next', src: `${fonts}/AtkinsonHyperlegibleNext[wght].ttf`, weight: '200 800' },
    { family: 'Atkinson Hyperlegible Next', src: `${fonts}/AtkinsonHyperlegibleNext-Italic[wght].ttf`, weight: '200 800', style: 'italic' },
    { family: 'Bricolage Grotesque', src: `${fonts}/BricolageGrotesque[opsz,wdth,wght].ttf`, weight: '200 800' },
    { family: 'Fragment Mono', src: `${fonts}/FragmentMono-Regular.ttf` },
  ],
};
