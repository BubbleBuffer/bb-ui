// The canvas: how pointer, key and trackpad input become viewport moves or
// tool calls. A recording tool stands in for the app's tools.

import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

class _Tool extends BbCanvasTool {
  _Tool({this.claims = true});
  final bool claims;
  final log = <String>[];
  BbCanvasPointer? last;

  String _p(BbCanvasPointer p) =>
      '${p.position.dx.round()},${p.position.dy.round()}';

  @override
  bool down(BbCanvasPointer p) {
    last = p;
    log.add('down ${_p(p)}');
    return claims;
  }

  @override
  void move(BbCanvasPointer p) {
    last = p;
    log.add('move ${_p(p)}');
  }

  @override
  void up(BbCanvasPointer p) => log.add('up ${_p(p)}');

  @override
  void cancel() => log.add('cancel');

  @override
  void hover(BbCanvasPointer p) => log.add('hover ${_p(p)}');
}

const _size = Size(400, 300);

Future<BbViewport> _pump(
  WidgetTester tester, {
  BbCanvasTool? tool,
  BbViewport? viewport,
  BbCanvasInput input = const BbCanvasInput(),
  List<BbPart> parts = const [],
  Widget? overlay,
}) async {
  final v = viewport ?? BbViewport(zoom: 2, offset: const Offset(10, 20));
  await tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: Align(
        alignment: Alignment.topLeft,
        child: SizedBox.fromSize(
          size: _size,
          child: BbCanvas(
            viewport: v,
            tool: tool,
            input: input,
            parts: parts,
            overlay: overlay,
            builder: (context, viewport) => const SizedBox.expand(),
          ),
        ),
      ),
    ),
  );
  return v;
}

Future<void> _scroll(
  WidgetTester tester,
  Offset at,
  Offset delta, {
  PointerDeviceKind kind = PointerDeviceKind.mouse,
}) async {
  final pointer = TestPointer(7, kind);
  await tester.sendEventToBinding(pointer.hover(at));
  await tester.sendEventToBinding(pointer.scroll(delta));
  await tester.pump();
}

