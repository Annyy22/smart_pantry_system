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
                    builder: (context, _) => Container(
                      height: 300,
                      decoration: BoxDecoration(
                        color: AppColors.paper,
                        borderRadius: BorderRadius.circular(28),
                        border: Border.all(color: AppColors.ink, width: 1.6),
                        boxShadow: const [
                          BoxShadow(color: AppColors.peach, offset: Offset(3, 4), blurRadius: 0),
                        ],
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
    // This painter intentionally uses simple vector shapes instead of stock
    // images so every recipe gets the same game-like visual language.
    final center = Offset(size.width / 2, size.height / 2 + 4);

    _paintGameBoard(canvas, size);

    switch (action) {
      case CookingAction.crackEgg:
        _paintCrackEgg(canvas, size, center);
      case CookingAction.season:
        _paintSeason(canvas, size, center);
      case CookingAction.fry:
        _paintFry(canvas, size, center);
      case CookingAction.chop:
        _paintChop(canvas, size, center);
      case CookingAction.mix:
        _paintMix(canvas, size, center);
      case CookingAction.pour:
        _paintPour(canvas, size, center);
      case CookingAction.boil:
        _paintBoil(canvas, size, center);
      case CookingAction.bake:
        _paintBake(canvas, size, center);
      case CookingAction.steam:
        _paintSteam(canvas, size, center);
      case CookingAction.wash:
        _paintWash(canvas, size, center);
      case CookingAction.serve:
        _paintServe(canvas, size, center);
      case CookingAction.prepare:
        _paintPrepare(canvas, size, center);
    }

    // Keep all instructional text outside the illustration; the artwork itself is text-free.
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
    // Pure white keeps the illustration easy to isolate for sprite animation.
    canvas.drawRect(Offset.zero & size, _paint(Colors.white));

    // Fine, sparse flecks suggest printed paper without tinting the white
    // background or making background removal difficult.
    final fleck = _paint(const Color(0xFFF0ECE5));
    for (final point in <Offset>[
      Offset(size.width * .08, size.height * .13),
      Offset(size.width * .91, size.height * .16),
      Offset(size.width * .88, size.height * .83),
      Offset(size.width * .11, size.height * .78),
      Offset(size.width * .19, size.height * .91),
      Offset(size.width * .79, size.height * .08),
    ]) {
      canvas.drawCircle(point, 1.1, fleck);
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
    // When a recipe step mentions both greens and carrots, show both foods
    // together instead of allowing the first ingredient to hide the second.
    final ingredientNames = (ingredientName ?? '').toLowerCase();
    if (ingredientNames.contains('carrot') &&
        RegExp(r'green|spinach|bok choy|cabbage|lettuce|vegetable').hasMatch(ingredientNames)) {
      for (var i = 0; i < 4; i++) {
        final coin = foodCenter.translate(-30 + i * 20.0, (i.isEven ? -12 : 9));
        canvas.drawOval(
          Rect.fromCenter(center: coin, width: 25, height: 18),
          _paint(const Color(0xFFFFA044)),
        );
        canvas.drawOval(
          Rect.fromCenter(center: coin, width: 14, height: 9),
          _paint(const Color(0xFFFFD19A)),
        );
        canvas.drawOval(
          Rect.fromCenter(center: coin, width: 25, height: 18),
          _paint(const Color(0xFF211D1A), style: PaintingStyle.stroke, width: 2),
        );
      }
    }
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
      _paint(const Color(0xFF211D1A), style: PaintingStyle.stroke, width: 3),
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
        _paint(const Color(0xFF211D1A), style: PaintingStyle.stroke, width: 2.2),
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

    // Ingredient-specific cut pieces: tofu cubes, carrot coins, or tomato slices.
    final isTofu = name.contains('tofu');
    final isCarrot = name.contains('carrot');
    for (var i = 0; i < 3; i++) {
      final sliceCenter = Offset(
        center.dx + 24 + i * 31,
        center.dy + 35 + (i.isEven ? 0 : 7),
      );
      if (isTofu) {
        final cube = RRect.fromRectAndRadius(
          Rect.fromCenter(center: sliceCenter, width: 29, height: 27),
          const Radius.circular(3),
        );
        canvas.drawRRect(cube, _paint(const Color(0xFFFFFEF8)));
        canvas.drawLine(
          sliceCenter.translate(-10, -4),
          sliceCenter.translate(10, -4),
          _paint(const Color(0xFFE5DED1), width: 1.8),
        );
        canvas.drawRRect(
          cube,
          _paint(const Color(0xFF211D1A), style: PaintingStyle.stroke, width: 2.2),
        );
      } else if (isCarrot) {
        canvas.drawOval(
          Rect.fromCenter(center: sliceCenter, width: 31, height: 25),
          _paint(const Color(0xFFFFA044)),
        );
        canvas.drawOval(
          Rect.fromCenter(center: sliceCenter, width: 19, height: 14),
          _paint(const Color(0xFFFFD19A)),
        );
        canvas.drawOval(
          Rect.fromCenter(center: sliceCenter, width: 31, height: 25),
          _paint(const Color(0xFF211D1A), style: PaintingStyle.stroke, width: 2.2),
        );
      } else {
        canvas.drawOval(
          Rect.fromCenter(center: sliceCenter, width: 42, height: 31),
          _paint(isTomato ? const Color(0xFFE84D3D) : ingredientColor),
        );
        canvas.drawOval(
          Rect.fromCenter(center: sliceCenter, width: 29, height: 19),
          _paint(isTomato ? const Color(0xFFFFD9A2) : const Color(0xFFF8E9CE)),
        );
        canvas.drawOval(
          Rect.fromCenter(center: sliceCenter, width: 42, height: 31),
          _paint(const Color(0xFF211D1A), style: PaintingStyle.stroke, width: 2.2),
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
      _paint(const Color(0xFF211D1A), style: PaintingStyle.stroke, width: 2.4),
    );
    canvas.restore();

    // Small ink strokes suggest movement without animating the illustration.
    final accent = _paint(
      const Color(0xFF211D1A),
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
    final name = (ingredientName ?? '').toLowerCase();
    final isSoySauce = name.contains('soy sauce') || name.contains('soy');
    final pourColor = _rawColor(name);

    final angle = -0.55 - 0.45 * math.sin(progress * math.pi);
    final jugCenter = Offset(center.dx - 60, center.dy - 58);

    canvas.save();
    canvas.translate(jugCenter.dx, jugCenter.dy);
    canvas.rotate(angle);
    if (isSoySauce) {
      // A recognisable spoon of dark soy sauce, with the handle angled upward.
      canvas.drawLine(
        const Offset(-8, -2),
        const Offset(70, -20),
        _paint(const Color(0xFF6D4936), width: 8),
      );
      canvas.drawOval(
        const Rect.fromLTWH(-30, -14, 35, 22),
        _paint(const Color(0xFF5A2E1B)),
      );
      canvas.drawOval(
        const Rect.fromLTWH(-30, -14, 35, 22),
        _paint(const Color(0xFF211D1A), style: PaintingStyle.stroke, width: 2.5),
      );
    } else {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(-42, -35, 84, 72),
          const Radius.circular(15),
        ),
        _paint(const Color(0xFFE4C39B)),
      );
      canvas.drawLine(
        const Offset(40, -4),
        const Offset(70, -4),
        _paint(const Color(0xFF6D4936), width: 10),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(-42, -35, 84, 72),
          const Radius.circular(15),
        ),
        _paint(const Color(0xFF211D1A), style: PaintingStyle.stroke, width: 2.8),
      );
    }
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
    final streamX = isSoySauce ? center.dx - 32 : center.dx - 20;
    canvas.drawLine(
      Offset(streamX, center.dy - 66),
      Offset(streamX + (isSoySauce ? 17 : 0), center.dy - 66 + streamHeight),
      _paint(pourColor, width: isSoySauce ? 5.5 : 7),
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
    if (n.contains('tofu')) return const Color(0xFFFFFEF8);
    if (n.contains('soy sauce') || n.contains('soy')) return const Color(0xFF5A2E1B);
    if (n.contains('leafy') || n.contains('spinach') || n.contains('lettuce') ||
        n.contains('cabbage') || n.contains('vegetable') || n.contains('greens')) {
      return const Color(0xFF78AD63);
    }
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

    if (name.contains('tofu')) {
      final tofu = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: center,
          width: size * .92,
          height: size * .66,
        ),
        const Radius.circular(9),
      );
      canvas.drawRRect(tofu, _paint(const Color(0xFFFFFEF8)));
      canvas.drawRRect(
        tofu,
        _paint(const Color(0xFF211D1A), style: PaintingStyle.stroke, width: 3.2),
      );
      canvas.drawLine(
        Offset(center.dx - size * .27, center.dy - size * .08),
        Offset(center.dx + size * .25, center.dy - size * .08),
        _paint(const Color(0xFFE5DED1), width: 2),
      );
    } else if (name.contains('soy sauce') || name.contains('soy')) {
      final sauce = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: center,
          width: size * .78,
          height: size * .36,
        ),
        Radius.circular(size * .18),
      );
      canvas.drawRRect(sauce, _paint(const Color(0xFF5A2E1B)));
      canvas.drawRRect(
        sauce,
        _paint(const Color(0xFF211D1A), style: PaintingStyle.stroke, width: 3),
      );
      canvas.drawArc(
        Rect.fromCenter(
          center: center.translate(0, -size * .02),
          width: size * .53,
          height: size * .19,
        ),
        math.pi,
        math.pi,
        false,
        _paint(const Color(0xFF9A5B35), width: 2.5),
      );
    } else if (name.contains('leafy') ||
        name.contains('spinach') ||
        name.contains('lettuce') ||
        name.contains('cabbage') ||
        name.contains('vegetable') ||
        name.contains('greens')) {
      final greens = <Offset>[
        center.translate(-size * .22, size * .03),
        center.translate(size * .04, -size * .12),
        center.translate(size * .24, size * .04),
        center.translate(-size * .03, size * .18),
      ];
      for (var i = 0; i < greens.length; i++) {
        final leafCenter = greens[i];
        final leaf = Path()
          ..moveTo(leafCenter.dx, leafCenter.dy + size * .25)
          ..quadraticBezierTo(
            leafCenter.dx - size * .42,
            leafCenter.dy - size * .08,
            leafCenter.dx,
            leafCenter.dy - size * .35,
          )
          ..quadraticBezierTo(
            leafCenter.dx + size * .39,
            leafCenter.dy - size * .05,
            leafCenter.dx,
            leafCenter.dy + size * .25,
          )
          ..close();
        canvas.drawPath(
          leaf,
          _paint(i.isEven ? const Color(0xFF6FAD61) : const Color(0xFF91BF76)),
        );
        canvas.drawPath(
          leaf,
          _paint(const Color(0xFF211D1A), style: PaintingStyle.stroke, width: 2.6),
        );
        canvas.drawLine(
          Offset(leafCenter.dx, leafCenter.dy + size * .19),
          Offset(leafCenter.dx, leafCenter.dy - size * .22),
          _paint(const Color(0xFF477D3C), width: 2),
        );
      }
    } else if (name.contains('egg')) {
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
