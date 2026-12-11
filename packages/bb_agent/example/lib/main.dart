import 'package:bb_agent/bb_agent.dart';
import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/widgets.dart';

/// Run with `--dart-define=BB_AGENT=<info file path>` (or the environment
/// variable BB_AGENT) to let an agent drive it; without it the app is plain.
Future<void> main() async {
  await BbAgent.start();
  runApp(const ExampleApp());
}

class AddIntent extends Intent {
  const AddIntent();
}

class ExampleApp extends StatefulWidget {
  const ExampleApp({super.key});
  @override
  State<ExampleApp> createState() => _ExampleAppState();
}

class _ExampleAppState extends State<ExampleApp> {
  int count = 0;
  Offset dot = const Offset(120, 100);
  Offset dot2 = const Offset(240, 100);
  final text = TextEditingController();
  final focus = FocusNode();

  @override
  Widget build(BuildContext context) => WidgetsApp(
    color: AppColors.light.desk,
    debugShowCheckedModeBanner: false,
    pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
      settings: settings,
      pageBuilder: (context, a, b) => builder(context),
    ),
    builder: (context, child) => AppTheme.profile(
      profile: ThemeProfile.standard,
      dark: false,
      density: Density.pointer,
      child: Actions(
        actions: {
          AddIntent: CallbackAction<AddIntent>(
            onInvoke: (_) {
              setState(() => count++);
              return null;
            },
          ),
        },
        child: child!,
      ),
    ),
    home: Builder(
      builder: (context) => ColoredBox(
        color: context.colors.desk,
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Samples: $count', style: ts(context.type.title, context.colors.textPrimary)),
              const SizedBox(height: 12),
              const PrimaryButton(label: 'Add sample', intent: AddIntent()),
              const SizedBox(height: 12),
              SizedBox(
                width: 300,
                child: PlainField(
                  controller: text,
                  focusNode: focus,
                  style: ts(context.type.body, context.colors.textPrimary),
                  placeholder: 'Name',
                  semanticLabel: 'Name',
                ),
              ),
              const SizedBox(height: 12),
              // Canvas with its own pointer handling. Left: nothing tells the
              // semantics tree about the dot. Right: a Semantics node does.
              SizedBox(
                width: 400,
                height: 200,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: ColoredBox(color: context.colors.bgSecondary),
                    ),
                    _Dot(
                      pos: dot,
                      label: null,
                      onMove: (d) => setState(() => dot += d),
                    ),
                    _Dot(
                      pos: dot2,
                      label: 'Handle B',
                      onMove: (d) => setState(() => dot2 += d),
                    ),
                  ],
                ),
              ),
              Text(
                'dot A ${dot.dx.round()},${dot.dy.round()}  dot B ${dot2.dx.round()},${dot2.dy.round()}',
                style: ts(context.type.body, context.colors.textSecondary),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _Dot extends StatelessWidget {
  const _Dot({required this.pos, required this.label, required this.onMove});
  final Offset pos;
  final String? label;
  final ValueChanged<Offset> onMove;
  @override
  Widget build(BuildContext context) {
    // Positions are relative to the 400x200 canvas, which sits at 24,~120.
    final w = Listener(
      onPointerMove: (e) => onMove(e.delta),
      child: const SizedBox(width: 24, height: 24, child: DecoratedBox(
        decoration: BoxDecoration(color: Color(0xFFE5484D), shape: BoxShape.circle),
      )),
    );
    return Positioned(
      left: pos.dx - 12,
      top: pos.dy - 12,
      child: label == null ? w : Semantics(label: label, child: w),
    );
  }
}
