import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../data/models/models.dart';

class CookingGuideScreen extends StatefulWidget {
  const CookingGuideScreen({required this.recipe, super.key});

  final Recipe recipe;

  @override
  State<CookingGuideScreen> createState() => _CookingGuideScreenState();
}

class _CookingGuideScreenState extends State<CookingGuideScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  int _step = 0;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _goTo(int index) {
    if (widget.recipe.instructions.isEmpty) return;
    setState(() {
      _step = index.clamp(0, widget.recipe.instructions.length - 1).toInt();
    });
    _controller
      ..reset()
      ..repeat();
  }

  @override
  Widget build(BuildContext context) {
    final instructions = widget.recipe.instructions;
    if (instructions.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Cooking Guide')),
        body: const Center(child: Text('No cooking steps are available.')),
      );
    }

    final instruction = instructions[_step];
    final action = CookingActionDetector.detect(instruction);

    return Scaffold(
      appBar: AppBar(title: Text(widget.recipe.title)),
      body: SafeArea(
        child: Column(
          children: [
            LinearProgressIndicator(
              value: (_step + 1) / instructions.length,
              minHeight: 5,
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(18, 18, 18, 120),
                children: [
                  Row(
                    children: [
                      Text(
                        'Step ${_step + 1} of ${instructions.length}',
                        style: const TextStyle(
                          color: AppColors.primary,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const Spacer(),
                      IconButton(
                        tooltip: 'Replay animation',
                        onPressed: () {
                          _controller
                            ..reset()
                            ..repeat();
                        },
                        icon: const Icon(Icons.replay),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  AnimatedBuilder(
                    animation: _controller,
                    builder: (context, _) => Container(
                      height: 300,
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF4EC),
                        borderRadius: BorderRadius.circular(28),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(28),
                        child: CustomPaint(
                          painter: CookingActionPainter(
                            progress: _controller.value,
                            action: action,
                            instruction: instruction,
                          ),
                          child: const SizedBox.expand(),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 22),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 300),
                    child: Text(
                      instruction,
                      key: ValueKey(_step),
                      style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                            height: 1.35,
                          ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    CookingActionDetector.label(action),
                    style: const TextStyle(
                      color: AppColors.muted,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.all(16),
        child: Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _step == 0 ? null : () => _goTo(_step - 1),
                icon: const Icon(Icons.arrow_back),
                label: const Text('Previous'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton.icon(
                onPressed: _step == instructions.length - 1
                    ? () => Navigator.pop(context)
                    : () => _goTo(_step + 1),
                icon: Icon(
                  _step == instructions.length - 1
                      ? Icons.check
                      : Icons.arrow_forward,
                ),
                label: Text(
                  _step == instructions.length - 1 ? 'Done' : 'Next',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

enum CookingAction {
  crackEgg,
  season,
  fry,
  chop,
  mix,
  pour,
  boil,
  bake,
  steam,
  wash,
  serve,
  prepare,
}

class CookingActionDetector {
  static CookingAction detect(String instruction) {
    final text = instruction.toLowerCase();
    if (text.contains('crack') ||
        text.contains('break the egg') ||
        text.contains('beat the egg')) {
      return CookingAction.crackEgg;
    }
    if (text.contains('salt') ||
        text.contains('pepper') ||
        text.contains('season') ||
        text.contains('sprinkle')) {
      return CookingAction.season;
    }
    if (text.contains('fry') ||
        text.contains('sear') ||
        text.contains('sauté') ||
        text.contains('saute') ||
        text.contains('grill') ||
        text.contains('pan') ||
        text.contains('brown')) {
      return CookingAction.fry;
    }
    if (text.contains('chop') ||
        text.contains('slice') ||
        text.contains('dice') ||
        text.contains('cut') ||
        text.contains('mince') ||
        text.contains('peel')) {
      return CookingAction.chop;
    }
    if (text.contains('mix') ||
        text.contains('stir') ||
        text.contains('whisk') ||
        text.contains('blend') ||
        text.contains('knead') ||
        text.contains('marinate') ||
        text.contains('combine')) {
      return CookingAction.mix;
    }
    if (text.contains('pour') ||
        text.contains('add water') ||
        text.contains('add oil') ||
        text.contains('drizzle') ||
        text.contains('drain')) {
      return CookingAction.pour;
    }
    if (text.contains('boil') ||
        text.contains('simmer') ||
        text.contains('blanch')) {
      return CookingAction.boil;
    }
    if (text.contains('bake') ||
        text.contains('roast') ||
        text.contains('toast') ||
        text.contains('microwave') ||
        text.contains('oven')) {
      return CookingAction.bake;
    }
    if (text.contains('steam')) return CookingAction.steam;
    if (text.contains('wash') || text.contains('rinse')) {
      return CookingAction.wash;
    }
    if (text.contains('serve') ||
        text.contains('plate') ||
        text.contains('garnish')) {
      return CookingAction.serve;
    }
    if (text.contains('cook') || text.contains('heat')) {
      return CookingAction.fry;
    }
    return CookingAction.prepare;
  }

  static String label(CookingAction action) => switch (action) {
        CookingAction.crackEgg => 'Animated action: crack and add the egg',
        CookingAction.season => 'Animated action: shake seasoning into the bowl',
        CookingAction.fry => 'Animated action: cook until the food changes colour',
        CookingAction.chop => 'Animated action: chop the ingredient',
        CookingAction.mix => 'Animated action: stir and combine',
        CookingAction.pour => 'Animated action: pour the ingredient',
        CookingAction.boil => 'Animated action: boil or simmer',
        CookingAction.bake => 'Animated action: bake or roast',
        CookingAction.steam => 'Animated action: steam',
        CookingAction.wash => 'Animated action: wash or rinse',
        CookingAction.serve => 'Animated action: plate and serve',
        CookingAction.prepare => 'Animated action: prepare this step',
      };
}

class CookingActionPainter extends CustomPainter {
  const CookingActionPainter({
    required this.progress,
    required this.action,
    required this.instruction,
  });

  final double progress;
  final CookingAction action;
  final String instruction;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    switch (action) {
      case CookingAction.crackEgg:
        _paintCrackEgg(canvas, size, center);
        break;
      case CookingAction.season:
        _paintSeason(canvas, size, center);
        break;
      case CookingAction.fry:
        _paintFry(canvas, size, center);
        break;
      case CookingAction.chop:
        _paintChop(canvas, size, center);
        break;
      case CookingAction.mix:
        _paintMix(canvas, size, center);
        break;
      case CookingAction.pour:
        _paintPour(canvas, size, center);
        break;
      case CookingAction.boil:
        _paintBoil(canvas, size, center);
        break;
      case CookingAction.bake:
        _paintBake(canvas, size, center);
        break;
      case CookingAction.steam:
        _paintSteam(canvas, size, center);
        break;
      case CookingAction.wash:
        _paintWash(canvas, size, center);
        break;
      case CookingAction.serve:
        _paintServe(canvas, size, center);
        break;
      case CookingAction.prepare:
        _paintPrepare(canvas, size, center);
        break;
    }
  }

  Paint _paint(Color color, {PaintingStyle style = PaintingStyle.fill, double width = 4}) =>
      Paint()
        ..color = color
        ..style = style
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round;

  void _bowl(Canvas canvas, Offset center, {double width = 150}) {
    final rect = Rect.fromCenter(
      center: Offset(center.dx, center.dy + 55),
      width: width,
      height: 74,
    );
    canvas.drawArc(
      rect,
      0,
      math.pi,
      false,
      _paint(AppColors.primary, style: PaintingStyle.stroke, width: 7),
    );
    canvas.drawLine(
      Offset(center.dx - width / 2, center.dy + 55),
      Offset(center.dx + width / 2, center.dy + 55),
      _paint(const Color(0xFF7E4B33), width: 5),
    );
  }

  void _paintCrackEgg(Canvas canvas, Size size, Offset center) {
    _bowl(canvas, center);
    final split = math.sin(progress * math.pi).abs() * 25;
    final eggY = center.dy - 70 + progress * 18;
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(center.dx - split, eggY),
        width: 40,
        height: 52,
      ),
      _paint(Colors.white),
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(center.dx + split, eggY),
        width: 40,
        height: 52,
      ),
      _paint(Colors.white),
    );
    final drop = Curves.easeIn.transform(progress);
    canvas.drawCircle(
      Offset(center.dx, center.dy - 38 + drop * 90),
      16,
      _paint(const Color(0xFFFFB300)),
    );
  }

  void _paintSeason(Canvas canvas, Size size, Offset center) {
    _bowl(canvas, center);
    final shake = math.sin(progress * math.pi * 6) * 9;
    final shaker = Rect.fromCenter(
      center: Offset(center.dx + shake, center.dy - 70),
      width: 58,
      height: 76,
    );
    canvas.save();
    canvas.rotateAt(center.dx + shake, center.dy - 70, -0.25);
    canvas.drawRRect(
      RRect.fromRectAndRadius(shaker, const Radius.circular(12)),
      _paint(const Color(0xFF8D6E63)),
    );
    canvas.restore();
    for (var i = 0; i < 8; i++) {
      final t = (progress + i / 8) % 1;
      canvas.drawCircle(
        Offset(center.dx + (i.isEven ? -8 : 8), center.dy - 25 + t * 90),
        2.6,
        _paint(const Color(0xFF5D4037)),
      );
    }
  }

  void _paintFry(Canvas canvas, Size size, Offset center) {
    final panCenter = Offset(center.dx, center.dy + 30);
    canvas.drawOval(
      Rect.fromCenter(center: panCenter, width: 190, height: 100),
      _paint(const Color(0xFF424242)),
    );
    canvas.drawLine(
      Offset(center.dx + 85, center.dy + 30),
      Offset(center.dx + 145, center.dy - 5),
      _paint(const Color(0xFF424242), width: 18),
    );
    final isChicken = instruction.toLowerCase().contains('chicken');
    final cooked = Curves.easeInOut.transform(progress);
    final rawColor = isChicken ? const Color(0xFFF3A6A6) : Colors.white;
    final cookedColor = isChicken ? const Color(0xFFB56B3A) : const Color(0xFFFFF3C4);
    final foodColor = Color.lerp(rawColor, cookedColor, cooked)!;
    canvas.drawOval(
      Rect.fromCenter(
        center: panCenter,
        width: isChicken ? 100 : 112,
        height: isChicken ? 55 : 72,
      ),
      _paint(foodColor),
    );
    if (!isChicken) {
      canvas.drawCircle(
        panCenter,
        21,
        _paint(Color.lerp(const Color(0xFFFFD54F), const Color(0xFFFFA000), cooked)!),
      );
    }
  }

  void _paintChop(Canvas canvas, Size size, Offset center) {
    final board = Rect.fromCenter(
      center: Offset(center.dx, center.dy + 45),
      width: 210,
      height: 100,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(board, const Radius.circular(16)),
      _paint(const Color(0xFFD7A86E)),
    );
    final pieces = 4;
    for (var i = 0; i < pieces; i++) {
      final spread = progress * 12;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(
              center.dx - 54 + i * 36 + (i - 1.5) * spread,
              center.dy + 42,
            ),
            width: 30,
            height: 30,
          ),
          const Radius.circular(7),
        ),
        _paint(const Color(0xFF7CB342)),
      );
    }
    final knifeY = center.dy - 40 + (math.sin(progress * math.pi * 4).abs() * 70);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(center.dx - 70, knifeY, 135, 16),
        const Radius.circular(5),
      ),
      _paint(const Color(0xFFB0BEC5)),
    );
    canvas.drawRect(
      Rect.fromLTWH(center.dx + 55, knifeY - 7, 45, 30),
      _paint(const Color(0xFF5D4037)),
    );
  }

  void _paintMix(Canvas canvas, Size size, Offset center) {
    _bowl(canvas, center, width: 180);
    final angle = progress * math.pi * 2;
    final spoonTop = Offset(
      center.dx + math.cos(angle) * 42,
      center.dy + 20 + math.sin(angle) * 18,
    );
    canvas.drawLine(
      spoonTop,
      Offset(spoonTop.dx + 35, spoonTop.dy - 78),
      _paint(const Color(0xFF78909C), width: 9),
    );
    canvas.drawCircle(spoonTop, 14, _paint(const Color(0xFF78909C)));
  }

  void _paintPour(Canvas canvas, Size size, Offset center) {
    _bowl(canvas, center);
    canvas.save();
    final angle = -0.45 - 0.35 * math.sin(progress * math.pi).abs();
    canvas.translate(center.dx - 20, center.dy - 75);
    canvas.rotate(angle);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(-38, -35, 76, 70),
        const Radius.circular(12),
      ),
      _paint(const Color(0xFF90CAF9)),
    );
    canvas.restore();
    final streamHeight = 75 * math.sin(progress * math.pi).abs();
    canvas.drawLine(
      Offset(center.dx + 10, center.dy - 40),
      Offset(center.dx + 10, center.dy - 40 + streamHeight),
      _paint(const Color(0xFF42A5F5), width: 7),
    );
  }

  void _paintBoil(Canvas canvas, Size size, Offset center) {
    final pot = Rect.fromCenter(
      center: Offset(center.dx, center.dy + 35),
      width: 185,
      height: 105,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(pot, const Radius.circular(18)),
      _paint(const Color(0xFF607D8B)),
    );
    canvas.drawLine(
      Offset(center.dx - 105, center.dy - 8),
      Offset(center.dx + 105, center.dy - 8),
      _paint(const Color(0xFF455A64), width: 12),
    );
    for (var i = 0; i < 7; i++) {
      final t = (progress + i / 7) % 1;
      final x = center.dx - 65 + i * 22;
      canvas.drawCircle(
        Offset(x, center.dy + 60 - t * 75),
        5 + 4 * (1 - t),
        _paint(const Color(0xFFBBDEFB), style: PaintingStyle.stroke, width: 3),
      );
    }
  }

  void _paintBake(Canvas canvas, Size size, Offset center) {
    final oven = Rect.fromCenter(center: center, width: 220, height: 180);
    canvas.drawRRect(
      RRect.fromRectAndRadius(oven, const Radius.circular(20)),
      _paint(const Color(0xFF616161)),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(center.dx, center.dy + 22),
          width: 165,
          height: 105,
        ),
        const Radius.circular(12),
      ),
      _paint(const Color(0xFF2C2C2C)),
    );
    final glow = 0.45 + 0.35 * math.sin(progress * math.pi * 2).abs();
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(center.dx, center.dy + 35),
          width: 112,
          height: 40,
        ),
        const Radius.circular(10),
      ),
      _paint(Color.lerp(const Color(0xFFFFCC80), const Color(0xFFFF8A65), glow)!),
    );
  }

  void _paintSteam(Canvas canvas, Size size, Offset center) {
    _paintBoil(canvas, size, center);
    for (var i = 0; i < 3; i++) {
      final path = Path();
      final x = center.dx - 45 + i * 45;
      path.moveTo(x, center.dy - 35);
      path.cubicTo(
        x - 18,
        center.dy - 65 - progress * 15,
        x + 20,
        center.dy - 90,
        x,
        center.dy - 120,
      );
      canvas.drawPath(
        path,
        _paint(const Color(0xFFB0BEC5), style: PaintingStyle.stroke, width: 5),
      );
    }
  }

  void _paintWash(Canvas canvas, Size size, Offset center) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: center, width: 120, height: 75),
        const Radius.circular(24),
      ),
      _paint(const Color(0xFF7CB342)),
    );
    for (var i = 0; i < 8; i++) {
      final t = (progress + i / 8) % 1;
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(center.dx - 80 + i * 22, center.dy - 100 + t * 180),
          width: 9,
          height: 16,
        ),
        _paint(const Color(0xFF64B5F6)),
      );
    }
  }

  void _paintServe(Canvas canvas, Size size, Offset center) {
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(center.dx, center.dy + 38),
        width: 220,
        height: 90,
      ),
      _paint(const Color(0xFFE0E0E0)),
    );
    final rise = 18 * math.sin(progress * math.pi).abs();
    canvas.drawCircle(
      Offset(center.dx - 34, center.dy + 20 - rise),
      30,
      _paint(const Color(0xFFFFB74D)),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(center.dx + 35, center.dy + 18 - rise),
          width: 72,
          height: 45,
        ),
        const Radius.circular(14),
      ),
      _paint(const Color(0xFF8D6E63)),
    );
    canvas.drawCircle(
      Offset(center.dx + 3, center.dy - 8 - rise),
      9,
      _paint(const Color(0xFF66BB6A)),
    );
  }

  void _paintPrepare(Canvas canvas, Size size, Offset center) {
    _bowl(canvas, center, width: 180);
    final bounce = math.sin(progress * math.pi * 2).abs() * 20;
    canvas.drawCircle(
      Offset(center.dx - 42, center.dy - 62 - bounce),
      22,
      _paint(const Color(0xFF81C784)),
    );
    canvas.drawCircle(
      Offset(center.dx + 18, center.dy - 78 + bounce / 2),
      19,
      _paint(const Color(0xFFFFB74D)),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(center.dx + 58, center.dy - 48 - bounce / 3),
          width: 36,
          height: 36,
        ),
        const Radius.circular(8),
      ),
      _paint(const Color(0xFFE57373)),
    );
  }

  @override
  bool shouldRepaint(covariant CookingActionPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.action != action ||
      oldDelegate.instruction != instruction;
}

extension on Canvas {
  void rotateAt(double x, double y, double radians) {
    translate(x, y);
    rotate(radians);
    translate(-x, -y);
  }
}
