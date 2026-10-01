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
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(fontWeight: FontWeight.w800, height: 1.35),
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
                label: Text(_step == instructions.length - 1 ? 'Done' : 'Next'),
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
  static final _patterns = <CookingAction, String>{
    CookingAction.crackEgg: r'crack|break the egg|打入|磕.*蛋|打鸡蛋',
    CookingAction.wash: r'wash|rinse|洗净|清洗|冲洗|淘洗',
    CookingAction.chop: r'chop|slice|dice|cut|mince|peel|切|剁|去皮|削皮|拍碎',
    CookingAction.mix:
        r'mix|stir(?![ -]?fry)|whisk|blend|knead|marinate|combine|搅|拌|揉|腌|打散',
    CookingAction.pour: r'pour|add|drizzle|drain|倒入|加入|放入|沥干|加水|加油',
    CookingAction.season: r'season|sprinkle|调味|撒|加盐|加糖',
    CookingAction.fry: r'fry|sear|sauté|saute|grill|brown|炒|煎|炸|热锅|开火|翻面',
    CookingAction.boil: r'boil|simmer|blanch|煮|炖|焯|烧开|煲',
    CookingAction.bake: r'bake|roast|toast|microwave|oven|烤|烘|微波',
    CookingAction.steam: r'steam|蒸',
    CookingAction.serve: r'serve|plate|garnish|盛|装盘|出锅|关火',
    CookingAction.prepare: r'rest|wait|cool|soak|cover|静置|冷却|浸泡|盖上|等待|备用',
  };

  /// Keep every recognised action, in the order it occurs in the instruction.
  static List<CookingAction> detectAll(String instruction) {
    final matches = <(int, CookingAction)>[];
    for (final entry in _patterns.entries) {
      for (final match in RegExp(
        entry.value,
        caseSensitive: false,
      ).allMatches(instruction)) {
        // Negated optional advice must not become a positive instruction.
        final prefix = instruction.substring(
          math.max(0, match.start - 8),
          match.start,
        );
        if (RegExp(
          r'不要|无需|勿|do not|don.t',
          caseSensitive: false,
        ).hasMatch(prefix))
          continue;
        matches.add((match.start, entry.key));
      }
    }
    matches.sort((a, b) => a.$1.compareTo(b.$1));
    final actions = <CookingAction>[];
    for (final match in matches) {
      if (actions.isEmpty || actions.last != match.$2) actions.add(match.$2);
    }
    return actions.isEmpty ? [CookingAction.prepare] : actions;
  }

  static CookingAction detect(String instruction) =>
      detectAll(instruction).first;

  static String label(CookingAction action) => switch (action) {
    CookingAction.crackEgg => 'Crack and add the egg',
    CookingAction.season => 'Add seasoning',
    CookingAction.fry => 'Cook and change colour',
    CookingAction.chop => 'Chop the ingredient',
    CookingAction.mix => 'Stir and combine',
    CookingAction.pour => 'Pour the ingredient',
    CookingAction.boil => 'Boil or simmer',
    CookingAction.bake => 'Bake or roast',
    CookingAction.steam => 'Steam',
    CookingAction.wash => 'Wash or rinse',
    CookingAction.serve => 'Plate and serve',
    CookingAction.prepare => 'Prepare this step',
  };
}

class CookingActionPainter extends CustomPainter {
  const CookingActionPainter({
    required this.progress,
    required this.action,
    required this.instruction,
    this.ingredientName,
    this.ingredientQuantity,
    this.ingredientUnit,
    this.timerSeconds,
  });