void main() {
  testWidgets('a mouse drag reaches the tool in content coordinates', (
    tester,
  ) async {
    final tool = _Tool();
    final v = await _pump(tester, tool: tool);
    final g = await tester.startGesture(
      const Offset(110, 120),
      kind: PointerDeviceKind.mouse,
    );
    await g.moveTo(const Offset(210, 220));
    // The pointer keeps its gesture outside the canvas.
    await g.moveTo(const Offset(900, 900));
    await g.up();
    expect(tool.log, [
      'down 50,50',
      'move 100,100',
      'move 445,440',
      'up 445,440',
    ]);
    expect(tool.last!.contentPerPixel, 0.5);
    expect((v.zoom, v.offset), (2.0, const Offset(10, 20)));
  });

  testWidgets('a second finger cancels the tool and pinches', (tester) async {
    final tool = _Tool();
    final v = await _pump(tester, tool: tool);
    final a = await tester.startGesture(
      const Offset(150, 150),
      pointer: 1,
      kind: PointerDeviceKind.touch,
    );
    await a.moveTo(const Offset(160, 150));
    final b = await tester.startGesture(
      const Offset(250, 150),
      pointer: 2,
      kind: PointerDeviceKind.touch,
    );
    expect(tool.log, ['down 70,65', 'move 75,65', 'cancel']);
    final under = v.toContent(const Offset(205, 150));
    await b.moveTo(const Offset(350, 150)); // fingers 160..350: 90 -> 190
    expect(v.zoom, closeTo(2 * 190 / 90, 1e-6));
    expect(v.toContent(const Offset(255, 150)).dx, closeTo(under.dx, 1e-6));
    await a.up();
    await b.up();
    // The tool heard nothing more: no up, no moves.
    expect(tool.log.length, 3);
  });

  testWidgets('Escape and a cancelled pointer cancel the tool once', (
    tester,
  ) async {
    final tool = _Tool();
    await _pump(tester, tool: tool);
    var g = await tester.startGesture(
      const Offset(50, 50),
      kind: PointerDeviceKind.mouse,
    );
    await g.moveBy(const Offset(10, 0));
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await g.moveBy(const Offset(10, 0));
    await g.up();
    expect(tool.log, ['down 20,15', 'move 25,15', 'cancel']);

    tool.log.clear();
    g = await tester.startGesture(
      const Offset(50, 50),
      pointer: 3,
      kind: PointerDeviceKind.touch,
    );
    await g.cancel();
    expect(tool.log, ['down 20,15', 'cancel']);
  });

  testWidgets('a window losing focus mid-drag ends the drag once', (
    tester,
  ) async {
    final tool = _Tool();
    await _pump(tester, tool: tool);
    final g = await tester.startGesture(
      const Offset(50, 50),
      kind: PointerDeviceKind.mouse,
    );
    await g.moveTo(const Offset(900, 900)); // far outside the canvas
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await g.moveBy(const Offset(10, 0));
    await g.up();
    expect(tool.log, ['down 20,15', 'move 445,440', 'cancel']);
  });

  testWidgets(
    'middle button, Space and an unclaimed drag pan; the tool waits',
    (tester) async {
      final tool = _Tool();
      final v = await _pump(tester, tool: tool);
      var g = await tester.startGesture(
        const Offset(100, 100),
        kind: PointerDeviceKind.mouse,
        buttons: kMiddleMouseButton,
      );
      await g.moveBy(const Offset(30, 10));
      await g.up();
      expect(v.offset, const Offset(40, 30));

      await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
      g = await tester.startGesture(
        const Offset(100, 100),
        pointer: 2,
        kind: PointerDeviceKind.mouse,
      );
      await g.moveBy(const Offset(-5, 5));
      await g.up();
      await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
      expect(v.offset, const Offset(35, 35));
      expect(tool.log, isEmpty);

      // A tool that declines the press leaves a touch drag to the canvas.
      final decline = _Tool(claims: false);
      await _pump(tester, tool: decline, viewport: v);
      g = await tester.startGesture(
        const Offset(100, 100),
        pointer: 5,
        kind: PointerDeviceKind.touch,
      );
      await g.moveBy(const Offset(10, 0));
      await g.up();
      expect(v.offset, const Offset(45, 35));
      expect(decline.log, ['down 33,33']);
    },
  );

  testWidgets('the wheel zooms about the pointer, by input configuration', (
    tester,
  ) async {
    final v = await _pump(tester);
    const at = Offset(210, 120);
    final under = v.toContent(at);
    await _scroll(tester, at, const Offset(0, -100));
    expect(v.zoom, greaterThan(2.7));
    expect(v.toContent(at).dx, closeTo(under.dx, 1e-6));
    expect(v.toContent(at).dy, closeTo(under.dy, 1e-6));

    // Shift pans sideways; the wheel off leaves everything alone.
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    final before = v.offset;
    await _scroll(tester, at, const Offset(0, 40));
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    expect(v.offset, before + const Offset(-40, 0));

    final off = await _pump(
      tester,
      viewport: BbViewport(),
      input: const BbCanvasInput(
        wheel: BbWheelAction.none,
        shiftWheel: BbWheelAction.none,
      ),
    );
    await _scroll(tester, at, const Offset(0, -100));
    expect(off.zoom, 1);
  });

  testWidgets('trackpad pan and pinch move the viewport', (tester) async {
    final v = await _pump(tester);
    final pad = TestPointer(2, PointerDeviceKind.trackpad);
    const at = Offset(200, 150);
    final under = v.toContent(at - const Offset(20, 0));
    await tester.sendEventToBinding(pad.panZoomStart(at));
    await tester.sendEventToBinding(
      pad.panZoomUpdate(at, pan: const Offset(20, 0), scale: 1.5),
    );
    await tester.sendEventToBinding(pad.panZoomEnd());
    expect(v.zoom, closeTo(3, 1e-9));
    // The pan moved the content 20 right, then the pinch kept what was under
    // the pointer there.
    expect(v.toContent(at).dx, closeTo(under.dx, 1e-6));
  });

  testWidgets('parts in content coordinates follow the viewport', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final v = await _pump(
      tester,
      parts: const [
        BbPart(
          identifier: 'node',
          label: 'Node',
          rect: Rect.fromLTWH(0, 0, 10, 10),
        ),
      ],
    );
    Rect partRect() =>
        tester.getRect(find.byKey(const ValueKey('bb-part-node')));
    expect(partRect(), const Rect.fromLTWH(10, 20, 20, 20));
    v.panBy(const Offset(5, 5));
    await tester.pump();
    expect(partRect(), const Rect.fromLTWH(15, 25, 20, 20));
    semantics.dispose();
  });

  testWidgets('the zoom Intents drive the viewport through ZoomControl', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final v = BbViewport(contentBounds: const Rect.fromLTWH(0, 0, 200, 150));
    await tester.pumpWidget(
      AppTheme(
        colors: AppColors.darkTheme,
        density: Density.pointer,
        child: WidgetsApp(
          color: const Color(0xFF000000),
          builder: (context, _) => BbViewportActions(
            viewport: v,
            child: Align(
              alignment: Alignment.topLeft,
              child: SizedBox.fromSize(
                size: _size,
                child: BbCanvas(
                  viewport: v,
                  builder: (context, viewport) => const SizedBox.expand(),
                  overlay: ListenableBuilder(
                    listenable: v,
                    builder: (context, _) => Align(
                      alignment: Alignment.bottomRight,
                      child: ZoomControl(
                        zoom: v.zoom,
                        fit: const ZoomFitIntent(),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.bySemanticsLabel('Zoom in'));
    expect(v.zoom, 1.25);
    await tester.pump();
    await tester.tap(find.text('125%'));
    expect(v.zoom, 1);
    await tester.tap(find.bySemanticsLabel('Zoom to fit'));
    expect(v.zoom, 2); // the 200 x 150 content fills 400 x 300
    semantics.dispose();
  });

  testWidgets('BbViewportTransform draws its child through the viewport', (
    tester,
  ) async {
    final v = BbViewport(zoom: 2, offset: const Offset(10, 20));
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: SizedBox.fromSize(
            size: _size,
            child: BbViewportTransform(
              viewport: v,
              child: const SizedBox(key: ValueKey('box'), width: 5, height: 5),
            ),
          ),
        ),
      ),
    );
    final box = find.byKey(const ValueKey('box'));
    expect(tester.getTopLeft(box), const Offset(10, 20));
    expect(tester.getBottomRight(box), const Offset(20, 30));
    v.panBy(const Offset(5, 5));
    await tester.pump();
    expect(tester.getTopLeft(box), const Offset(15, 25));
  });
}

