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
      backgroundColor: AppColors.cream,
      appBar: AppBar(
        title: Text(widget.recipe.title),
        backgroundColor: AppColors.cream,
        surfaceTintColor: Colors.transparent,
      ),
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
                    builder: (context, _) => SizedBox(
                      height: 320,
                      width: double.infinity,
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
    // Cooking illustrations use a pure-white cut-out background. The scene is
    // drawn as a warm, hand-inked picture-book vignette rather than a framed UI
    // card, so it can later be replaced by transparent/white illustration assets.
    canvas.drawRect(Offset.zero & size, Paint()..color = Colors.white);
    _paintPaperGrain(canvas, size);
    _paintIsometricBoard(canvas, size);

    final center = Offset(size.width * .5, size.height * .49);
    _paintRecognisableIngredient(canvas, size, center);

    switch (action) {
      case CookingAction.crackEgg:
        _paintEggAction(canvas, size, center);
      case CookingAction.chop:
        _paintKnifeAction(canvas, size, center);
      case CookingAction.pour:
        _paintPourAction(canvas, size, center);
      case CookingAction.fry:
      case CookingAction.boil:
      case CookingAction.steam:
        _paintHeatAction(canvas, size, center);
      case CookingAction.mix:
        _paintStirAction(canvas, size, center);
      case CookingAction.season:
        _paintSeasonAction(canvas, size, center);
      case CookingAction.bake:
      case CookingAction.wash:
      case CookingAction.serve:
      case CookingAction.prepare:
        _paintGentleActionAccent(canvas, size, center);
    }
  }

  Paint _ink({Color color = const Color(0xFF28231F), double width = 4,
    PaintingStyle style = PaintingStyle.stroke}) => Paint()
      ..color = color
      ..style = style
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

  void _paintPaperGrain(Canvas canvas, Size size) {
    // Fixed, sparse flecks create a subtle paper-print texture without turning
    // the pure-white background into a cream panel.
    final fleck = Paint()..color = const Color(0xFFE9E2D9).withValues(alpha: .72);
    for (var i = 0; i < 34; i++) {
      final x = ((i * 47 + 19) % 997) / 997 * size.width;
      final y = ((i * 71 + 13) % 991) / 991 * size.height;
      canvas.drawCircle(Offset(x, y), i % 4 == 0 ? 1.05 : .55, fleck);
    }
  }

  void _paintIsometricBoard(Canvas canvas, Size size) {
    final cx = size.width * .5;
    final cy = size.height * .60;
    final board = Path()
      ..moveTo(cx - size.width * .36, cy - size.height * .08)
      ..lineTo(cx + size.width * .18, cy - size.height * .22)
      ..lineTo(cx + size.width * .39, cy + size.height * .02)
      ..lineTo(cx - size.width * .16, cy + size.height * .19)
      ..close();
    final shadow = Path()
      ..addPath(board, const Offset(3, 5));
    canvas.drawPath(shadow, _ink(color: const Color(0xFFE4D8C9), width: 1,
      style: PaintingStyle.fill));
    canvas.drawPath(board, _ink(color: const Color(0xFFD8B88C), width: 1,
      style: PaintingStyle.fill));
    canvas.drawPath(board, _ink(width: 4));
    final grain = _ink(color: const Color(0xFFB38A5F), width: 1.5);
    canvas.drawLine(Offset(cx - size.width * .24, cy + size.height * .005),
        Offset(cx + size.width * .10, cy - size.height * .105), grain);
    canvas.drawLine(Offset(cx - size.width * .18, cy + size.height * .055),
        Offset(cx + size.width * .15, cy - size.height * .045), grain);
  }

  void _paintRecognisableIngredient(Canvas canvas, Size size, Offset c) {
    final name = (ingredientName ?? instruction).toLowerCase();
    final scale = math.min(size.width / 320, size.height / 300).clamp(.72, 1.2).toDouble();
    canvas.save();
    canvas.translate(c.dx, c.dy - size.height * .055);
    canvas.scale(scale);
    if (name.contains('carrot')) {
      _paintCarrot(canvas);
    } else if (name.contains('tomato')) {
      _paintTomato(canvas);
    } else if (name.contains('onion')) {
      _paintOnion(canvas);
    } else if (name.contains('egg')) {
      _paintEgg(canvas);
    } else if (name.contains('tofu')) {
      _paintTofu(canvas);
    } else if (name.contains('cabbage') || name.contains('spinach') ||
        name.contains('lettuce') || name.contains('bok choy') ||
        name.contains('vegetable') || name.contains('green')) {
      _paintLeafyGreens(canvas);
    } else if (name.contains('chicken') || name.contains('beef') ||
        name.contains('pork') || name.contains('fish') || name.contains('meat')) {
      _paintProtein(canvas);
    } else {
      _paintTomato(canvas);
      canvas.save();
      canvas.translate(70, 34);
      canvas.scale(.62);
      _paintCarrot(canvas);
      canvas.restore();
    }
    canvas.restore();
  }

  void _paintTomato(Canvas canvas) {
    final fill = _ink(color: const Color(0xFFD94D3F), style: PaintingStyle.fill);
    final outline = _ink(width: 5);
    final tomato = Path()
      ..moveTo(-45, -5)
      ..cubicTo(-48, -38, -20, -53, 0, -42)
      ..cubicTo(26, -54, 49, -30, 45, -4)
      ..cubicTo(51, 23, 26, 43, 3, 39)
      ..cubicTo(-24, 46, -48, 24, -45, -5)
      ..close();
    canvas.drawPath(tomato.shift(const Offset(2, 4)), _ink(color: const Color(0xFFB9A28D), width: 1, style: PaintingStyle.fill));
    canvas.drawPath(tomato, fill);
    canvas.drawPath(tomato, outline);
    final leaf = Path()
      ..moveTo(0, -37)..lineTo(-22, -51)..lineTo(-10, -30)
      ..lineTo(0, -43)..lineTo(12, -54)..lineTo(10, -31)
      ..lineTo(28, -39)..lineTo(12, -23)..close();
    canvas.drawPath(leaf, _ink(color: const Color(0xFF62834D), width: 2, style: PaintingStyle.fill));
    canvas.drawPath(leaf, _ink(width: 3));
    canvas.drawLine(const Offset(0, -39), const Offset(0, -25), _ink(width: 2));
    canvas.drawArc(const Rect.fromLTWH(-30, -18, 19, 27), 3.7, 1.4, false,
        _ink(color: const Color(0xFFFFA18A), width: 3));
  }

  void _paintCarrot(Canvas canvas) {
    final body = Path()
      ..moveTo(-27, -40)..quadraticBezierTo(0, -25, 25, -39)
      ..quadraticBezierTo(18, 7, 1, 48)
      ..quadraticBezierTo(-7, 56, -10, 43)
      ..quadraticBezierTo(-31, -1, -27, -40)..close();
    canvas.save();
    canvas.rotate(-.22);
    canvas.drawPath(body, _ink(color: const Color(0xFFE98938), style: PaintingStyle.fill));
    canvas.drawPath(body, _ink(width: 5));
    final lines = _ink(color: const Color(0xFFB95C2B), width: 2.5);
    canvas.drawLine(const Offset(-20, -16), const Offset(-5, -11), lines);
    canvas.drawLine(const Offset(-15, 3), const Offset(0, 8), lines);
    canvas.drawLine(const Offset(-8, 22), const Offset(2, 25), lines);
    final leaves = Path()
      ..moveTo(-5, -34)..quadraticBezierTo(-24, -61, -36, -60)
      ..quadraticBezierTo(-28, -39, -5, -29)
      ..moveTo(0, -34)..quadraticBezierTo(2, -65, 18, -67)
      ..quadraticBezierTo(19, -46, 4, -28)
      ..moveTo(2, -32)..quadraticBezierTo(23, -54, 37, -47)
      ..quadraticBezierTo(22, -30, 2, -27)..close();
    canvas.drawPath(leaves, _ink(color: const Color(0xFF6E8A4F), width: 3, style: PaintingStyle.fill));
    canvas.drawPath(leaves, _ink(width: 3));
    canvas.restore();
  }

  void _paintOnion(Canvas canvas) {
    final bulb = Path()
      ..moveTo(0, -48)..cubicTo(-8, -34, -36, -24, -35, 2)
      ..cubicTo(-34, 30, -15, 43, 0, 44)
      ..cubicTo(19, 39, 36, 23, 35, 0)
      ..cubicTo(35, -22, 9, -34, 0, -48)..close();
    canvas.drawPath(bulb, _ink(color: const Color(0xFFDDB7B4), style: PaintingStyle.fill));
    canvas.drawPath(bulb, _ink(width: 5));
    canvas.drawArc(const Rect.fromLTWH(-24, -29, 48, 62), 3.7, 2.9, false,
        _ink(color: const Color(0xFFB87C85), width: 3));
    canvas.drawLine(const Offset(0, -47), const Offset(0, -31),
        _ink(color: const Color(0xFF9B7551), width: 4));
  }

  void _paintEgg(Canvas canvas) {
    final egg = Path()
      ..moveTo(0, -49)..cubicTo(-21, -37, -34, -7, -27, 17)
      ..cubicTo(-20, 44, 20, 44, 28, 17)
      ..cubicTo(35, -8, 18, -39, 0, -49)..close();
    canvas.drawPath(egg, _ink(color: const Color(0xFFFFF0CF), style: PaintingStyle.fill));
    canvas.drawPath(egg, _ink(width: 5));
    canvas.drawCircle(const Offset(3, 8), 12,
        _ink(color: const Color(0xFFE6A13A), style: PaintingStyle.fill));
    canvas.drawCircle(const Offset(3, 8), 12, _ink(width: 3));
  }

  void _paintTofu(Canvas canvas) {
    final block = Path()
      ..moveTo(-40, -18)..lineTo(2, -34)..lineTo(40, -18)
      ..lineTo(-2, 0)..close();
    final front = Path()
      ..moveTo(-40, -18)..lineTo(-2, 0)..lineTo(-2, 34)..lineTo(-40, 15)..close();
    final side = Path()
      ..moveTo(-2, 0)..lineTo(40, -18)..lineTo(40, 15)..lineTo(-2, 34)..close();
    canvas.drawPath(front, _ink(color: const Color(0xFFE8D7AE), style: PaintingStyle.fill));
    canvas.drawPath(side, _ink(color: const Color(0xFFD7C18E), style: PaintingStyle.fill));
    canvas.drawPath(block, _ink(color: const Color(0xFFFFF4D8), style: PaintingStyle.fill));
    canvas.drawPath(front, _ink(width: 4));
    canvas.drawPath(side, _ink(width: 4));
    canvas.drawPath(block, _ink(width: 4));
  }

  void _paintLeafyGreens(Canvas canvas) {
    final leaves = Path()
      ..moveTo(0, 35)..cubicTo(-38, 15, -52, -10, -36, -39)
      ..cubicTo(-12, -38, -3, -20, 0, -4)
      ..cubicTo(8, -43, 33, -47, 45, -28)
      ..cubicTo(47, -3, 23, 19, 0, 35)..close();
    canvas.drawPath(leaves, _ink(color: const Color(0xFF8CA66A), style: PaintingStyle.fill));
    canvas.drawPath(leaves, _ink(width: 5));
    canvas.drawLine(const Offset(0, 31), const Offset(-18, -23), _ink(width: 3));
    canvas.drawLine(const Offset(1, 27), const Offset(28, -30), _ink(width: 3));
  }

  void _paintProtein(Canvas canvas) {
    final meat = Path()
      ..moveTo(-42, -12)..cubicTo(-34, -36, -8, -42, 5, -29)
      ..cubicTo(27, -39, 46, -20, 39, 3)
      ..cubicTo(45, 24, 17, 39, -3, 30)
      ..cubicTo(-26, 40, -46, 14, -42, -12)..close();
    canvas.drawPath(meat, _ink(color: const Color(0xFFC97E68), style: PaintingStyle.fill));
    canvas.drawPath(meat, _ink(width: 5));
    canvas.drawOval(const Rect.fromLTWH(-15, -12, 19, 13),
        _ink(color: const Color(0xFFF0D2A7), width: 3));
    canvas.drawOval(const Rect.fromLTWH(10, 5, 14, 10),
        _ink(color: const Color(0xFFF0D2A7), width: 3));
  }

  void _paintKnifeAction(Canvas canvas, Size size, Offset c) {
    final blade = Path()
      ..moveTo(c.dx + size.width * .10, c.dy - size.height * .28)
      ..lineTo(c.dx + size.width * .30, c.dy - size.height * .02)
      ..lineTo(c.dx + size.width * .25, c.dy + size.height * .015)
      ..lineTo(c.dx + size.width * .07, c.dy - size.height * .22)..close();
    canvas.drawPath(blade, _ink(color: const Color(0xFFD9D9D5), width: 1, style: PaintingStyle.fill));
    canvas.drawPath(blade, _ink(width: 3.5));
    canvas.drawLine(Offset(c.dx + size.width * .10, c.dy - size.height * .23),
        Offset(c.dx + size.width * .02, c.dy - size.height * .31),
        _ink(color: const Color(0xFF8D503B), width: 10));
    canvas.drawLine(Offset(c.dx + size.width * .10, c.dy - size.height * .23),
        Offset(c.dx + size.width * .02, c.dy - size.height * .31), _ink(width: 3));
    for (var i = 0; i < 3; i++) {
      canvas.drawLine(Offset(c.dx - size.width * .18 + i * 8, c.dy + size.height * .02),
          Offset(c.dx - size.width * .16 + i * 8, c.dy + size.height * .055),
          _ink(color: const Color(0xFFC94735), width: 2.5));
    }
  }

  void _paintEggAction(Canvas canvas, Size size, Offset c) {
    canvas.drawArc(Rect.fromCenter(center: Offset(c.dx - size.width * .20, c.dy - size.height * .13),
      width: size.width * .22, height: size.height * .18), math.pi, math.pi, false,
      _ink(color: const Color(0xFF9D785D), width: 4));
    canvas.drawCircle(Offset(c.dx - size.width * .20, c.dy - size.height * .08),
      4, _ink(color: const Color(0xFFE6A13A), style: PaintingStyle.fill));
    canvas.drawCircle(Offset(c.dx + size.width * .20, c.dy - size.height * .16),
      3, _ink(color: const Color(0xFFE6A13A), style: PaintingStyle.fill));
  }

  void _paintPourAction(Canvas canvas, Size size, Offset c) {
    final stream = _ink(color: const Color(0xFF6B9BB5), width: 4);
    for (var i = 0; i < 3; i++) {
      final x = c.dx + size.width * (.08 + i * .035);
      canvas.drawLine(Offset(x, c.dy - size.height * .23),
          Offset(x - 3, c.dy - size.height * .12), stream);
    }
  }

  void _paintHeatAction(Canvas canvas, Size size, Offset c) {
    final steam = _ink(color: const Color(0xFFB8A69A), width: 3);
    for (var i = 0; i < 3; i++) {
      final x = c.dx - size.width * .13 + i * size.width * .13;
      final path = Path()
        ..moveTo(x, c.dy - size.height * .22)
        ..cubicTo(x - 8, c.dy - size.height * .28, x + 8, c.dy - size.height * .32,
          x, c.dy - size.height * .37);
      canvas.drawPath(path, steam);
    }
    canvas.drawArc(Rect.fromCenter(center: Offset(c.dx + size.width * .25, c.dy + size.height * .03),
      width: 24, height: 15), math.pi, math.pi, false,
      _ink(color: const Color(0xFFE6A13A), width: 3));
  }

  void _paintStirAction(Canvas canvas, Size size, Offset c) {
    final spoon = Path()
      ..moveTo(c.dx + size.width * .15, c.dy - size.height * .23)
      ..lineTo(c.dx + size.width * .02, c.dy + size.height * .02);
    canvas.drawPath(spoon, _ink(color: const Color(0xFF9A6C49), width: 7));
    canvas.drawPath(spoon, _ink(width: 3));
    canvas.drawArc(Rect.fromCenter(center: Offset(c.dx, c.dy + size.height * .01),
      width: size.width * .27, height: size.height * .12), .15, 2.5, false,
      _ink(color: const Color(0xFFC94735), width: 3));
  }

  void _paintSeasonAction(Canvas canvas, Size size, Offset c) {
    final spice = _ink(color: const Color(0xFFB98A4D), width: 3, style: PaintingStyle.fill);
    for (var i = 0; i < 9; i++) {
      final x = c.dx + (i - 4) * 8.0;
      final y = c.dy - size.height * .18 + (i % 3) * 6.0;
      canvas.drawCircle(Offset(x, y), i % 2 == 0 ? 2.2 : 1.4, spice);
    }
  }

  void _paintGentleActionAccent(Canvas canvas, Size size, Offset c) {
    final accent = _ink(color: const Color(0xFF6E8A4F), width: 3);
    canvas.drawLine(Offset(c.dx + size.width * .24, c.dy - size.height * .18),
      Offset(c.dx + size.width * .29, c.dy - size.height * .22), accent);
    canvas.drawLine(Offset(c.dx + size.width * .27, c.dy - size.height * .14),
      Offset(c.dx + size.width * .33, c.dy - size.height * .14), accent);
  }

  Paint _paint(
    Color color, {
    PaintingStyle style = PaintingStyle.fill,
    double width = 4,
  }) =>
      Paint()
        ..color = color
        ..style = style
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;

  void _paintGameBoard(Canvas canvas, Size size) {
    // Warm paper-like canvas inspired by hand-drawn cooking illustrations.
    canvas.drawRect(
      Offset.zero & size,
      _paint(const Color(0xFFFFFBF3)),
    );

    final outline = _paint(
      const Color(0xFF382A24),
      style: PaintingStyle.stroke,
      width: 1.6,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(5, 5, size.width - 10, size.height - 10),
        const Radius.circular(18),
      ),
      outline,
    );

    // Small hand-drawn accent strokes keep the scene lively without animation.
    final accent = _paint(
      const Color(0xFF382A24),
      style: PaintingStyle.stroke,
      width: 2.6,
    );
    final marks = <List<Offset>>[
      [Offset(size.width * .12, size.height * .19), Offset(size.width * .09, size.height * .15)],
      [Offset(size.width * .16, size.height * .13), Offset(size.width * .15, size.height * .08)],
      [Offset(size.width * .84, size.height * .18), Offset(size.width * .88, size.height * .14)],
      [Offset(size.width * .88, size.height * .23), Offset(size.width * .93, size.height * .23)],
    ];
    for (final mark in marks) {
      canvas.drawLine(mark[0], mark[1], accent);
    }

    // A few soft paper flecks, deliberately sparse so the cooking action stays
    // the focus and the illustration does not look like a game interface.
    final fleck = _paint(const Color(0xFFEBD9C4));
    for (final point in <Offset>[
      Offset(size.width * .22, size.height * .12),
      Offset(size.width * .76, size.height * .11),
      Offset(size.width * .9, size.height * .72),
      Offset(size.width * .12, size.height * .75),
    ]) {
      canvas.drawCircle(point, 1.8, fleck);
    }
  }

  void _paintActionBadge(Canvas canvas, Size size) {
    final label = CookingActionDetector.label(action).replaceFirst(
      'Animated action: ',
      '',
    );
    final painter = TextPainter(
      text: TextSpan(
        text: label,
        style: const TextStyle(
          color: Color(0xFF6D4936),
          fontSize: 12,
          fontWeight: FontWeight.w800,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: size.width - 50);

    final width = painter.width + 24;
    final rect = RRect.fromRectAndRadius(
      Rect.fromLTWH(
        (size.width - width) / 2,
        size.height - 38,
        width,
        26,
      ),
      const Radius.circular(13),
    );
    canvas.drawRRect(
      rect.shift(const Offset(2, 3)),
      _paint(AppColors.peach),
    );
    canvas.drawRRect(rect, _paint(const Color(0xFFFFF0E3)));
    canvas.drawRRect(
      rect,
      _paint(AppColors.ink, style: PaintingStyle.stroke, width: 1.8),
    );
    painter.paint(
      canvas,
      Offset((size.width - painter.width) / 2, size.height - 33),
    );
  }

  void _bowl(Canvas canvas, Offset center, {double width = 150}) {
    final rect = Rect.fromCenter(
      center: Offset(center.dx, center.dy + 52),
      width: width,
      height: 74,
    );
    canvas.drawArc(
      rect,
      0,
      math.pi,
      false,
      _paint(AppColors.primary, style: PaintingStyle.stroke, width: 8),
    );
    canvas.drawLine(
      Offset(center.dx - width / 2, center.dy + 52),
      Offset(center.dx + width / 2, center.dy + 52),
      _paint(AppColors.ink, width: 5),
    );
  }

  void _dashedLine(
    Canvas canvas,
    Offset a,
    Offset b, {
    Color color = AppColors.primary,
    double width = 3,
    double dash = 8,
    double gap = 6,
  }) {
    final delta = b - a;
    final length = delta.distance;
    if (length <= 0) return;
    final direction = delta / length;
    for (double d = 0; d < length; d += dash + gap) {
      final end = math.min(d + dash, length).toDouble();
      canvas.drawLine(
        a + direction * d,
        a + direction * end,
        _paint(color, style: PaintingStyle.stroke, width: width),
      );
    }
  }

  void _arrow(
    Canvas canvas,
    Offset from,
    Offset to, {
    Color color = const Color(0xFFE59B43),
    double width = 4,
  }) {
    canvas.drawLine(
      from,
      to,
      _paint(color, style: PaintingStyle.stroke, width: width),
    );
    final direction = to - from;
    final length = direction.distance;
    if (length < 1) return;
    final unit = direction / length;
    final side = Offset(-unit.dy, unit.dx);
    final p1 = to - unit * 12 + side * 7;
    final p2 = to - unit * 12 - side * 7;
    final path = Path()
      ..moveTo(to.dx, to.dy)
      ..lineTo(p1.dx, p1.dy)
      ..moveTo(to.dx, to.dy)
      ..lineTo(p2.dx, p2.dy);
    canvas.drawPath(
      path,
      _paint(color, style: PaintingStyle.stroke, width: width),
    );
  }

  void _paintCrackEgg(Canvas canvas, Size size, Offset center) {
    _bowl(canvas, center, width: 165);
    final split = math.sin(progress * math.pi).abs() * 24;
    final eggY = center.dy - 82 + progress * 20;

    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(center.dx - split, eggY),
        width: 42,
        height: 55,
      ),
      _paint(Colors.white),
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(center.dx + split, eggY),
        width: 42,
        height: 55,
      ),
      _paint(Colors.white),
    );

    final drop = Curves.easeIn.transform(progress);
    canvas.drawCircle(
      Offset(center.dx, center.dy - 48 + drop * 96),
      16,
      _paint(const Color(0xFFFFB300)),
    );

    _dashedLine(
      canvas,
      Offset(center.dx, center.dy - 112),
      Offset(center.dx, center.dy - 12),
    );
    _arrow(
      canvas,
      Offset(center.dx + 56, center.dy - 86),
      Offset(center.dx + 18, center.dy - 56),
    );
  }

  void _paintSeason(Canvas canvas, Size size, Offset center) {
    _bowl(canvas, center, width: 175);
    final shake = math.sin(progress * math.pi * 8) * 10;
    final shakerCenter = Offset(center.dx + shake, center.dy - 74);

    canvas.save();
    canvas.rotateAt(shakerCenter.dx, shakerCenter.dy, -0.35);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: shakerCenter, width: 58, height: 78),
        const Radius.circular(12),
      ),
      _paint(const Color(0xFFD98255)),
    );
    canvas.drawCircle(
      Offset(shakerCenter.dx, shakerCenter.dy - 45),
      13,
      _paint(const Color(0xFF8D6E63)),
    );
    canvas.restore();

    for (var i = 0; i < 10; i++) {
      final t = (progress + i / 10) % 1;
      canvas.drawCircle(
        Offset(
          center.dx + math.sin(i * 1.7) * 16,
          center.dy - 36 + t * 72,
        ),
        2.8,
        _paint(const Color(0xFF7A4B31)),
      );
    }

    _dashedLine(
      canvas,
      Offset(center.dx - 2, center.dy - 105),
      Offset(center.dx, center.dy - 18),
    );
  }

  void _paintFry(Canvas canvas, Size size, Offset center) {
    final panCenter = Offset(center.dx - 18, center.dy + 38);
    final flipping = RegExp(
      r'flip|toss|翻面|翻炒',
      caseSensitive: false,
    ).hasMatch(instruction);
    final flip = flipping ? math.sin(progress * math.pi) : 0.0;
    final shake = math.sin(progress * math.pi * 4) * 7;

    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(panCenter.dx + shake, panCenter.dy),
        width: 205,
        height: 92,
      ),
      _paint(const Color(0xFF414141)),
    );
    canvas.drawLine(
      Offset(panCenter.dx + 88 + shake, panCenter.dy),
      Offset(panCenter.dx + 168 + shake, panCenter.dy - 38),
      _paint(const Color(0xFF4A4A4A), width: 18),
    );

    final foodCenter = Offset(
      panCenter.dx + shake,
      panCenter.dy - flip * 78,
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
      size: 98,
      cooked: Curves.easeInOut.transform(progress),
    );
    canvas.restore();

    _paintAroma(canvas, Offset(panCenter.dx + shake, panCenter.dy));
    if (flipping) {
      _arrow(
        canvas,
        Offset(panCenter.dx - 72, panCenter.dy - 45),
        Offset(panCenter.dx + 45, panCenter.dy - 105),
      );
    } else {
      _dashedLine(
        canvas,
        Offset(panCenter.dx - 82, panCenter.dy - 66),
        Offset(panCenter.dx + 62, panCenter.dy - 66),
      );
    }
  }

  void _paintChop(Canvas canvas, Size size, Offset center) {
    // Wooden chopping board with a double hand-inked edge and visible grain.
    final boardCenter = Offset(center.dx, center.dy + 54);
    final board = RRect.fromRectAndRadius(
      Rect.fromCenter(center: boardCenter, width: 238, height: 112),
      const Radius.circular(18),
    );
    canvas.drawRRect(board, _paint(const Color(0xFFD4A16A)));
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: boardCenter, width: 218, height: 92),
        const Radius.circular(14),
      ),
      _paint(const Color(0xFFE9C18A)),
    );
    final grain = _paint(
      const Color(0xFFB9824D),
      style: PaintingStyle.stroke,
      width: 1.8,
    );
    for (var i = 0; i < 5; i++) {
      final y = boardCenter.dy - 31 + i * 15.0;
      canvas.drawLine(
        Offset(center.dx - 92 + (i % 2) * 8, y),
        Offset(center.dx - 48 + (i % 2) * 8, y - 3),
        grain,
      );
      canvas.drawLine(
        Offset(center.dx + 46, y + 2),
        Offset(center.dx + 88, y - 1),
        grain,
      );
    }
    canvas.drawRRect(
      board,
      _paint(const Color(0xFF382A24), style: PaintingStyle.stroke, width: 3),
    );

    final name = (ingredientName ?? '').toLowerCase();
    final ingredientColor = _rawColor(name);
    final isTomato = RegExp(r'tomato|tomatoes').hasMatch(name);

    // Main ingredient stays recognisable; tomato steps get illustrated seeds
    // and a leafy crown like the user's hand-drawn reference.
    if (isTomato) {
      final tomatoCenter = Offset(center.dx - 37, center.dy + 13);
      canvas.drawCircle(tomatoCenter, 37, _paint(const Color(0xFFE84D3D)));
      canvas.drawCircle(
        tomatoCenter.translate(-8, -12),
        8,
        _paint(const Color(0xFFFF8970)),
      );
      final leaf = Path()
        ..moveTo(tomatoCenter.dx - 20, tomatoCenter.dy - 29)
        ..quadraticBezierTo(tomatoCenter.dx - 35, tomatoCenter.dy - 49,
            tomatoCenter.dx - 12, tomatoCenter.dy - 38)
        ..quadraticBezierTo(tomatoCenter.dx - 4, tomatoCenter.dy - 53,
            tomatoCenter.dx + 1, tomatoCenter.dy - 35)
        ..quadraticBezierTo(tomatoCenter.dx + 19, tomatoCenter.dy - 47,
            tomatoCenter.dx + 13, tomatoCenter.dy - 28)
        ..close();
      canvas.drawPath(leaf, _paint(const Color(0xFF4E8A45)));
      canvas.drawPath(
        leaf,
        _paint(const Color(0xFF382A24), style: PaintingStyle.stroke, width: 2.2),
      );
      canvas.drawLine(
        tomatoCenter.translate(0, -35),
        tomatoCenter.translate(0, -43),
        _paint(const Color(0xFF426F37), width: 3),
      );
    } else {
      _paintRecognizableIngredient(
        canvas,
        Offset(center.dx - 38, center.dy + 16),
        size: 82,
        cooked: 0,
      );
    }

    // Cut slices with an inner ring and seed marks instead of generic squares.
    for (var i = 0; i < 2; i++) {
      final sliceCenter = Offset(center.dx + 38 + i * 32, center.dy + 42 + i * 2);
      canvas.drawOval(
        Rect.fromCenter(center: sliceCenter, width: 49, height: 35),
        _paint(isTomato ? const Color(0xFFE84D3D) : ingredientColor),
      );
      canvas.drawOval(
        Rect.fromCenter(center: sliceCenter, width: 35, height: 23),
        _paint(const Color(0xFFFFD9A2)),
      );
      canvas.drawOval(
        Rect.fromCenter(center: sliceCenter, width: 49, height: 35),
        _paint(const Color(0xFF382A24), style: PaintingStyle.stroke, width: 2.3),
      );
      if (isTomato) {
        for (var seed = 0; seed < 3; seed++) {
          canvas.drawOval(
            Rect.fromCenter(
              center: sliceCenter.translate(-7 + seed * 7.0, (seed.isEven ? -3 : 4)),
              width: 3.5,
              height: 5,
            ),
            _paint(const Color(0xFFB83B31)),
          );
        }
      }
    }

    // A static, diagonal kitchen knife with a steel highlight and dark handle.
    canvas.save();
    canvas.translate(center.dx + 30, center.dy - 55);
    canvas.rotate(.58);
    final blade = RRect.fromRectAndRadius(
      const Rect.fromLTWH(-85, -8, 112, 17),
      const Radius.circular(5),
    );
    canvas.drawRRect(blade, _paint(const Color(0xFFCFD8DC)));
    canvas.drawLine(
      const Offset(-76, -3),
      const Offset(13, -3),
      _paint(const Color(0xFFF8FFFF), width: 2),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(22, -12, 43, 25),
        const Radius.circular(7),
      ),
      _paint(const Color(0xFF6D4936)),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(22, -12, 43, 25),
        const Radius.circular(7),
      ),
      _paint(const Color(0xFF382A24), style: PaintingStyle.stroke, width: 2.4),
    );
    canvas.restore();

    // Small ink strokes suggest movement without animating the illustration.
    final accent = _paint(
      const Color(0xFF382A24),
      style: PaintingStyle.stroke,
      width: 2.5,
    );
    canvas.drawLine(Offset(center.dx - 112, center.dy - 53),
        Offset(center.dx - 126, center.dy - 61), accent);
    canvas.drawLine(Offset(center.dx - 108, center.dy - 38),
        Offset(center.dx - 124, center.dy - 39), accent);
    canvas.drawLine(Offset(center.dx + 103, center.dy + 3),
        Offset(center.dx + 116, center.dy - 5), accent);
  }

  void _paintMix(Canvas canvas, Size size, Offset center) {
    _bowl(canvas, center, width: 188);
    _paintCutPieces(canvas, Offset(center.dx, center.dy + 52), .25);

    final angle = progress * math.pi * 2;
    final spoonTop = Offset(
      center.dx + math.cos(angle) * 48,
      center.dy + 8 + math.sin(angle) * 20,
    );
    canvas.drawLine(
      spoonTop,
      Offset(spoonTop.dx + 36, spoonTop.dy - 86),
      _paint(const Color(0xFF78909C), width: 9),
    );
    canvas.drawCircle(spoonTop, 15, _paint(const Color(0xFF78909C)));

    final guide = Path()
      ..moveTo(center.dx - 66, center.dy + 18)
      ..cubicTo(
        center.dx - 30,
        center.dy - 25,
        center.dx + 36,
        center.dy - 25,
        center.dx + 66,
        center.dy + 18,
      )
      ..cubicTo(
        center.dx + 35,
        center.dy + 55,
        center.dx - 35,
        center.dy + 55,
        center.dx - 66,
        center.dy + 18,
      );
    canvas.drawPath(
      guide,
      _paint(
        const Color(0xFFE59B43),
        style: PaintingStyle.stroke,
        width: 3,
      ),
    );
    _arrow(
      canvas,
      Offset(center.dx + 52, center.dy + 2),
      Offset(center.dx + 60, center.dy + 25),
    );
  }

  void _paintPour(Canvas canvas, Size size, Offset center) {
    _bowl(canvas, center, width: 165);
    final pourColor = _rawColor((ingredientName ?? '').toLowerCase());

    final angle = -0.55 - 0.45 * math.sin(progress * math.pi);
    final jugCenter = Offset(center.dx - 60, center.dy - 58);

    canvas.save();
    canvas.translate(jugCenter.dx, jugCenter.dy);
    canvas.rotate(angle);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(-42, -35, 84, 72),
        const Radius.circular(15),
      ),
      _paint(const Color(0xFF90CAF9)),
    );
    canvas.drawLine(
      const Offset(40, -4),
      const Offset(70, -4),
      _paint(const Color(0xFF90CAF9), width: 10),
    );
    canvas.restore();

    final streamHeight = 82 * math.sin(progress * math.pi).abs();
    final target = Offset(center.dx + 8, center.dy + 40);
    _dashedLine(
      canvas,
      Offset(center.dx - 20, center.dy - 66),
      target,
      color: const Color(0xFFFFB74D),
      width: 3,
      dash: 6,
      gap: 6,
    );
    canvas.drawLine(
      Offset(center.dx - 20, center.dy - 66),
      Offset(center.dx - 20, center.dy - 66 + streamHeight),
      _paint(pourColor, width: 7),
    );
    for (var i = 0; i < 5; i++) {
      final t = (progress + i * .17) % 1;
      canvas.drawCircle(
        Offset(
          center.dx - 20 + math.sin(i * 2) * 7,
          center.dy - 66 + t * math.max(8, streamHeight),
        ),
        3.5,
        _paint(pourColor),
      );
    }
    _arrow(
      canvas,
      Offset(center.dx - 92, center.dy - 92),
      Offset(center.dx - 58, center.dy - 66),
    );
  }

  void _paintBoil(Canvas canvas, Size size, Offset center) {
    final pot = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(center.dx, center.dy + 40),
        width: 205,
        height: 122,
      ),
      const Radius.circular(20),
    );
    canvas.drawRRect(pot, _paint(const Color(0xFF607D8B)));
    canvas.drawLine(
      Offset(center.dx - 112, center.dy - 20),
      Offset(center.dx + 112, center.dy - 20),
      _paint(const Color(0xFF455A64), width: 12),
    );
    _paintRecognizableIngredient(
      canvas,
      Offset(center.dx, center.dy + 40),
      size: 88,
      cooked: Curves.easeInOut.transform(progress),
    );

    for (var i = 0; i < 8; i++) {
      final t = (progress + i / 8) % 1;
      canvas.drawCircle(
        Offset(
          center.dx - 70 + i * 20,
          center.dy + 62 - t * 86,
        ),
        5 + 4 * (1 - t),
        _paint(
          const Color(0xFFBBDEFB),
          style: PaintingStyle.stroke,
          width: 3,
        ),
      );
    }
    _paintAroma(canvas, center, strong: true);
    _dashedLine(
      canvas,
      Offset(center.dx - 88, center.dy - 42),
      Offset(center.dx + 88, center.dy - 42),
      color: const Color(0xFFFFB74D),
      width: 3,
    );
  }

  void _paintBake(Canvas canvas, Size size, Offset center) {
    final oven = RRect.fromRectAndRadius(
      Rect.fromCenter(center: center, width: 228, height: 184),
      const Radius.circular(20),
    );
    canvas.drawRRect(oven, _paint(const Color(0xFF616161)));
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(center.dx, center.dy + 22),
          width: 168,
          height: 108,
        ),
        const Radius.circular(12),
      ),
      _paint(const Color(0xFF2C2C2C)),
    );

    final glow = .45 + .35 * math.sin(progress * math.pi * 2).abs();
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(center.dx, center.dy + 36),
          width: 112,
          height: 42,
        ),
        const Radius.circular(10),
      ),
      _paint(
        Color.lerp(
          const Color(0xFFFFCC80),
          const Color(0xFFFF8A65),
          glow,
        )!,
      ),
    );

    for (var i = 0; i < 3; i++) {
      final x = center.dx - 38 + i * 38;
      _arrow(
        canvas,
        Offset(x, center.dy + 82),
        Offset(x, center.dy + 46),
        color: const Color(0xFFFFB74D),
        width: 3,
      );
    }
  }

  void _paintSteam(Canvas canvas, Size size, Offset center) {
    _paintBoil(canvas, size, center);
    for (var i = 0; i < 3; i++) {
      final path = Path();
      final x = center.dx - 45 + i * 45;
      path.moveTo(x, center.dy - 42);
      path.cubicTo(
        x - 18,
        center.dy - 72 - progress * 15,
        x + 20,
        center.dy - 98,
        x,
        center.dy - 128,
      );
      canvas.drawPath(
        path,
        _paint(
          const Color(0xFFB0BEC5),
          style: PaintingStyle.stroke,
          width: 5,
        ),
      );
    }
    _arrow(
      canvas,
      Offset(center.dx + 82, center.dy - 34),
      Offset(center.dx + 54, center.dy - 76),
    );
  }

  void _paintWash(Canvas canvas, Size size, Offset center) {
    final sink = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(center.dx, center.dy + 34),
        width: 190,
        height: 88,
      ),
      const Radius.circular(20),
    );
    canvas.drawRRect(sink, _paint(const Color(0xFFB0BEC5)));
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(center.dx, center.dy + 18),
        width: 125,
        height: 48,
      ),
      _paint(const Color(0xFF90CAF9)),
    );

    _paintRecognizableIngredient(
      canvas,
      Offset(center.dx, center.dy + 2),
      size: 72,
      cooked: 0,
    );

    final waterPath = Path()
      ..moveTo(center.dx - 52, center.dy - 100)
      ..cubicTo(
        center.dx - 25,
        center.dy - 74,
        center.dx + 25,
        center.dy - 74,
        center.dx + 52,
        center.dy - 100,
      );
    canvas.drawPath(
      waterPath,
      _paint(
        const Color(0xFF64B5F6),
        style: PaintingStyle.stroke,
        width: 8,
      ),
    );

    for (var i = 0; i < 9; i++) {
      final t = (progress + i / 9) % 1;
      canvas.drawCircle(
        Offset(
          center.dx - 68 + i * 17,
          center.dy - 90 + t * 120,
        ),
        3.5,
        _paint(const Color(0xFF64B5F6)),
      );
    }
    _arrow(
      canvas,
      Offset(center.dx - 88, center.dy - 90),
      Offset(center.dx - 50, center.dy - 55),
    );
  }

  void _paintServe(Canvas canvas, Size size, Offset center) {
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(center.dx, center.dy + 50),
        width: 228,
        height: 92,
      ),
      _paint(const Color(0xFFE0E0E0)),
    );
    final rise = 20 * math.sin(progress * math.pi).abs();
    _paintRecognizableIngredient(
      canvas,
      Offset(center.dx - 10, center.dy + 24 - rise),
      size: 82,
      cooked: 1,
    );
    canvas.drawCircle(
      Offset(center.dx + 46, center.dy + 3 - rise),
      9,
      _paint(const Color(0xFF66BB6A)),
    );
    _arrow(
      canvas,
      Offset(center.dx + 94, center.dy - 54),
      Offset(center.dx + 56, center.dy - 6),
    );
  }

  void _paintPrepare(Canvas canvas, Size size, Offset center) {
    final cards = [
      (Offset(center.dx - 74, center.dy - 58), const Color(0xFFE57373)),
      (Offset(center.dx, center.dy - 76), const Color(0xFFFFB74D)),
      (Offset(center.dx + 74, center.dy - 54), const Color(0xFF81C784)),
    ];

    for (var i = 0; i < cards.length; i++) {
      final bounce = math.sin(
        (progress + i / cards.length) * math.pi * 2,
      ).abs() * 12;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: cards[i].$1.translate(0, -bounce),
            width: 52,
            height: 52,
          ),
          const Radius.circular(13),
        ),
        _paint(cards[i].$2),
      );
    }

    final target = Offset(center.dx, center.dy + 42);
    _bowl(canvas, target, width: 185);

    for (var i = 0; i < cards.length; i++) {
      _arrow(
        canvas,
        cards[i].$1.translate(0, 18),
        Offset(target.dx, target.dy - 20),
        color: AppColors.primary,
        width: 2.5,
      );
    }
  }

  void _paintAroma(Canvas canvas, Offset center, {bool strong = false}) {
    for (var i = 0; i < (strong ? 4 : 3); i++) {
      final x = center.dx - 42 + i * 28;
      final path = Path()
        ..moveTo(x, center.dy - 28)
        ..cubicTo(
          x - 12,
          center.dy - 55 - progress * 5,
          x + 12,
          center.dy - 70,
          x,
          center.dy - 100,
        );
      canvas.drawPath(
        path,
        _paint(
          const Color(0xFFB0BEC5),
          style: PaintingStyle.stroke,
          width: strong ? 5 : 4,
        ),
      );
    }
  }

  void _paintCutPieces(Canvas canvas, Offset center, double cooked) {
    final name = (ingredientName ?? '').toLowerCase();
    final color = Color.lerp(
      _rawColor(name),
      _cookedColor(name),
      cooked,
    )!;
    for (var i = 0; i < 6; i++) {
      final x = center.dx - 65 + (i % 3) * 50;
      final y = center.dy + (i ~/ 3) * 30;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(x, y),
            width: 35,
            height: 26,
          ),
          const Radius.circular(7),
        ),
        _paint(color),
      );
    }
  }

  Color _rawColor(String name) {
    final n = name.toLowerCase();
    if (n.contains('tomato')) return const Color(0xFFF28B82);
    if (n.contains('carrot')) return const Color(0xFFFFB74D);
    if (n.contains('broccoli') || n.contains('bok choy')) {
      return const Color(0xFF81C784);
    }
    if (n.contains('onion')) return const Color(0xFFF5E0C3);
    if (n.contains('beef') ||
        n.contains('pork') ||
        n.contains('chicken')) {
      return const Color(0xFFE58B8B);
    }
    if (n.contains('fish')) return const Color(0xFFFFCCBC);
    if (n.contains('egg')) return const Color(0xFFFFF8E1);
    if (n.contains('garlic')) return const Color(0xFFF5F5DC);
    if (n.contains('potato')) return const Color(0xFFD7A86E);
    if (n.contains('pepper') || n.contains('chili')) {
      return const Color(0xFFE53935);
    }
    if (n.contains('rice')) return const Color(0xFFFFF8E1);
    return const Color(0xFFF3A6A6);
  }

  Color _cookedColor(String name) {
    final n = name.toLowerCase();
    if (n.contains('tomato')) return const Color(0xFFC62828);
    if (n.contains('carrot')) return const Color(0xFFE65100);
    if (n.contains('broccoli') || n.contains('bok choy')) {
      return const Color(0xFF2E7D32);
    }
    if (n.contains('onion')) return const Color(0xFFD6A85F);
    if (n.contains('egg')) return const Color(0xFFFFB300);
    if (n.contains('rice')) return const Color(0xFFFFF3C4);
    return const Color(0xFFB56B3A);
  }

  void _paintRecognizableIngredient(
    Canvas canvas,
    Offset center, {
    required double size,
    required double cooked,
  }) {
    final name = (ingredientName ?? '').toLowerCase();
    final color = Color.lerp(
      _rawColor(name),
      _cookedColor(name),
      cooked,
    )!;

    if (name.contains('egg')) {
      canvas.drawOval(
        Rect.fromCenter(
          center: center,
          width: size * .62,
          height: size * .78,
        ),
        _paint(Colors.white),
      );
      canvas.drawCircle(center, size * .18, _paint(color));
    } else if (name.contains('tomato')) {
      canvas.drawCircle(center, size * .58, _paint(color));
      canvas.drawLine(
        Offset(center.dx, center.dy - size * .45),
        Offset(center.dx, center.dy - size * .62),
        _paint(const Color(0xFF388E3C), width: 7),
      );
      canvas.drawCircle(
        Offset(center.dx, center.dy - size * .60),
        8,
        _paint(const Color(0xFF388E3C)),
      );
    } else if (name.contains('carrot')) {
      final path = Path()
        ..moveTo(center.dx, center.dy - size * .58)
        ..lineTo(center.dx - size * .35, center.dy + size * .5)
        ..lineTo(center.dx + size * .35, center.dy + size * .5)
        ..close();
      canvas.drawPath(path, _paint(color));
      canvas.drawLine(
        Offset(center.dx, center.dy - size * .58),
        Offset(center.dx - 10, center.dy - size * .75),
        _paint(const Color(0xFF43A047), width: 6),
      );
      canvas.drawLine(
        Offset(center.dx, center.dy - size * .58),
        Offset(center.dx + 10, center.dy - size * .76),
        _paint(const Color(0xFF43A047), width: 6),
      );
    } else if (name.contains('broccoli') || name.contains('bok choy')) {
      canvas.drawCircle(
        Offset(center.dx - size * .2, center.dy - size * .15),
        size * .28,
        _paint(color),
      );
      canvas.drawCircle(
        Offset(center.dx + size * .2, center.dy - size * .15),
        size * .28,
        _paint(color),
      );
      canvas.drawCircle(
        Offset(center.dx, center.dy - size * .32),
        size * .3,
        _paint(color),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(center.dx, center.dy + size * .25),
            width: size * .28,
            height: size * .5,
          ),
          const Radius.circular(8),
        ),
        _paint(const Color(0xFF7CB342)),
      );
    } else if (name.contains('chicken') ||
        name.contains('beef') ||
        name.contains('pork') ||
        name.contains('fish')) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: center,
            width: size * .9,
            height: size * .55,
          ),
          const Radius.circular(18),
        ),
        _paint(color),
      );
      canvas.drawLine(
        Offset(center.dx - size * .25, center.dy),
        Offset(center.dx + size * .25, center.dy),
        _paint(
          Color.lerp(color, Colors.black, .15)!,
          width: 3,
        ),
      );
    } else if (name.contains('garlic')) {
      canvas.drawCircle(center, size * .45, _paint(color));
      canvas.drawLine(
        Offset(center.dx, center.dy - size * .4),
        Offset(center.dx, center.dy - size * .62),
        _paint(const Color(0xFF689F38), width: 5),
      );
    } else if (name.contains('potato')) {
      canvas.drawOval(
        Rect.fromCenter(
          center: center,
          width: size * .85,
          height: size * .65,
        ),
        _paint(color),
      );
    } else if (name.contains('rice')) {
      for (var i = 0; i < 12; i++) {
        final dx = (i % 4 - 1.5) * 18.0;
        final dy = (i ~/ 4 - 1) * 16.0;
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(center.dx + dx, center.dy + dy),
            width: 22,
            height: 12,
          ),
          _paint(const Color(0xFFFFF8E1)),
        );
      }
    } else {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: center,
            width: size * .8,
            height: size * .55,
          ),
          const Radius.circular(16),
        ),
        _paint(color),
      );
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