  final double progress;
  final CookingAction action;
  final String instruction;
  final String? ingredientName;
  final double? ingredientQuantity;
  final String? ingredientUnit;
  final int? timerSeconds;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    _paintStepHeader(canvas, size);
    switch (action) {
      case CookingAction.crackEgg:
        _paintCrackEgg(canvas, size, center);
        break;
      case CookingAction.season:
        _paintSeason(canvas, size, center);
        _paintAroma(canvas, center);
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

  Paint _paint(
    Color color, {
    PaintingStyle style = PaintingStyle.fill,
    double width = 4,
  }) => Paint()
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
    final panCenter = Offset(center.dx, center.dy + 35);
    final flipping = RegExp(r'flip|toss|翻面|翻炒', caseSensitive: false).hasMatch(instruction);
    final flip = flipping ? math.sin(progress * math.pi) : 0.0;
    final shake = flipping ? math.sin(progress * math.pi * 6) * 5 : math.sin(progress * math.pi * 4) * 8;
    canvas.drawOval(
      Rect.fromCenter(center: Offset(panCenter.dx + shake, panCenter.dy), width: 205, height: 105),
      _paint(const Color(0xFF424242)),
    );
    canvas.drawLine(
      Offset(center.dx + 88 + shake, center.dy + 35),
      Offset(center.dx + 155 + shake, center.dy - 8),
      _paint(const Color(0xFF424242), width: 18),
    );
    final foodCenter = Offset(
      panCenter.dx + shake,
      panCenter.dy - flip * 75,
    );
    canvas.save();
    canvas.translate(foodCenter.dx, foodCenter.dy);
    if (flipping) {
      canvas.rotate(flip * math.pi * 1.5);
    }
    canvas.translate(-foodCenter.dx, -foodCenter.dy);
    _paintRecognizableIngredient(
      canvas,
      foodCenter,
      size: 100,
      cooked: Curves.easeInOut.transform(progress),
    );
    canvas.restore();
    _paintAroma(canvas, Offset(panCenter.dx + shake, panCenter.dy));
    _paintText(canvas, 'RAW  →  COOKED', Offset(center.dx, center.dy + 115), fontSize: 12, weight: FontWeight.w800);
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
    _paintCutPieces(canvas, Offset(center.dx, center.dy + 42), Curves.easeInOut.transform(progress));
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
    final knifeY =
        center.dy - 40 + (math.sin(progress * math.pi * 4).abs() * 70);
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
    _paintCutPieces(canvas, Offset(center.dx, center.dy + 55), .35);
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
    _paintRecognizableIngredient(canvas, Offset(center.dx + 55, center.dy - 62), size: 48, cooked: 0);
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
    final pourColor = _rawColor((ingredientName ?? '').toLowerCase());
    canvas.drawLine(
      Offset(center.dx + 10, center.dy - 40),
      Offset(center.dx + 10, center.dy - 40 + streamHeight),
      _paint(pourColor, width: 7),
    );
    for (var i = 0; i < 4; i++) {
      final t = (progress + i * .18) % 1;
      canvas.drawCircle(
        Offset(center.dx + 10 + math.sin(i * 2) * 8, center.dy - 40 + t * streamHeight),
        3.5,
        _paint(pourColor),
      );
    }
  }

