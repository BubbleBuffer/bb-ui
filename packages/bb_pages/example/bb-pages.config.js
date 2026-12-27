const fonts = '../../../apps/gallery/assets/fonts';

export default {
  name: 'Miso & Nori',
  url: 'https://cats.example/',
  icon: 'projects/box-finder.svg',
  fonts: [
    { family: 'Atkinson Hyperlegible Next', src: `${fonts}/AtkinsonHyperlegibleNext[wght].ttf`, weight: '200 800' },
    { family: 'Atkinson Hyperlegible Next', src: `${fonts}/AtkinsonHyperlegibleNext-Italic[wght].ttf`, weight: '200 800', style: 'italic' },
    { family: 'Bricolage Grotesque', src: `${fonts}/BricolageGrotesque[opsz,wdth,wght].ttf`, weight: '200 800' },
    { family: 'Fragment Mono', src: `${fonts}/FragmentMono-Regular.ttf` },
  ],
};
