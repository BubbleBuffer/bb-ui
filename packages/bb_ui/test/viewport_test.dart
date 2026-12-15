// The viewport model: no widgets, so these run on plain numbers.

import 'package:bb_ui/viewport.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

Matcher _near(Offset o) => predicate<Offset>(
  (v) => (v - o).distance < 1e-6,
  'is within 1e-6 of $o',
);

void main() {
  test('screen and content map to each other and round trip', () {
    final v = BbViewport(zoom: 2.5, offset: const Offset(30, -40))
      ..resize(const Size(400, 300));
    expect(v.toScreen(const Offset(10, 10)), const Offset(55, -15));
    const p = Offset(123.5, 77.25);
    expect(v.toScreen(v.toContent(p)), _near(p));
    const r = Rect.fromLTRB(10, 20, 210, 120);
    final back = v.rectToScreen(v.rectToContent(r));
    expect(back.topLeft, _near(r.topLeft));
    expect(back.bottomRight, _near(r.bottomRight));
    expect(v.visibleContent.width, closeTo(400 / 2.5, 1e-9));
  });

  test('zooming about a point keeps the content under it', () {
    final v = BbViewport(zoom: 1.5, offset: const Offset(-20, 35))
      ..resize(const Size(400, 300));
    const focal = Offset(310, 90);
    final under = v.toContent(focal);
    v.zoomBy(focal, 1.7);
    expect(v.zoom, closeTo(2.55, 1e-9));
    expect(v.toContent(focal), _near(under));
    // At the limit nothing moves, and the point stays where it was.
    v.zoomAt(focal, 1000);
    expect(v.zoom, v.maxZoom);
    final offset = v.offset;
    v.zoomBy(focal, 2);
    expect(v.offset, offset);
  });

  test('bounds: free, cover and reachable keep the content where promised', () {
    const content = Rect.fromLTWH(0, 0, 800, 600);
    BbViewport make(BbViewportBounds b) => BbViewport(
      bounds: b,
      contentBounds: content,
      minZoom: 0.1,
      maxZoom: 8,
    )..resize(const Size(400, 300));

    final free = make(BbViewportBounds.free)..panBy(const Offset(5000, 5000));
    expect(free.offset, const Offset(5000, 5000));

    // Cover: the zoom cannot fall below the one that fills the view, and the
    // content's edges cannot enter it.
    final cover = make(BbViewportBounds.cover);
    cover.zoomAt(Offset.zero, 0.2);
    expect(cover.zoom, 0.5);
    cover.panBy(const Offset(900, 900));
    expect(cover.offset, Offset.zero);
    cover.panBy(const Offset(-9000, -9000));
    expect(cover.offset, const Offset(400 - 800 * 0.5, 300 - 600 * 0.5));
    cover.zoomAt(const Offset(200, 150), 2);
    final r = cover.rectToScreen(content);
    expect(
      r.left <= 0 && r.top <= 0 && r.right >= 400 && r.bottom >= 300,
      isTrue,
    );

    // Reachable: the centre may reach any content point, and no further.
    final reach = make(BbViewportBounds.reachable)
      ..panBy(const Offset(9000, 9000));
    expect(reach.toContent(const Offset(200, 150)), const Offset(0, 0));
    reach.panBy(const Offset(-99999, -99999));
    expect(reach.toContent(const Offset(200, 150)), const Offset(800, 600));
  });

  test('fit, centre, reveal and reset place the content', () {
    final v = BbViewport(contentBounds: const Rect.fromLTWH(0, 0, 200, 100))
      ..resize(const Size(400, 300));
    v.fit(padding: const EdgeInsets.all(20));
    expect(v.zoom, 1.8); // 360 / 200
    expect(v.toScreen(const Offset(100, 50)), const Offset(200, 150));
    v.fit(maxZoom: 1);
    expect(v.zoom, 1);

    v.reset();
    expect((v.zoom, v.offset), (1.0, Offset.zero));
    v.centerOn(const Offset(500, 500));
    expect(v.toScreen(const Offset(500, 500)), const Offset(200, 150));

    v.reset();
    final before = v.offset;
    v.reveal(const Rect.fromLTWH(10, 10, 20, 20)); // already in view
    expect(v.offset, before);
    v.reveal(
      const Rect.fromLTWH(500, 100, 50, 50),
      margin: const EdgeInsets.all(10),
    );
    expect(v.rectToScreen(const Rect.fromLTWH(500, 100, 50, 50)).right, 390);
  });

  test('listeners hear changes, not repeats', () {
    final v = BbViewport()..resize(const Size(100, 100));
    var calls = 0;
    v.addListener(() => calls++);
    v.panBy(const Offset(5, 0));
    v.panBy(Offset.zero);
    v.zoomAt(Offset.zero, 1);
    expect(calls, 1);
  });
}