  void _paintBoil(Canvas canvas, Size size, Offset center) {
    final pot = Rect.fromCenter(center: Offset(center.dx, center.dy + 35), width: 200, height: 115);
    canvas.drawRRect(
      RRect.fromRectAndRadius(pot, const Radius.circular(18)),
      _paint(const Color(0xFF607D8B)),
    );
    canvas.drawLine(
      Offset(center.dx - 110, center.dy - 8),
      Offset(center.dx + 110, center.dy - 8),
      _paint(const Color(0xFF455A64), width: 12),
    );
    _paintRecognizableIngredient(
      canvas,
      Offset(center.dx, center.dy + 35),
      size: 90,
      cooked: Curves.easeInOut.transform(progress),
    );
    for (var i = 0; i < 8; i++) {
      final t = (progress + i / 8) % 1;
      canvas.drawCircle(
        Offset(center.dx - 70 + i * 20, center.dy + 58 - t * 80),
        5 + 4 * (1 - t),
        _paint(const Color(0xFFBBDEFB), style: PaintingStyle.stroke, width: 3),
      );
    }
    _paintAroma(canvas, center, strong: true);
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
      _paint(
        Color.lerp(const Color(0xFFFFCC80), const Color(0xFFFF8A65), glow)!,
      ),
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

  void _paintStepHeader(Canvas canvas, Size size) {
    final name = (ingredientName ?? 'Ingredient').trim();
    final q = ingredientQuantity;
    final amount = q == null || q == 0 ? '' : q.toString().replaceFirst(RegExp(r'\\.0$'), '') + ' ' + (ingredientUnit ?? '');
    final label = amount.trim().isEmpty ? name : name + '  •  ' + amount.trim();
    _paintText(canvas, label, Offset(size.width / 2, 22), fontSize: 15, weight: FontWeight.w900);
    if (timerSeconds != null) {
      final mins = timerSeconds! ~/ 60;
      final secs = timerSeconds!.remainder(60);
      final time = mins > 0 ? mins.toString() + 'm ' + secs.toString() : secs.toString() + 's';
      _paintText(canvas, 'Cooking time: ' + time, Offset(size.width / 2, 45), fontSize: 11, weight: FontWeight.w700);
    }
  }

  void _paintText(Canvas canvas, String text, Offset center, {double fontSize = 12, FontWeight weight = FontWeight.w600}) {
    final painter = TextPainter(text: TextSpan(text: text, style: TextStyle(color: const Color(0xFF3E2723), fontSize: fontSize, fontWeight: weight)), textDirection: TextDirection.ltr)..layout(maxWidth: 280);
    painter.paint(canvas, Offset(center.dx - painter.width / 2, center.dy - painter.height / 2));
  }

  Color _rawColor(String name) {
    final n = name.toLowerCase();
    if (n.contains('tomato')) return const Color(0xFFF28B82);
    if (n.contains('carrot')) return const Color(0xFFFFB74D);
    if (n.contains('broccoli') || n.contains('bok choy')) return const Color(0xFF81C784);
    if (n.contains('onion')) return const Color(0xFFF5E0C3);
    if (n.contains('beef') || n.contains('pork') || n.contains('chicken')) return const Color(0xFFE58B8B);
    if (n.contains('fish')) return const Color(0xFFFFCCBC);
    if (n.contains('egg')) return const Color(0xFFFFF8E1);
    if (n.contains('garlic')) return const Color(0xFFF5F5DC);
    if (n.contains('potato')) return const Color(0xFFD7A86E);
    if (n.contains('pepper') || n.contains('chili')) return const Color(0xFFE53935);
    if (n.contains('rice')) return const Color(0xFFFFF8E1);
    return const Color(0xFFF3A6A6);
  }

  Color _cookedColor(String name) {
    final n = name.toLowerCase();
    if (n.contains('tomato')) return const Color(0xFFC62828);
    if (n.contains('carrot')) return const Color(0xFFE65100);
    if (n.contains('broccoli') || n.contains('bok choy')) return const Color(0xFF2E7D32);
    if (n.contains('onion')) return const Color(0xFFD6A85F);
    if (n.contains('egg')) return const Color(0xFFFFB300);
    if (n.contains('rice')) return const Color(0xFFFFF3C4);
    return const Color(0xFFB56B3A);
  }

  void _paintRecognizableIngredient(Canvas canvas, Offset center, {required double size, required double cooked}) {
    final name = (ingredientName ?? '').toLowerCase();
    final color = Color.lerp(_rawColor(name), _cookedColor(name), cooked)!;
    if (name.contains('egg')) {
      canvas.drawOval(Rect.fromCenter(center: center, width: size * .62, height: size * .78), _paint(Colors.white));
      canvas.drawCircle(center, size * .18, _paint(color));
    } else if (name.contains('tomato')) {
      canvas.drawCircle(center, size * .58, _paint(color));
      canvas.drawLine(Offset(center.dx, center.dy - size * .45), Offset(center.dx, center.dy - size * .62), _paint(const Color(0xFF388E3C), width: 7));
    } else if (name.contains('carrot')) {
      final path = Path()..moveTo(center.dx, center.dy-size*.58)..lineTo(center.dx-size*.35, center.dy+size*.5)..lineTo(center.dx+size*.35, center.dy+size*.5)..close();
      canvas.drawPath(path, _paint(color));
      canvas.drawLine(Offset(center.dx, center.dy-size*.58), Offset(center.dx-10, center.dy-size*.75), _paint(const Color(0xFF43A047), width: 6));
      canvas.drawLine(Offset(center.dx, center.dy-size*.58), Offset(center.dx+10, center.dy-size*.76), _paint(const Color(0xFF43A047), width: 6));
    } else if (name.contains('broccoli') || name.contains('bok choy')) {
      canvas.drawCircle(Offset(center.dx-size*.2, center.dy-size*.15), size*.28, _paint(color));
      canvas.drawCircle(Offset(center.dx+size*.2, center.dy-size*.15), size*.28, _paint(color));
      canvas.drawCircle(Offset(center.dx, center.dy-size*.32), size*.3, _paint(color));
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(center.dx, center.dy+size*.25), width:size*.28,height:size*.5), const Radius.circular(8)), _paint(const Color(0xFF7CB342)));
    } else if (name.contains('chicken') || name.contains('beef') || name.contains('pork') || name.contains('fish')) {
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center:center,width:size*.9,height:size*.55), const Radius.circular(18)), _paint(color));
      canvas.drawLine(Offset(center.dx-size*.25,center.dy), Offset(center.dx+size*.25,center.dy), _paint(Color.lerp(color, Colors.black, .15)!, width:3));
    } else if (name.contains('garlic')) {
      canvas.drawCircle(center, size*.45, _paint(color));
      canvas.drawLine(Offset(center.dx,center.dy-size*.4),Offset(center.dx,center.dy-size*.62),_paint(const Color(0xFF689F38),width:5));
    } else if (name.contains('potato')) {
      canvas.drawOval(Rect.fromCenter(center:center,width:size*.85,height:size*.65),_paint(color));
    } else if (name.contains('rice')) {
      for (var i=0;i<12;i++) { final dx=(i%4-1.5)*18.0, dy=(i~/4-1)*16.0; canvas.drawOval(Rect.fromCenter(center:Offset(center.dx+dx,center.dy+dy),width:22,height:12),_paint(const Color(0xFFFFF8E1))); }
    } else {
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center:center,width:size*.8,height:size*.55),const Radius.circular(16)),_paint(color));
    }
    _paintText(canvas, name.isEmpty ? 'Ingredient' : name, Offset(center.dx, center.dy + size*.72), fontSize: 11, weight: FontWeight.w800);
  }

  void _paintAroma(Canvas canvas, Offset center, {bool strong = false}) {
    for (var i = 0; i < (strong ? 4 : 3); i++) {
      final x = center.dx - 42 + i * 28;
      final path = Path()..moveTo(x, center.dy - 28)..cubicTo(x - 12, center.dy - 55, x + 12, center.dy - 70, x, center.dy - 100);
      canvas.drawPath(path, _paint(const Color(0xFFB0BEC5), style: PaintingStyle.stroke, width: strong ? 5 : 4));
    }
    _paintText(canvas, 'Aroma', Offset(center.dx + 78, center.dy - 82), fontSize: 10, weight: FontWeight.w700);
  }

  void _paintCutPieces(Canvas canvas, Offset center, double cooked) {
    final name = (ingredientName ?? '').toLowerCase();
    final color = Color.lerp(_rawColor(name), _cookedColor(name), cooked)!;
    for (var i = 0; i < 6; i++) {
      final x = center.dx - 65 + (i % 3) * 50;
      final y = center.dy + (i ~/ 3) * 30;
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(x, y), width: 35, height: 26), const Radius.circular(7)), _paint(color));
    }
  }

  @override
  bool shouldRepaint(covariant CookingActionPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.action != action ||
      oldDelegate.instruction != instruction ||
      oldDelegate.ingredientName != ingredientName ||
      oldDelegate.ingredientQuantity != ingredientQuantity ||
      oldDelegate.ingredientUnit != ingredientUnit ||
      oldDelegate.timerSeconds != timerSeconds;
}

extension on Canvas {
  void rotateAt(double x, double y, double radians) {
    translate(x, y);
    rotate(radians);
    translate(-x, -y);
  }
}
