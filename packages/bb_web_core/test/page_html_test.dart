import 'package:bb_web_core/core.dart';
import 'package:bb_web_core/server.dart';
import 'package:test/test.dart';

void main() {
  test('a page points only where a page may', () {
    const kept = [
      'https://a.example/x',
      'HTTP://a.example',
      'mailto:a@b.example',
      '/a',
      'a/b?c=d:e',
      '#top',
    ];
    const dropped = [
      'javascript:1',
      ' JavaScript:1',
      'java\tscript:1',
      'data:text/html,x',
      '//a.example',
      r'/\a.example',
      'file:///x',
      'x:y',
    ];
    final html = pageHtml(
      () => Dom(
        children: [
          for (final a in kept) Dom(tag: 'a', attrs: {'href': a}),
          for (final a in dropped) Dom(tag: 'a', attrs: {'href': a}),
          for (final a in dropped) Dom(tag: 'img', attrs: {'src': a}),
        ],
      ),
      title: 't',
      icon: 'javascript:1',
      fonts: 'javascript:1',
    );
    final written = [
      for (final m in RegExp(r'(?:href|src)="([^"]*)"').allMatches(html)) m[1],
    ];
    expect(written, ['data:,', ...kept]);
    expect(html, isNot(contains('javascript:')));
  });

  test('words of a page never bring a script, and head data is escaped', () {
    final html = pageHtml(
      () => const Dom(text: 'an attribute data-follow'),
      title: '</title><script>',
      lang: 'de"',
      meta: [(name: null, property: 'og:title', content: '"><script>')],
      fontFiles: ['/f/a.woff2', '/f/b(1).woff2', '/f/c.woff2'],
    );
    expect(html, isNot(contains('<script')));
    expect(html, contains('<html lang="de&quot;">'));
    expect(html, contains('url(/f/b%281%29.woff2)'));
  });

  test(
    'a link preview shows the page\'s picture large, else the icon small',
    () {
      List<String> tags(List<PageMeta> meta) => [
        for (final m in meta) '${m.name ?? m.property}=${m.content}',
      ];
      const icon = (
        url: 'https://a.example/icon-192.png',
        width: 192,
        height: 192,
        alt: null,
      );
      expect(
        tags(
          previewTags(
            title: 'Trip',
            description: 'words',
            url: 'https://a.example/s/x',
            site: 'Notes',
            image: (
              url: 'https://a.example/p.jpg',
              width: 1200,
              height: 800,
              alt: 'a hill',
            ),
            icon: icon,
          ),
        ),
        [
          'og:type=website',
          'og:title=Trip',
          'og:description=words',
          'og:url=https://a.example/s/x',
          'og:site_name=Notes',
          'og:image=https://a.example/p.jpg',
          'og:image:width=1200',
          'og:image:height=800',
          'og:image:alt=a hill',
          'twitter:card=summary_large_image',
        ],
      );
      // A picture that is not at an absolute address is none.
      expect(
        tags(
          previewTags(
            title: 'Trip',
            url: '/s/x',
            image: (url: '/p.jpg', width: 1200, height: 800, alt: null),
            icon: icon,
          ),
        ),
        [
          'og:type=website',
          'og:title=Trip',
          'og:image=https://a.example/icon-192.png',
          'og:image:width=192',
          'og:image:height=192',
          'og:image:type=image/png',
          'twitter:card=summary',
        ],
      );
    },
  );

  test(
    'a page is built for a narrow window where its code asks the window',
    () {
      final asks = pageHtml(
        () => Builder(
          builder: (context) => ColoredBox(
            color: MediaQuery.sizeOf(context).width < 600
                ? const Color(0xFF112233)
                : const Color(0xFF445566),
            child: const SizedBox(width: 10, height: 10),
          ),
        ),
        title: 't',
      );
      expect(asks, contains('@media (max-width:599.98px)'));
      expect(asks, contains('#112233'));
    },
  );
}
