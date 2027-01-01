import 'passes.dart';

const _chosen =
    ':is([aria-checked=true],[aria-pressed=true],[aria-selected=true],[aria-current]:not([aria-current=false]))';

/// What every page starts from: boxes are columns, as the stand-in assumes.
final reset = [
  '@layer ${layers.join(',')};',
  '@layer r{*,*::before,*::after{box-sizing:border-box;margin:0;padding:0;border:0 solid;min-width:0;min-height:0}}',
  '@layer r{html{-webkit-text-size-adjust:100%}}',
  // A link to a place in the page moves there the way the app scrolls to it.
  '@layer r{@media (prefers-reduced-motion:no-preference){html{scroll-behavior:smooth}}}',
  '@layer r{body{font-synthesis:style;-webkit-font-smoothing:antialiased}}',
  '@layer r{div,a,nav,main,header,footer,section,article,h1,h2,h3,h4,h5,h6,ul,ol,li,#app{display:flex;flex-direction:column}}',
  '@layer r{a{color:inherit;text-decoration:none}}',
  '@layer r{h1,h2,h3,h4,h5,h6{font:inherit}ul,ol{list-style:none}}',
  // As in Flutter, a control beside a flexible child keeps its words whole:
  // the child gives way.
  '@layer r{[data-flex=row]>:is(button,a[href]){min-width:min-content}}',
  '@layer r{main:focus,h1:focus,h2:focus,h3:focus{outline:none}}',
  // Off the page until the keyboard is on it.
  '@layer r{.skip{position:absolute;left:8px;top:-99px;z-index:9;padding:8px 16px;background:Canvas;color:CanvasText}.skip:focus-visible{top:8px;outline:2px solid}}',
  '@layer r{button{display:flex;flex-direction:column;align-items:stretch;background:none;font:inherit;color:inherit;text-align:inherit;-webkit-tap-highlight-color:transparent}}',
  // The browser's ring goes only where a part draws one of its own, which it
  // says with `data-ring`: on the control, or on a box around a field.
  '@layer r{:has(>[data-ring]):focus-visible,:has(>[data-ring]) :focus-visible{outline:none}}',
  // Only where the script is there to hear Tab.
  '@layer r{#app:not([data-tab]) :is([data-ready] input,[data-ready] textarea):focus-visible{outline:none}}',
  '@layer r{#app{min-height:100vh}}',
  // A page with a list of its own is the window's height, and the list scrolls.
  '@layer r{#app:has([data-list]){height:100dvh}}',
  '@layer r{svg{display:block;flex:none}}',
  // A painter's drawing for dark devices, where it differs.
  '@layer r{.bbd{display:none}@media (prefers-color-scheme:dark){.bbl{display:none}.bbd{display:block}}}',
  // What a list holds keeps its height and scrolls.
  '@layer r{[data-list]>*{flex-shrink:0}}',
  // A windowed list keeps the reader's place itself.
  '@layer r{[data-window]{overflow-anchor:none}}',
  '@layer r{input,textarea{font:inherit;color:inherit;background:none;resize:none}}',
  '@layer r{[popover]:not(:popover-open){display:none}}',
  // An app's text is selected only where a widget says so, and its controls
  // never. What only a screen reader gets is not copied.
  '@layer r{[data-app]{-webkit-user-select:none;user-select:none}'
      '[data-select]{-webkit-user-select:text;user-select:text}'
      '[data-unselect],.said,.skip,[data-select] :is(button,summary,[role=button],[role=menuitem],[role=tab],[role=checkbox],[role=radio],[role=switch],[role=slider],[role=option]){-webkit-user-select:none;user-select:none}'
      '[data-app] :is(input,textarea){-webkit-user-select:text;user-select:text}'
      // A drag on a link selects its words instead of carrying it off.
      '[data-select] a{-webkit-user-drag:none}}',
  // Read, not seen.
  '@layer r{.said{position:absolute;width:1px;height:1px;overflow:hidden;clip-path:inset(50%);white-space:nowrap}}',
  '@layer r{[data-tight]>*{flex-grow:1}}',
  // A focus ring painted just outside a box is not to be cut by the scroll
  // view around it, or to give it something to scroll to: a scroll view
  // reaches 4px past its room, as long as it has nothing to scroll. Once it
  // has, it is just its room, and cuts there as Flutter's does. What reaches
  // out of the room is only painted, so nothing around it gets more to scroll.
  // A browser without scroll-driven animations keeps the reach.
  '@layer r{[data-room]{contain:layout}}',
  '@layer r{[data-scroll]{overflow:auto;margin:-4px;padding:4px;scroll-padding:4px;outline-offset:-4px;'
      'animation:bbmore 1ms linear both!important;animation-timeline:scroll(self)!important}'
      '[data-scroll=x]{animation-timeline:scroll(self inline)!important}'
      '@keyframes bbmore{from,to{margin:0;padding:0;scroll-padding:0;outline-offset:0}}}',
  // What is placed in a box is no wider than it, whatever is in it.
  '@layer r{[data-offer]>*{max-width:100%}}',
  // A box that is none hands on what it was told.
  '@layer r{[data-through]>*{flex-grow:inherit}}',
  '@layer r{[data-stack]>*{grid-area:1/1}}',
  '@layer r{[data-spin]{animation:bbspin var(--spin) linear infinite}@keyframes bbspin{to{transform:rotate(1turn)}}}',
  // From `--pulse-opacity` and `--pulse-scale` to the element as it is, and
  // back.
  // Across by shares of its own width, over and over.
  '@layer r{[data-slide]{animation:bbslide var(--slide) linear infinite}@keyframes bbslide{from{translate:var(--slide-from) 0}to{translate:var(--slide-to) 0}}}',
  '@layer r{[data-pulse]{animation:bbpulse var(--pulse) cubic-bezier(.42,0,.58,1) infinite alternate}@keyframes bbpulse{from{opacity:var(--pulse-opacity);scale:var(--pulse-scale)}}}',
  // High contrast paints every background in the page's own colour, so what is
  // drawn with one has to say what it is: `data-ink` is a line of a shape, or
  // with `mark` how far or what is set; `data-box` is a box with no line, and
  // `data-ring` one that draws the focus. What is chosen is read from ARIA.
  // A symbol drawn in the colour meant for a fill would be lost without it, so
  // it takes the words' colour.
  '@media (forced-colors:active){'
      'svg{color:inherit!important}'
      '[data-box]{outline:1px solid;outline-offset:-1px}'
      '[data-ink]{forced-color-adjust:none;background-color:CanvasText}'
      '[data-ink=mark],[data-ring]>*{forced-color-adjust:none;background-color:Highlight}'
      '$_chosen [data-ink=line]{background-color:Highlight}'
      '$_chosen:not(:has([data-ink=line])){outline:2px solid Highlight;outline-offset:-2px}'
      ':focus-visible:not(:has(>[data-ring]),:has(>[data-ring]) *){outline:2px solid Highlight}'
      '}',
  '@layer r{[data-failed]{animation:bbshake 300ms ease}@keyframes bbshake{20%,60%{translate:-4px 0}40%,80%{translate:4px 0}}}',
  '@layer r{input[type=range]::-webkit-slider-thumb{-webkit-appearance:none}}',
  '@layer r{[data-eased],[data-eased] *{transition:background-color var(--ease),border-color var(--ease),color var(--ease),transform var(--ease),opacity var(--ease)}}',
  '@layer r{@media (prefers-reduced-motion:reduce){*,*::before,*::after{transition:none!important;animation:none!important}}}',
];
