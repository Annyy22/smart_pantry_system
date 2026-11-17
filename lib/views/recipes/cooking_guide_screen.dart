import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../core/services/cooking_action.dart';
import '../../core/services/culinary_tutorial_director.dart';
import '../../core/utils/recipe_sanitizer.dart';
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
  Timer? _stepTimer;
  int _remainingSeconds = 0;

  CulinaryStepPlan _planForStep(int index) => CulinaryTutorialDirector.plan(
    recipe: widget.recipe,
    stepIndex: index,
    instruction: widget.recipe.instructions[index],
    ingredients: widget.recipe.ingredients,
  );

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..repeat();
  }

  void _startStepTimer(int minutes) {
    _stepTimer?.cancel();
    setState(() => _remainingSeconds = minutes * 60);
    _stepTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_remainingSeconds <= 1) {
        timer.cancel();
        setState(() => _remainingSeconds = 0);
        if (_step < widget.recipe.instructions.length - 1) {
          _goTo(_step + 1);
        }
        return;
      }
      setState(() => _remainingSeconds--);
    });
  }

  @override
  void dispose() {
    _stepTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _goTo(int index) {
    if (widget.recipe.instructions.isEmpty) return;
    _stepTimer?.cancel();
    setState(() {
      _remainingSeconds = 0;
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
    final plan = _planForStep(_step);

    return Scaffold(
      backgroundColor: AppColors.cream,
      appBar: AppBar(
        title: Text(RecipeSanitizer.toEnglish(widget.recipe.title, fallback: 'Cooking Guide')),
        backgroundColor: AppColors.cream,
        surfaceTintColor: Colors.transparent,
      ),
      body: SafeArea(
        child: Column(
          children: [
            LinearProgressIndicator(
              value: (_step + 1) / instructions.length,
              minHeight: 2,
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
                      PopupMenuButton<int>(
                        tooltip: 'Set step timer',
                        onSelected: _startStepTimer,
                        itemBuilder: (context) => const [
                          PopupMenuItem(value: 1, child: Text('1 minute')),
                          PopupMenuItem(value: 5, child: Text('5 minutes')),
                          PopupMenuItem(value: 10, child: Text('10 minutes')),
                          PopupMenuItem(value: 20, child: Text('20 minutes')),
                        ],
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.timer_outlined, size: 20),
                              const SizedBox(width: 5),
                              Text(
                                _remainingSeconds > 0
                                    ? '${(_remainingSeconds ~/ 60).toString().padLeft(2, '0')}:${(_remainingSeconds % 60).toString().padLeft(2, '0')}'
                                    : 'Timer',
                                style: const TextStyle(fontWeight: FontWeight.w700),
                              ),
                            ],
                          ),
                        ),
                      ),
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
                  SizedBox(
                    height: 320,
                    width: double.infinity,
                    child: TweenAnimationBuilder<double>(
                      key: ValueKey('local-cooking-scene-${widget.recipe.id}-$_step'),
                      tween: Tween<double>(begin: 0, end: 1),
                      duration: const Duration(milliseconds: 2600),
                      builder: (context, progress, _) {
                        final mainIngredient = plan.ingredients.isEmpty
                            ? null
                            : plan.ingredients.first;
                        return CustomPaint(
                          painter: CookingActionPainter(
                            progress: progress,
                            action: plan.action,
                            instruction: instruction,
                            // Show only ingredients assigned to this step.
                            // Do not fall back to an unrelated first recipe item.
                            ingredientName: mainIngredient == null ? null : RecipeSanitizer.toEnglish(mainIngredient.name, fallback: 'ingredient'),
                            ingredientNames: plan.ingredients
                                .map((item) => RecipeSanitizer.toEnglish(item.name, fallback: 'ingredient'))
                                .toList(growable: false),
                            ingredientQuantity: mainIngredient?.quantity,
                            ingredientUnit: mainIngredient == null ? null : RecipeSanitizer.toEnglish(mainIngredient.unit, fallback: ''),
                            foodState: plan.foodState,
                          ),
                          child: const SizedBox.expand(),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 18),
                  const SizedBox(height: 22),
                  Card(
                    color: const Color(0xFFFFF9EF),
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                      side: BorderSide(
                        color: AppColors.ink.withValues(alpha: .10),
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            plan.technique,
                            style: const TextStyle(
                              color: AppColors.primary,
                              fontSize: 11,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 1.0,
                            ),
                          ),
                          const SizedBox(height: 7),
                          Text(
                            plan.title,
                            style: Theme.of(context).textTheme.titleLarge
                                ?.copyWith(fontWeight: FontWeight.w900),
                          ),
                          const SizedBox(height: 9),
                          const Text(
                            'DO THIS',
                            style: TextStyle(
                              color: AppColors.muted,
                              fontSize: 10,
                              fontWeight: FontWeight.w900,
                              letterSpacing: .9,
                            ),
                          ),
                          const SizedBox(height: 4),
                          AnimatedSwitcher(
                            duration: const Duration(milliseconds: 250),
                            child: Text(
                              plan.howTo,
                              key: ValueKey('how-$_step'),
                              style: const TextStyle(height: 1.45),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(
                                Icons.check_circle_outline,
                                size: 17,
                                color: AppColors.green,
                              ),
                              const SizedBox(width: 7),
                              Expanded(
                                child: Text(
                                  'READY WHEN: ${plan.completionCue}',
                                  style: const TextStyle(
                                    color: AppColors.green,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    height: 1.35,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'RECIPE INSTRUCTION: ${RecipeSanitizer.toEnglish(instruction, fallback: plan.title)}',
                            style: const TextStyle(
                              color: AppColors.muted,
                              fontSize: 11,
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (plan.ingredients.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    const Text(
                      'INGREDIENTS USED IN THIS STEP',
                      style: TextStyle(
                        color: AppColors.muted,
                        fontSize: 11,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.1,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: plan.ingredients.map((item) {
                        final amount = item.quantity == item.quantity.roundToDouble()
                            ? item.quantity.toInt().toString()
                            : item.quantity.toString();
                        final englishUnit = RecipeSanitizer.toEnglish(item.unit, fallback: '');
                        final quantity = englishUnit.isEmpty
                            ? amount
                            : '$amount $englishUnit';
                        final note = item.note?.trim();
                        final englishName = RecipeSanitizer.toEnglish(item.name, fallback: 'Ingredient');
                        final englishNote = RecipeSanitizer.toEnglish(note ?? '', fallback: '');
                        final displayName = englishNote.isEmpty
                            ? englishName
                            : '$englishName — $englishNote';
                        return Chip(
                          label: Text('$displayName · $quantity'),
                          visualDensity: VisualDensity.compact,
                        );
                      }).toList(),
                    ),
                  ],
                  if (plan.safetyNote != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      plan.safetyNote!,
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 12,
                        height: 1.35,
                      ),
                    ),
                  ],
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

class CookingActionPainter extends CustomPainter {
  const CookingActionPainter({
    required this.progress,
    required this.action,
    required this.instruction,
    this.ingredientName,
    this.ingredientNames = const [],
    this.ingredientQuantity,
    this.ingredientUnit,
    this.timerSeconds,
    this.foodState = 'prepared',
    this.overlayOnly = false,
    this.motionAnchorX = 0.5,
    this.motionAnchorY = 0.51,
  });

  final double progress;
  final CookingAction action;
  final String instruction;
  final String? ingredientName;
  final List<String> ingredientNames;
  final double? ingredientQuantity;
  final String? ingredientUnit;
  final int? timerSeconds;
  final String foodState;
  final bool overlayOnly;
  final double motionAnchorX;
  final double motionAnchorY;

  @override
  void paint(Canvas canvas, Size size) {
    if (overlayOnly) {
      _paintMotionOverlay(canvas, size);
      return;
    }
    // Every action gets its own scene layout. The visual language stays
    // consistent, but the surface, ingredient placement and tracing path change
    // with the current instruction.
    canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFFFFF7E9));
    _paintPaperGrain(canvas, size);

    final center = Offset(size.width * .5, size.height * .49);
    final surfaceCenter = center.translate(0, size.height * .12);
    switch (action) {
      case CookingAction.chop:
        _paintIsometricBoard(canvas, size);
        _paintRecognisableIngredient(canvas, size, surfaceCenter);
        _paintChoppedPieces(canvas, size, center, ingredientName ?? instruction);
        _paintKnifeAction(canvas, size, center);
      case CookingAction.pound:
        _paintMortarPounding(canvas, size, center, ingredientName ?? instruction);
      case CookingAction.crackEgg:
        _paintBowl(canvas, size, center);
        _paintEggAction(canvas, size, center);
      case CookingAction.pour:
        _paintPouringScene(canvas, size, center);
      case CookingAction.fry:
      case CookingAction.boil:
      case CookingAction.steam:
        _paintPan(canvas, size, center, action);
        _paintRecognisableIngredient(canvas, size, surfaceCenter);
        _paintHeatAction(canvas, size, center);
      case CookingAction.mix:
        _paintBowl(canvas, size, center);
        _paintRecognisableIngredient(canvas, size, surfaceCenter);
        _paintStirAction(canvas, size, center);
      case CookingAction.season:
        _paintPan(canvas, size, center, action);
        _paintRecognisableIngredient(canvas, size, surfaceCenter);
        _paintSeasonAction(canvas, size, center);
      case CookingAction.bake:
        _paintOvenTray(canvas, size, center);
        _paintRecognisableIngredient(canvas, size, surfaceCenter);
        _paintGentleActionAccent(canvas, size, center);
      case CookingAction.wash:
        _paintSink(canvas, size, center);
        _paintRecognisableIngredient(canvas, size, center);
        _paintGentleActionAccent(canvas, size, center);
      case CookingAction.serve:
        _paintPlate(canvas, size, center);
        _paintRecognisableIngredient(canvas, size, center);
        _paintGentleActionAccent(canvas, size, center);
      case CookingAction.prepare:
        _paintIsometricBoard(canvas, size);
        _paintRecognisableIngredient(canvas, size, center);
        _paintGentleActionAccent(canvas, size, center);
    }
    _paintSupportingIngredients(canvas, size);
    _paintFoodStateCue(canvas, size, center);
    _paintCrayonTexture(canvas, size);
  }

  /// Draws only moving action cues over the AI-generated scene.
  /// The AI image supplies the real utensils and ingredients; this painter
  /// supplies the physical motion so AI success never disables animation.
  void _paintMotionOverlay(Canvas canvas, Size size) {
    final c = Offset(
      size.width * motionAnchorX.clamp(0.15, 0.85).toDouble(),
      size.height * motionAnchorY.clamp(0.2, 0.82).toDouble(),
    );
    final t = progress.clamp(0.0, 1.0).toDouble();
    final ink = _ink(color: const Color(0xFF4A3328), width: 3);
    final accent = _ink(color: const Color(0xFFC8793D), width: 3);
    switch (action) {
      case CookingAction.chop:
        final shift = math.sin(t * math.pi * 2) * size.height * .025;
        final slash = Path()
          ..moveTo(c.dx - size.width * .10, c.dy - size.height * .12 + shift)
          ..lineTo(c.dx + size.width * .10, c.dy + size.height * .04 + shift);
        canvas.drawPath(slash, _ink(color: const Color(0xFF4A3328), width: 4));
        canvas.drawLine(
          Offset(c.dx - size.width * .13, c.dy - size.height * .16 + shift),
          Offset(c.dx - size.width * .17, c.dy - size.height * .20 + shift),
          accent,
        );
        break;
      case CookingAction.pound:
        final bounce = math.sin(t * math.pi * 2).abs() * size.height * .045;
        canvas.drawLine(
          Offset(c.dx + size.width * .09, c.dy - size.height * .23 - bounce),
          Offset(c.dx - size.width * .02, c.dy + size.height * .04),
          _ink(color: const Color(0xFF8B5E42), width: 6),
        );
        canvas.drawArc(
          Rect.fromCenter(center: c.translate(0, size.height * .03),
            width: size.width * .24, height: size.height * .12),
          math.pi, math.pi, false, accent,
        );
        break;
      case CookingAction.crackEgg:
        final fall = (t * size.height * .13) % (size.height * .13);
        for (var i = 0; i < 3; i++) {
          canvas.drawCircle(
            Offset(c.dx + (i - 1) * size.width * .035, c.dy - size.height * .08 + fall + i * 3),
            3.2 - i * .4,
            _ink(color: const Color(0xFFE7A83E), style: PaintingStyle.fill),
          );
        }
        break;
      case CookingAction.pour:
        final wave = math.sin(t * math.pi * 2) * 5;
        final stream = Path()
          ..moveTo(c.dx + size.width * .12, c.dy - size.height * .25)
          ..quadraticBezierTo(c.dx + size.width * .08 + wave, c.dy - size.height * .08,
              c.dx + size.width * .02, c.dy + size.height * .04);
        canvas.drawPath(stream, _ink(color: const Color(0xFF78A9B8), width: 5));
        break;
      case CookingAction.fry:
        canvas.drawArc(
          Rect.fromCenter(center: c.translate(0, size.height * .06),
            width: size.width * .42, height: size.height * .18),
          math.pi + .15 + t * .5, 1.2, false, accent,
        );
        final dx = math.sin(t * math.pi * 2) * size.width * .035;
        canvas.drawLine(
          Offset(c.dx + size.width * .20 + dx, c.dy - size.height * .10),
          Offset(c.dx + size.width * .25 + dx, c.dy - size.height * .16),
          ink,
        );
        break;
      case CookingAction.mix:
        canvas.drawArc(
          Rect.fromCenter(center: c.translate(0, size.height * .05),
            width: size.width * .35, height: size.height * .16),
          t * math.pi * 2, math.pi * 1.35, false, accent,
        );
        break;
      case CookingAction.boil:
      case CookingAction.steam:
        _paintHeatAction(canvas, size, c);
        break;
      case CookingAction.season:
        _paintSeasonAction(canvas, size, c);
        break;
      case CookingAction.bake:
        for (var i = 0; i < 3; i++) {
          final x = c.dx - size.width * .10 + i * size.width * .10;
          final rise = (t * 22 + i * 9) % 24;
          final path = Path()
            ..moveTo(x, c.dy - size.height * .08 - rise)
            ..cubicTo(x - 5, c.dy - size.height * .13 - rise,
                x + 5, c.dy - size.height * .17 - rise,
                x, c.dy - size.height * .21 - rise);
          canvas.drawPath(path, _ink(color: const Color(0xFFD7A05A), width: 2.5));
        }
        break;
      case CookingAction.wash:
        for (var i = 0; i < 5; i++) {
          final y = c.dy - size.height * .10 + ((t * 30 + i * 11) % 32);
          canvas.drawCircle(
            Offset(c.dx + (i - 2) * size.width * .045, y),
            2.5,
            _ink(color: const Color(0xFF79B5C7), style: PaintingStyle.fill),
          );
        }
        break;
      case CookingAction.serve:
        final slide = math.sin(t * math.pi * 2) * size.width * .018;
        canvas.drawLine(
          Offset(c.dx - size.width * .20 + slide, c.dy + size.height * .14),
          Offset(c.dx - size.width * .27 + slide, c.dy + size.height * .14),
          accent,
        );
        canvas.drawLine(
          Offset(c.dx + size.width * .20 - slide, c.dy + size.height * .14),
          Offset(c.dx + size.width * .27 - slide, c.dy + size.height * .14),
          accent,
        );
        break;
      case CookingAction.prepare:
        final pulse = 2 + (math.sin(t * math.pi * 2) + 1) * 2;
        canvas.drawCircle(c.translate(size.width * .22, -size.height * .16),
            pulse, _ink(color: const Color(0xFF7B9565), width: 2));
        break;
    }
    _paintIngredientMotionCue(canvas, size, c, t);
  }

  /// Adds tiny, ingredient-coloured movement cues to AI scenes. The generated
  /// image remains the source of truth; these accents only reinforce the
  /// current action without covering the main ingredient or utensil.
  void _paintIngredientMotionCue(
    Canvas canvas,
    Size size,
    Offset center,
    double t,
  ) {
    if (action != CookingAction.chop &&
        action != CookingAction.pound &&
        action != CookingAction.fry &&
        action != CookingAction.mix) {
      return;
    }

    final names = (ingredientName ?? instruction)
        .toLowerCase()
        .split(',')
        .map((name) => name.trim())
        .where((name) => name.isNotEmpty)
        .take(3)
        .toList(growable: false);
    if (names.isEmpty) return;

    Color ingredientColor(String name) {
      if (name.contains('carrot') || name.contains('pumpkin')) {
        return const Color(0xFFE58B35);
      }
      if (name.contains('tomato') || name.contains('chilli') ||
          name.contains('chili') || name.contains('pepper') ||
          name.contains('capsicum')) {
        return const Color(0xFFD94D3F);
      }
      if (name.contains('onion') || name.contains('garlic')) {
        return const Color(0xFFE9D8C5);
      }
      if (name.contains('tofu') || name.contains('egg')) {
        return const Color(0xFFFFEBC2);
      }
      if (name.contains('cucumber') || name.contains('zucchini') ||
          name.contains('spinach') || name.contains('cabbage') ||
          name.contains('bok choy') || name.contains('broccoli')) {
        return const Color(0xFF78A65E);
      }
      if (name.contains('potato')) return const Color(0xFFC7A16A);
      if (name.contains('chicken') || name.contains('beef') ||
          name.contains('pork') || name.contains('fish') ||
          name.contains('prawn') || name.contains('shrimp')) {
        return const Color(0xFFC98269);
      }
      return const Color(0xFFD9B987);
    }

    for (var i = 0; i < names.length; i++) {
      final phase = (t + i * .23) % 1.0;
      final dx = (i - (names.length - 1) / 2) * size.width * .045;
      Offset particle;
      switch (action) {
        case CookingAction.chop:
          particle = Offset(
            center.dx + dx + (phase - .5) * size.width * .045,
            center.dy + size.height * (.075 + i * .018) -
                math.sin(phase * math.pi) * size.height * .018,
          );
          break;
        case CookingAction.pound:
          particle = Offset(
            center.dx + dx + math.sin(phase * math.pi * 2) * size.width * .018,
            center.dy + size.height * .045 -
                math.sin(phase * math.pi) * size.height * .025,
          );
          break;
        case CookingAction.fry:
        case CookingAction.mix:
          final angle = phase * math.pi * 2 + i * 1.4;
          particle = Offset(
            center.dx + math.cos(angle) * size.width * .105,
            center.dy + size.height * .045 +
                math.sin(angle) * size.height * .035,
          );
          break;
        default:
          continue;
      }
      final color = ingredientColor(names[i]);
      final paint = _ink(
        color: color,
        width: 1,
        style: PaintingStyle.fill,
      );
      final outline = _ink(color: const Color(0xFF4A3328), width: 1.3);
      final radius = size.width * .009;
      if (names[i].contains('tofu') || names[i].contains('carrot') ||
          names[i].contains('potato')) {
        final piece = RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: particle,
            width: radius * 2.2,
            height: radius * 1.8,
          ),
          const Radius.circular(2),
        );
        canvas.drawRRect(piece, paint);
        canvas.drawRRect(piece, outline);
      } else {
        canvas.drawCircle(particle, radius, paint);
        canvas.drawCircle(particle, radius, outline);
      }
    }
  }

  /// A compact ingredient rail makes multi-ingredient steps visually explicit.
  /// Each icon is drawn from the same ingredient-specific artwork used in the
  /// main scene, rather than repeating generic coloured dots or cubes.
  void _paintSupportingIngredients(Canvas canvas, Size size) {
    final names = ingredientNames
        .map((value) => value.trim())
        .where((value) => value.isNotEmpty)
        .toList(growable: false);
    if (names.isEmpty) return;

    // Show a wider ingredient spread so supporting aromatics, liquids and
    // seasonings are not silently omitted from recipes with longer lists.
    final visible = names.take(7).toList(growable: false);
    final gap = size.width / (visible.length + 1);
    final y = size.height * .135;
    for (var i = 0; i < visible.length; i++) {
      final center = Offset(gap * (i + 1), y);
      final plate = Rect.fromCenter(
        center: center,
        width: size.width * .125,
        height: size.height * .105,
      );
      canvas.drawOval(
        plate,
        _ink(
          color: const Color(0xFFFFF8EC),
          width: 1,
          style: PaintingStyle.fill,
        ),
      );
      canvas.drawOval(plate, _ink(color: const Color(0xFFBCA58D), width: 1.4));

      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.scale(.24);
      _paintRecognisableIngredient(
        canvas,
        size,
        Offset(0, size.height * .055),
        rawName: visible[i],
      );
      canvas.restore();

      final labelW = size.width / (visible.length + .35);
      final builder = ui.ParagraphBuilder(
        ui.ParagraphStyle(
          textAlign: ui.TextAlign.center,
          fontSize: 8.5,
          fontWeight: ui.FontWeight.w800,
          maxLines: 1,
          ellipsis: '…',
        ),
      )..pushStyle(ui.TextStyle(color: const Color(0xFF51463D)))
       ..addText(visible[i]);

      final paragraph = builder.build()
        ..layout(ui.ParagraphConstraints(width: labelW));
      canvas.drawParagraph(
        paragraph,
        Offset(center.dx - labelW / 2, center.dy + size.height * .062),
      );
    }
  }

  void _paintFoodStateCue(Canvas canvas, Size size, Offset center) {
    final lower = foodState.toLowerCase();
    if (lower.contains('golden-brown')) {
      final glaze = _ink(color: const Color(0xFFB97832), width: 3);
      for (var i = 0; i < 3; i++) {
        final x = center.dx + (i - 1) * size.width * .075;
        canvas.drawArc(
          Rect.fromCenter(
            center: Offset(x, center.dy + size.height * .09),
            width: size.width * .075,
            height: size.height * .035,
          ),
          .1,
          2.7,
          false,
          glaze,
        );
      }
    } else if (lower.contains('thickened sauce')) {
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(center.dx, center.dy + size.height * .16),
          width: size.width * .20,
          height: size.height * .035,
        ),
        _ink(color: const Color(0xFF9B6338), width: 4),
      );
    }
  }

  void _paintMortarPounding(Canvas canvas, Size size, Offset center, String rawIngredient) {
    final sx = size.width / 360;
    final sy = size.height / 320;
    Offset p(double x, double y) => Offset(x * sx, y * sy);
    final board = Path()
      ..moveTo(size.width * .08, size.height * .68)
      ..lineTo(size.width * .52, size.height * .55)
      ..lineTo(size.width * .93, size.height * .72)
      ..lineTo(size.width * .48, size.height * .86)
      ..close();
    canvas.drawPath(board.shift(const Offset(2, 4)), _ink(color: const Color(0xFFE6D8C7), width: 1, style: PaintingStyle.fill));
    canvas.drawPath(board, _ink(color: const Color(0xFFD8B88C), width: 1, style: PaintingStyle.fill));
    canvas.drawPath(board, _ink(width: 3.5));
    final bowl = Path()
      ..moveTo(size.width * .37, size.height * .43)
      ..quadraticBezierTo(size.width * .39, size.height * .66, size.width * .47, size.height * .68)
      ..quadraticBezierTo(size.width * .56, size.height * .69, size.width * .59, size.height * .43)
      ..close();
    canvas.drawPath(bowl, _ink(color: const Color(0xFFE9DCC4), width: 2, style: PaintingStyle.fill));
    canvas.drawOval(Rect.fromCenter(center: p(173, 137), width: 84 * sx, height: 23 * sy), _ink(color: const Color(0xFFF9F0DE), width: 3, style: PaintingStyle.fill));
    canvas.drawOval(Rect.fromCenter(center: p(173, 140), width: 64 * sx, height: 12 * sy), _ink(color: const Color(0xFFC9B18E), width: 1.5, style: PaintingStyle.fill));
    final ingredient = rawIngredient.toLowerCase();
    final garlic = ingredient.contains('garlic');
    final chilli = ingredient.contains('chilli') || ingredient.contains('chili');
    final carrot = ingredient.contains('carrot');
    final tomato = ingredient.contains('tomato');
    final tofu = ingredient.contains('tofu');
    final baseColour = garlic
        ? const Color(0xFFFFF4D9)
        : chilli || tomato
            ? const Color(0xFFD94A36)
            : carrot
                ? const Color(0xFFE58B35)
                : tofu
                    ? const Color(0xFFFFE9BD)
                    : const Color(0xFF8A9D58);
    final ingredientPaint = _ink(
      color: baseColour,
      width: 1.8,
      style: PaintingStyle.fill,
    );
    canvas.save();
    canvas.translate(size.width * .47, size.height * .45);
    canvas.rotate(-.25);
    if (garlic || chilli) {
      if (garlic) {
        canvas.drawOval(Rect.fromCenter(center: p(-18, 1), width: 21 * sx, height: 13 * sy), ingredientPaint);
        canvas.drawOval(Rect.fromCenter(center: p(-2, 4), width: 18 * sx, height: 12 * sy), ingredientPaint);
        canvas.drawLine(p(-24, -3), p(-24, -8), _ink(color: const Color(0xFFB79D70), width: 2));
      }
      if (chilli) {
        final chilliPaint = _ink(color: const Color(0xFFD94A36), width: 7 * sx);
        final chilliPath = Path()
          ..moveTo((garlic ? 8 : -22) * sx, 0)
          ..quadraticBezierTo((garlic ? 23 : -5) * sx, -22 * sy,
              (garlic ? 42 : 15) * sx, -2 * sy);
        canvas.drawPath(chilliPath, chilliPaint);
        canvas.drawLine(
          p(garlic ? 8 : -22, 0),
          p(garlic ? 2 : -29, -5),
          _ink(color: const Color(0xFF66894D), width: 3),
        );
      }
    } else {
      for (var i = 0; i < 3; i++) {
        final x = (-18 + i * 17).toDouble() * sx;
        final y = (i.isEven ? -2.0 : 5.0) * sy;
        final piece = Rect.fromCenter(
          center: p(x / sx, y / sy),
          width: (tofu ? 15 : 18) * sx,
          height: (tofu ? 13 : 9) * sy,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(piece, const Radius.circular(3)),
          ingredientPaint,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(piece, const Radius.circular(3)),
          _ink(width: 1.5),
        );
      }
    }
    canvas.restore();
    final down = math.sin(progress * math.pi * 2);
    final pestleStart = p(205 + down * 7, 72 + down * 5);
    final pestleEnd = p(179, 143 + down * 3);
    canvas.drawLine(pestleStart, pestleEnd, _ink(color: const Color(0xFFB9B1A5), width: 20));
    canvas.drawLine(pestleStart, pestleEnd, _ink(color: const Color(0xFF51483F), width: 3));
    canvas.drawCircle(pestleEnd, 8 * sx, _ink(color: const Color(0xFFB9B1A5), width: 2, style: PaintingStyle.fill));
    final pastePaint = _ink(color: const Color(0xFF9E6D3E), width: 1, style: PaintingStyle.fill);
    for (var i = 0; i < 8; i++) {
      final angle = i * math.pi / 4;
      final radius = (5 + progress * 5) * sx;
      canvas.drawOval(Rect.fromCenter(center: p(173 + math.cos(angle) * radius, 142 + math.sin(angle) * radius * .45), width: (5 + i % 3) * sx, height: (3 + i % 2) * sy), pastePaint);
    }
    final motion = _ink(color: const Color(0xFF6D8F4C), width: 2.4);
    canvas.drawLine(p(222, 87), p(232, 82), motion);
    canvas.drawLine(p(225, 96), p(238, 96), motion);
  }

  Paint _ink({Color color = const Color(0xFF28231F), double width = 4,
    PaintingStyle style = PaintingStyle.stroke}) => Paint()
      ..color = color
      ..style = style
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

  void _paintPaperGrain(Canvas canvas, Size size) {
    // Warm flecks give the scene the lightly textured cream paper of a
    // hand-illustrated recipe card.
    final fleck = Paint()..color = const Color(0xFFD9C7AE).withValues(alpha: .48);
    for (var i = 0; i < 74; i++) {
      final x = ((i * 47 + 19) % 997) / 997 * size.width;
      final y = ((i * 71 + 13) % 991) / 991 * size.height;
      canvas.drawCircle(Offset(x, y), i % 4 == 0 ? 1.15 : .65, fleck);
    }
  }

  void _paintCrayonTexture(Canvas canvas, Size size) {
    // Fine, deterministic colour flecks sit over the painted objects as well
    // as the paper, creating a soft wax-crayon / coloured-pencil finish.
    const pigments = <Color>[
      Color(0xFFB66D45),
      Color(0xFFD49A54),
      Color(0xFF7D8E5C),
      Color(0xFFB75B49),
      Color(0xFF8B7661),
    ];
    for (var i = 0; i < 210; i++) {
      final x = ((i * 67 + 31) % 991) / 991 * size.width;
      final y = ((i * 113 + 17) % 983) / 983 * size.height;
      final pigment = pigments[i % pigments.length];
      final paint = Paint()
        ..color = pigment.withValues(alpha: i % 3 == 0 ? .12 : .075)
        ..strokeWidth = i % 4 == 0 ? 1.35 : .8
        ..strokeCap = StrokeCap.round;
      final length = i % 5 == 0 ? 3.2 : 1.8;
      canvas.drawLine(
        Offset(x, y),
        Offset(x + length, y + (i.isEven ? .8 : -.8)),
        paint,
      );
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

  void _paintRecognisableIngredient(
    Canvas canvas,
    Size size,
    Offset c, {
    String? rawName,
  }) {
    final name = (rawName ?? ingredientName ?? instruction).toLowerCase();
    final scale = math.min(size.width / 320, size.height / 300).clamp(.72, 1.2).toDouble();
    canvas.save();
    canvas.translate(c.dx, c.dy - size.height * .055);
    // Give the ingredient its own motion instead of only moving the tracing dot.
    final phase = progress * math.pi * 2;
    if (action == CookingAction.chop) {
      canvas.translate(0, math.sin(phase) * 3.5);
    } else if (action == CookingAction.fry ||
        action == CookingAction.boil ||
        action == CookingAction.steam ||
        action == CookingAction.mix) {
      canvas.rotate(math.sin(phase) * .055);
    } else if (action == CookingAction.pour) {
      canvas.translate(math.sin(phase) * 2.5, math.cos(phase) * 1.5);
    }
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
    } else if (name.contains('rice')) {
      _paintRiceBowl(canvas);
    } else if (name.contains('noodle') || name.contains('pasta') || name.contains('spaghetti')) {
      _paintNoodles(canvas);
    } else if (name.contains('potato')) {
      _paintPotato(canvas);
    } else if (name.contains('mushroom')) {
      _paintMushroom(canvas);
    } else if (name.contains('garlic')) {
      _paintGarlic(canvas);
    } else if (name.contains('cucumber') || name.contains('zucchini') ||
        name.contains('courgette')) {
      _paintCucumber(canvas);
    } else if (name.contains('pepper') || name.contains('capsicum')) {
      _paintBellPepper(canvas);
    } else if (name.contains('lemon') || name.contains('lime')) {
      _paintCitrus(canvas);
    } else if (name.contains('shrimp') || name.contains('prawn')) {
      _paintShrimp(canvas);
    } else if (name.contains('pea')) {
      _paintPeas(canvas);
    } else if (name.contains('ham') || name.contains('bacon') || name.contains('sausage')) {
      _paintHam(canvas);
    } else if (name.contains('corn') || name.contains('sweetcorn')) {
      _paintCorn(canvas);
    } else if (name.contains('fish') || name.contains('salmon')) {
      _paintFish(canvas);
    } else if (name.contains('flour') || name.contains('starch')) {
      _paintIngredientBowl(canvas, const Color(0xFFF3E8D1));
    } else if (name.contains('milk') || name.contains('cream') ||
        name.contains('water') || name.contains('stock') ||
        name.contains('broth')) {
      _paintIngredientJug(canvas, const Color(0xFFD8EAF0));
    } else if (name.contains('soy sauce') || name.contains('vinegar') ||
        name.contains('shaoxing') || name.contains('wine') ||
        name.contains('oil') || name.contains('sauce')) {
      _paintSauceBottle(canvas);
    } else if (name.contains('chilli flake') || name.contains('chili flake') ||
        name.contains('chilli powder') || name.contains('chili powder') ||
        name.contains('chilli') || name.contains('chili')) {
      // Chilli flakes and dry spices are shown as a visible spice bowl,
      // not as an unidentified generic ingredient.
      _paintIngredientBowl(canvas, const Color(0xFFD95B43));
    } else if (name.contains('cabbage') || name.contains('spinach') ||
        name.contains('lettuce') || name.contains('bok choy') ||
        name.contains('broccoli') || name.contains('vegetable') ||
        name.contains('green')) {
      _paintLeafyGreens(canvas);
    } else if (name.contains('chicken') || name.contains('beef') ||
        name.contains('pork') || name.contains('meat')) {
      _paintProtein(canvas);
    } else if (name.contains('flour') || name.contains('powder') ||
        name.contains('salt') || name.contains('sugar')) {
      _paintIngredientBowl(canvas, const Color(0xFFF3E8D1));
    } else if (name.contains('water') || name.contains('milk') ||
        name.contains('broth') || name.contains('stock')) {
      _paintIngredientJug(canvas, const Color(0xFFD8EAF0));
    } else {
      // Unknown ingredients use a neutral prep bowl rather than being
      // incorrectly illustrated as meat. The scene still changes by action.
      _paintIngredientBowl(canvas, const Color(0xFFE6D7BF));
    }
    canvas.restore();
  }

  void _paintCucumber(Canvas canvas) {
    final body = RRect.fromRectAndRadius(
      const Rect.fromLTWH(-22, -48, 44, 96), const Radius.circular(22));
    canvas.save();
    canvas.rotate(-.18);
    canvas.drawRRect(body, _ink(color: const Color(0xFF6E9957), width: 1, style: PaintingStyle.fill));
    canvas.drawRRect(body, _ink(width: 4));
    canvas.drawLine(const Offset(-12, -28), const Offset(12, -28), _ink(color: const Color(0xFFB8CC7A), width: 3));
    canvas.drawLine(const Offset(-13, 0), const Offset(13, 0), _ink(color: const Color(0xFFB8CC7A), width: 3));
    canvas.drawLine(const Offset(-10, 27), const Offset(10, 27), _ink(color: const Color(0xFFB8CC7A), width: 3));
    canvas.restore();
  }

  void _paintBellPepper(Canvas canvas) {
    final pepper = Path()
      ..moveTo(-35, -26)
      ..cubicTo(-45, -46, -17, -53, -4, -36)
      ..cubicTo(8, -54, 35, -44, 32, -25)
      ..cubicTo(47, 2, 29, 39, 5, 43)
      ..cubicTo(-22, 48, -43, 12, -35, -26)
      ..close();
    canvas.drawPath(pepper, _ink(color: const Color(0xFFD94E42), width: 1, style: PaintingStyle.fill));
    canvas.drawPath(pepper, _ink(width: 4));
    canvas.drawPath(Path()..moveTo(0, -35)..quadraticBezierTo(-6, -50, 3, -55),
      _ink(color: const Color(0xFF65834B), width: 6));
    canvas.drawLine(const Offset(-21, -17), const Offset(-13, 15), _ink(color: const Color(0xFFFFA18A), width: 2));
  }

  void _paintCitrus(Canvas canvas) {
    final fruit = Rect.fromCenter(center: Offset.zero, width: 78, height: 66);
    canvas.drawOval(fruit, _ink(color: const Color(0xFFF2C94C), width: 1, style: PaintingStyle.fill));
    canvas.drawOval(fruit, _ink(width: 4));
    canvas.drawArc(fruit.deflate(9), 0, math.pi * 2, false, _ink(color: const Color(0xFFFFF1A7), width: 3));
    canvas.drawLine(const Offset(-23, -2), const Offset(23, -2), _ink(color: const Color(0xFFFFF1A7), width: 2));
    canvas.drawLine(const Offset(0, -22), const Offset(0, 22), _ink(color: const Color(0xFFFFF1A7), width: 2));
  }

  void _paintShrimp(Canvas canvas) {
    // Curved segmented body, pointed head, fan tail and eye: recognisable as prawn.
    final body = Path()
      ..moveTo(-35, 8)
      ..quadraticBezierTo(-44, -20, -15, -34)
      ..quadraticBezierTo(20, -43, 35, -12)
      ..quadraticBezierTo(45, 15, 13, 29)
      ..quadraticBezierTo(-12, 37, -27, 17)
      ..close();
    canvas.drawPath(body, _ink(color: const Color(0xFFF08B68), width: 1, style: PaintingStyle.fill));
    canvas.drawPath(body, _ink(width: 4));
    for (var i = 0; i < 4; i++) {
      canvas.drawLine(Offset(-20 + i * 12.0, -24 + i * 5.0),
        Offset(-24 + i * 12.0, 13 + i * 2.0),
        _ink(color: const Color(0xFFFFD1B6), width: 2.2));
    }
    final tail = Path()..moveTo(-30, 12)..lineTo(-48, 1)..lineTo(-43, 15)..lineTo(-49, 28)..close();
    canvas.drawPath(tail, _ink(color: const Color(0xFFE77759), width: 1, style: PaintingStyle.fill));
    canvas.drawPath(tail, _ink(width: 2.5));
    canvas.drawCircle(const Offset(27, -19), 3.2, _ink(color: const Color(0xFF292A27), style: PaintingStyle.fill));
    canvas.drawLine(const Offset(31, -23), const Offset(48, -39), _ink(color: const Color(0xFF914C3C), width: 1.8));
    canvas.drawLine(const Offset(29, -21), const Offset(50, -29), _ink(color: const Color(0xFF914C3C), width: 1.5));
  }

  void _paintPeas(Canvas canvas) {
    const green = Color(0xFF78A85B);
    for (var i = 0; i < 9; i++) {
      final center = Offset(-31 + (i % 3) * 31.0, -22 + (i ~/ 3) * 25.0);
      canvas.drawCircle(center, 12, _ink(color: green, width: 1, style: PaintingStyle.fill));
      canvas.drawCircle(center, 12, _ink(color: const Color(0xFF527D43), width: 2.5));
      canvas.drawCircle(center.translate(-3, -4), 2.5, _ink(color: const Color(0xFFC5E49B), style: PaintingStyle.fill));
    }
  }

  void _paintHam(Canvas canvas) {
    // Pink diced ham with visible cut faces, distinct from orange vegetables.
    for (var i = 0; i < 6; i++) {
      final x = -31 + (i % 3) * 30.0;
      final y = -20 + (i ~/ 3) * 28.0;
      final cube = RRect.fromRectAndRadius(
        Rect.fromLTWH(x, y, 24, 21), const Radius.circular(3));
      canvas.drawRRect(cube, _ink(color: const Color(0xFFE99B91), width: 1, style: PaintingStyle.fill));
      canvas.drawRRect(cube, _ink(color: const Color(0xFF9F5754), width: 2));
      canvas.drawLine(Offset(x + 4, y + 4), Offset(x + 17, y + 4),
        _ink(color: const Color(0xFFFFD0C7), width: 2));
    }
  }

  void _paintCorn(Canvas canvas) {
    for (var i = 0; i < 7; i++) {
      final center = Offset(-28 + (i % 4) * 19.0, -15 + (i ~/ 4) * 22.0);
      canvas.drawCircle(center, 8, _ink(color: const Color(0xFFFFD15C), width: 1, style: PaintingStyle.fill));
      canvas.drawCircle(center, 8, _ink(color: const Color(0xFFB9852C), width: 1.5));
    }
  }

  void _paintFish(Canvas canvas) {
    final fish = Path()
      ..moveTo(-39, 0)
      ..quadraticBezierTo(-12, -30, 25, -13)
      ..lineTo(43, -28)..lineTo(39, 0)..lineTo(43, 28)
      ..lineTo(23, 13)
      ..quadraticBezierTo(-13, 31, -39, 0)..close();
    canvas.drawPath(fish, _ink(color: const Color(0xFFE7A47D), width: 1, style: PaintingStyle.fill));
    canvas.drawPath(fish, _ink(width: 4));
    canvas.drawCircle(const Offset(23, -3), 2.8, _ink(color: const Color(0xFF292A27), style: PaintingStyle.fill));
    canvas.drawArc(const Rect.fromLTWH(-12, -13, 25, 27), 4.4, 2.2, false,
      _ink(color: const Color(0xFFFFD7B5), width: 2));
  }

  void _paintIngredientBowl(Canvas canvas, Color fill) {
    final bowl = Path()
      ..moveTo(-45, -7)
      ..quadraticBezierTo(0, 5, 45, -7)
      ..lineTo(31, 30)
      ..quadraticBezierTo(0, 45, -31, 30)
      ..close();
    canvas.drawPath(bowl, _ink(color: fill, width: 1, style: PaintingStyle.fill));
    canvas.drawPath(bowl, _ink(width: 4));
    canvas.drawOval(const Rect.fromLTWH(-42, -13, 84, 18),
      _ink(color: const Color(0xFFFFFCF4), width: 3, style: PaintingStyle.fill));
    canvas.drawOval(const Rect.fromLTWH(-42, -13, 84, 18), _ink(width: 3));
  }

  void _paintIngredientJug(Canvas canvas, Color fill) {
    final jug = RRect.fromRectAndRadius(
      const Rect.fromLTWH(-28, -42, 56, 84), const Radius.circular(10));
    canvas.drawRRect(jug, _ink(color: fill, width: 1, style: PaintingStyle.fill));
    canvas.drawRRect(jug, _ink(width: 4));
    canvas.drawLine(const Offset(-15, -42), const Offset(-15, -52), _ink(width: 4));
    canvas.drawLine(const Offset(-15, -52), const Offset(18, -52), _ink(width: 4));
    canvas.drawLine(const Offset(18, -52), const Offset(18, -42), _ink(width: 4));
    canvas.drawLine(const Offset(-18, 7), const Offset(18, 7), _ink(color: const Color(0xFF9FCAD6), width: 2));
  }

  void _paintRiceBowl(Canvas canvas) {
    final bowl = Path()
      ..moveTo(-48, -4)
      ..quadraticBezierTo(0, 12, 48, -4)
      ..lineTo(34, 31)
      ..quadraticBezierTo(0, 48, -34, 31)
      ..close();
    canvas.drawPath(bowl, _ink(color: const Color(0xFFF3E7D4), style: PaintingStyle.fill));
    canvas.drawPath(bowl, _ink(width: 4));
    final rice = _ink(color: const Color(0xFFFFFCF0), width: 1, style: PaintingStyle.fill);
    for (var i = 0; i < 13; i++) {
      final x = -33.0 + (i % 7) * 10;
      final y = -13.0 + (i ~/ 7) * 8 + (i.isEven ? -3 : 2);
      canvas.drawOval(Rect.fromCenter(center: Offset(x, y), width: 9, height: 5), rice);
      canvas.drawOval(Rect.fromCenter(center: Offset(x, y), width: 9, height: 5), _ink(color: const Color(0xFFB8A68D), width: 1));
    }
  }

  void _paintNoodles(Canvas canvas) {
    final noodle = _ink(color: const Color(0xFFE7B64E), width: 5);
    for (var row = 0; row < 4; row++) {
      final y = -22.0 + row * 13;
      final path = Path()
        ..moveTo(-39, y)
        ..cubicTo(-24, y - 12, -13, y + 12, 1, y)
        ..cubicTo(15, y - 12, 26, y + 12, 39, y);
      canvas.drawPath(path, noodle);
      canvas.drawPath(path, _ink(color: const Color(0xFF9D6C2F), width: 1.2));
    }
  }

  void _paintPotato(Canvas canvas) {
    final potato = Path()
      ..moveTo(-39, -4)
      ..cubicTo(-42, -29, -15, -43, 4, -32)
      ..cubicTo(32, -40, 43, -15, 34, 9)
      ..cubicTo(26, 34, -4, 40, -23, 27)
      ..cubicTo(-41, 19, -46, 7, -39, -4)
      ..close();
    canvas.drawPath(potato, _ink(color: const Color(0xFFD8B47D), style: PaintingStyle.fill));
    canvas.drawPath(potato, _ink(width: 5));
    final eyes = _ink(color: const Color(0xFF9C744A), width: 3);
    canvas.drawCircle(const Offset(-19, -8), 2.5, eyes);
    canvas.drawCircle(const Offset(8, -19), 2, eyes);
    canvas.drawCircle(const Offset(19, 10), 2.5, eyes);
    canvas.drawLine(const Offset(-8, 13), const Offset(0, 10), eyes);
  }

  void _paintMushroom(Canvas canvas) {
    final stem = RRect.fromRectAndRadius(const Rect.fromLTWH(-12, -2, 24, 39), const Radius.circular(8));
    canvas.drawRRect(stem, _ink(color: const Color(0xFFFFEBCB), style: PaintingStyle.fill));
    canvas.drawRRect(stem, _ink(width: 4));
    final cap = Path()
      ..moveTo(-42, -4)
      ..cubicTo(-37, -39, 31, -43, 42, -4)
      ..quadraticBezierTo(0, 7, -42, -4)
      ..close();
    canvas.drawPath(cap, _ink(color: const Color(0xFFB98559), style: PaintingStyle.fill));
    canvas.drawPath(cap, _ink(width: 4));
    canvas.drawArc(const Rect.fromLTWH(-25, -23, 50, 25), .15, 2.8, false, _ink(color: const Color(0xFFD9B28B), width: 3));
  }

  void _paintGarlic(Canvas canvas) {
    final bulb = Path()
      ..moveTo(0, -42)
      ..cubicTo(-8, -28, -34, -22, -32, 5)
      ..cubicTo(-30, 28, -12, 39, 0, 40)
      ..cubicTo(17, 37, 34, 22, 31, 1)
      ..cubicTo(28, -21, 8, -30, 0, -42)
      ..close();
    canvas.drawPath(bulb, _ink(color: const Color(0xFFFFF1D7), style: PaintingStyle.fill));
    canvas.drawPath(bulb, _ink(width: 4));
    canvas.drawLine(const Offset(0, -41), const Offset(0, -25), _ink(color: const Color(0xFF8C7655), width: 4));
    canvas.drawArc(const Rect.fromLTWH(-24, -13, 22, 39), 4.2, 1.7, false, _ink(color: const Color(0xFFD5B99A), width: 2));
    canvas.drawArc(const Rect.fromLTWH(1, -13, 22, 39), 4.2, 1.7, false, _ink(color: const Color(0xFFD5B99A), width: 2));
  }

  void _paintSauceBottle(Canvas canvas) {
    final bottle = Path()
      ..moveTo(-16, -37)
      ..lineTo(-12, -22)
      ..lineTo(-25, -8)
      ..lineTo(-25, 34)
      ..quadraticBezierTo(0, 43, 25, 34)
      ..lineTo(25, -8)
      ..lineTo(12, -22)
      ..lineTo(16, -37)
      ..close();
    canvas.drawPath(bottle, _ink(color: const Color(0xFF9A552D), style: PaintingStyle.fill));
    canvas.drawPath(bottle, _ink(width: 4));
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-14, -7, 28, 20), const Radius.circular(3)),
      _ink(color: const Color(0xFFFFE7B5), style: PaintingStyle.fill));
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-14, -7, 28, 20), const Radius.circular(3)), _ink(width: 2));
    canvas.drawRect(const Rect.fromLTWH(-10, -48, 20, 12), _ink(color: const Color(0xFF6B4533), style: PaintingStyle.fill));
    canvas.drawRect(const Rect.fromLTWH(-10, -48, 20, 12), _ink(width: 3));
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
    // Dynamic knife chop downstroke with metallic blade shine & impact sparks
    final chopOffset = math.sin(progress * math.pi * 2) * size.height * .038;
    final isImpact = (progress * 2) % 1.0 > 0.35 && (progress * 2) % 1.0 < 0.75;

    // Cutting board cut marks beneath contact point
    final markColor = const Color(0xFFB38A5F);
    for (var i = 0; i < 4; i++) {
      canvas.drawLine(
        Offset(c.dx - size.width * .12 + i * size.width * .07, c.dy + size.height * .01),
        Offset(c.dx - size.width * .10 + i * size.width * .07, c.dy + size.height * .04),
        _ink(color: markColor, width: 1.2),
      );
    }

    canvas.save();
    canvas.translate(0, chopOffset);

    // Metallic knife blade
    final blade = Path()
      ..moveTo(c.dx + size.width * .10, c.dy - size.height * .28)
      ..lineTo(c.dx + size.width * .30, c.dy - size.height * .02)
      ..lineTo(c.dx + size.width * .25, c.dy + size.height * .015)
      ..lineTo(c.dx + size.width * .07, c.dy - size.height * .22)
      ..close();
    canvas.drawPath(blade, _ink(color: const Color(0xFFECECEC), width: 1, style: PaintingStyle.fill));
    canvas.drawPath(blade, _ink(width: 3.5));

    // Blade metallic gleam line
    final gleam = Path()
      ..moveTo(c.dx + size.width * .12, c.dy - size.height * .26)
      ..lineTo(c.dx + size.width * .27, c.dy - size.height * .04);
    canvas.drawPath(gleam, _ink(color: Colors.white, width: 2));

    // Wooden handle
    canvas.drawLine(Offset(c.dx + size.width * .10, c.dy - size.height * .23),
        Offset(c.dx + size.width * .02, c.dy - size.height * .31),
        _ink(color: const Color(0xFF8D503B), width: 10));
    canvas.drawLine(Offset(c.dx + size.width * .10, c.dy - size.height * .23),
        Offset(c.dx + size.width * .02, c.dy - size.height * .31), _ink(width: 3));

    // Impact shockwave / particles when blade strikes
    if (isImpact) {
      final spark = _ink(color: const Color(0xFFFFCC00), width: 2, style: PaintingStyle.fill);
      canvas.drawCircle(Offset(c.dx + size.width * .22, c.dy + size.height * .01), 3, spark);
      canvas.drawCircle(Offset(c.dx + size.width * .25, c.dy - size.height * .02), 2, spark);
      for (var i = 0; i < 3; i++) {
        canvas.drawLine(
          Offset(c.dx - size.width * .18 + i * 8, c.dy + size.height * .02),
          Offset(c.dx - size.width * .16 + i * 8, c.dy + size.height * .055),
          _ink(color: const Color(0xFFC94735), width: 2.5),
        );
      }
    }
    canvas.restore();
  }

  void _paintEggAction(Canvas canvas, Size size, Offset c) {
    final t = progress.clamp(0.0, 1.0);
    final bounce = math.sin(t * math.pi * 2) * size.height * .015;
    final split = (math.sin(t * math.pi) * size.width * .04).clamp(0.0, size.width * .04);

    // Left Egg Shell Half
    canvas.save();
    canvas.translate(-split, bounce);
    canvas.drawArc(Rect.fromCenter(center: Offset(c.dx - size.width * .12, c.dy - size.height * .14),
      width: size.width * .18, height: size.height * .16), math.pi * .5, math.pi, false,
      _ink(color: const Color(0xFFF7E4C8), width: 1, style: PaintingStyle.fill));
    canvas.drawArc(Rect.fromCenter(center: Offset(c.dx - size.width * .12, c.dy - size.height * .14),
      width: size.width * .18, height: size.height * .16), math.pi * .5, math.pi, false,
      _ink(color: const Color(0xFF9D785D), width: 3.5));
    canvas.restore();

    // Right Egg Shell Half
    canvas.save();
    canvas.translate(split, -bounce);
    canvas.drawArc(Rect.fromCenter(center: Offset(c.dx + size.width * .12, c.dy - size.height * .14),
      width: size.width * .18, height: size.height * .16), -math.pi * .5, math.pi, false,
      _ink(color: const Color(0xFFF7E4C8), width: 1, style: PaintingStyle.fill));
    canvas.drawArc(Rect.fromCenter(center: Offset(c.dx + size.width * .12, c.dy - size.height * .14),
      width: size.width * .18, height: size.height * .16), -math.pi * .5, math.pi, false,
      _ink(color: const Color(0xFF9D785D), width: 3.5));
    canvas.restore();

    // Dripping Egg Yolk and Albumen Liquid Stream
    final dropY = c.dy - size.height * .08 + ((t * size.height * .14) % (size.height * .14));
    final yolkColor = _ink(color: const Color(0xFFFFB020), width: 1, style: PaintingStyle.fill);
    final whiteColor = _ink(color: const Color(0xFFFFF7E6).withValues(alpha: .75), width: 1, style: PaintingStyle.fill);

    // Translucent egg white drip stream
    canvas.drawOval(
      Rect.fromCenter(center: Offset(c.dx, dropY), width: size.width * .06, height: size.height * .08),
      whiteColor,
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(c.dx, dropY), width: size.width * .06, height: size.height * .08),
      _ink(color: const Color(0xFFE5C384), width: 1.5),
    );

    // Round yellow egg yolk
    canvas.drawCircle(Offset(c.dx, dropY + 2), size.width * .028, yolkColor);
    canvas.drawCircle(Offset(c.dx, dropY + 2), size.width * .028, _ink(color: const Color(0xFFD68A00), width: 2));
    // Yolk shine highlight
    canvas.drawCircle(Offset(c.dx - 2, dropY - 1), 2.5, _ink(color: Colors.white, width: 1, style: PaintingStyle.fill));
  }

  void _paintBurnerFlames(Canvas canvas, Size size, Offset panCenter) {
    final baseY = panCenter.dy + size.height * .19;
    final base = Rect.fromCenter(
      center: Offset(panCenter.dx, baseY),
      width: size.width * .40,
      height: size.height * .055,
    );
    canvas.drawRRect(RRect.fromRectAndRadius(base, const Radius.circular(9)),
      _ink(color: const Color(0xFF423C37), width: 1, style: PaintingStyle.fill));
    canvas.drawRRect(RRect.fromRectAndRadius(base, const Radius.circular(9)),
      _ink(color: const Color(0xFF231F1C), width: 3));

    final flick = math.sin(progress * math.pi * 6) * size.height * .008;

    for (var i = 0; i < 5; i++) {
      final x = panCenter.dx - size.width * .15 + i * size.width * .075;
      final hFlick = i.isOdd ? flick : -flick;
      final flame = Path()
        ..moveTo(x - size.width * .018, baseY + size.height * .025)
        ..quadraticBezierTo(x - size.width * .045, baseY - size.height * .035 + hFlick,
          x, baseY - size.height * .115 + hFlick)
        ..quadraticBezierTo(x + size.width * .045, baseY - size.height * .035 + hFlick,
          x + size.width * .018, baseY + size.height * .025)
        ..close();
      canvas.drawPath(flame, _ink(color: const Color(0xFFFF6D00), width: 1, style: PaintingStyle.fill));
      final core = Path()
        ..moveTo(x - size.width * .008, baseY + size.height * .02)
        ..quadraticBezierTo(x - size.width * .02, baseY - size.height * .02 + hFlick,
          x + size.width * .003, baseY - size.height * .075 + hFlick)
        ..quadraticBezierTo(x + size.width * .025, baseY - size.height * .02 + hFlick,
          x + size.width * .008, baseY + size.height * .02)
        ..close();
      canvas.drawPath(core, _ink(color: const Color(0xFFFFEB3B), width: 1, style: PaintingStyle.fill));
    }
  }

  void _paintSpatula(Canvas canvas, Size size, Offset panCenter) {
    canvas.save();
    canvas.translate(panCenter.dx, panCenter.dy);
    final stirAngle = math.sin(progress * math.pi * 2) * .18;
    canvas.rotate(stirAngle);
    canvas.translate(-panCenter.dx, -panCenter.dy);

    final start = Offset(panCenter.dx + size.width * .31, panCenter.dy - size.height * .27);
    final end = Offset(panCenter.dx + size.width * .04, panCenter.dy + size.height * .02);
    canvas.drawLine(start, end, _ink(color: const Color(0xFF5C3D29), width: 13));
    canvas.drawLine(start, end, _ink(color: const Color(0xFFD7A36B), width: 8));

    final blade = Path()
      ..moveTo(end.dx - size.width * .055, end.dy - size.height * .025)
      ..lineTo(end.dx + size.width * .055, end.dy - size.height * .045)
      ..lineTo(end.dx + size.width * .075, end.dy + size.height * .005)
      ..quadraticBezierTo(end.dx + size.width * .015, end.dy + size.height * .045,
        end.dx - size.width * .055, end.dy + size.height * .005)
      ..close();
    canvas.drawPath(blade, _ink(color: const Color(0xFFE2ECE8), width: 1, style: PaintingStyle.fill));
    canvas.drawPath(blade, _ink(width: 2.5));

    // Spatula slots/vents
    for (var i = 0; i < 3; i++) {
      final sx = end.dx - size.width * .02 + i * size.width * .02;
      canvas.drawLine(
        Offset(sx, end.dy - size.height * .015),
        Offset(sx + size.width * .008, end.dy + size.height * .015),
        _ink(color: const Color(0xFF8D9896), width: 1.5),
      );
    }
    canvas.restore();
  }

  void _paintHeatAction(Canvas canvas, Size size, Offset c) {
    // Rising steam wisps with smooth bezier animation
    final steam = _ink(color: const Color(0xFF9EAEA9).withValues(alpha: .85), width: 3);
    for (var i = 0; i < 4; i++) {
      final x = c.dx - size.width * .18 + i * size.width * .12;
      final rise = ((progress * 36 + i * 13) % 36);
      final wave = math.sin((progress * math.pi * 2) + i) * 6;
      final path = Path()
        ..moveTo(x + wave, c.dy - size.height * .18 - rise)
        ..cubicTo(x - 10 + wave, c.dy - size.height * .25 - rise,
            x + 10 + wave, c.dy - size.height * .32 - rise,
            x + wave, c.dy - size.height * .38 - rise);
      canvas.drawPath(path, steam);
    }

    // Sizzling oil popping particles around vessel
    final sizzlePaint = _ink(color: const Color(0xFFFFB74D), width: 1, style: PaintingStyle.fill);
    for (var i = 0; i < 6; i++) {
      final phase = (progress * 3 + i * .2) % 1.0;
      final angle = i * math.pi / 3 + progress * math.pi;
      final radius = size.width * (.12 + phase * .08);
      final px = c.dx + math.cos(angle) * radius;
      final py = c.dy + size.height * .04 + math.sin(angle) * radius * .4;
      canvas.drawCircle(Offset(px, py), 2.0 * (1.0 - phase), sizzlePaint);
    }
  }

  void _paintStirAction(Canvas canvas, Size size, Offset c) {
    // Swirling vortex lines inside bowl
    final vortexPaint = _ink(color: const Color(0xFFD98A48).withValues(alpha: .7), width: 2.2);
    final t = progress * math.pi * 2;
    canvas.drawArc(
      Rect.fromCenter(center: Offset(c.dx, c.dy + size.height * .06), width: size.width * .36, height: size.height * .18),
      t, 2.2, false, vortexPaint,
    );
    canvas.drawArc(
      Rect.fromCenter(center: Offset(c.dx, c.dy + size.height * .06), width: size.width * .24, height: size.height * .11),
      t + math.pi, 1.8, false, vortexPaint,
    );

    // Rotate spoon smoothly around bowl center
    canvas.save();
    canvas.translate(c.dx, c.dy + size.height * .04);
    canvas.rotate(math.sin(t) * .28);
    canvas.translate(-c.dx, -(c.dy + size.height * .04));

    final spoon = Path()
      ..moveTo(c.dx + size.width * .16, c.dy - size.height * .23)
      ..lineTo(c.dx + size.width * .02, c.dy + size.height * .04);
    canvas.drawPath(spoon, _ink(color: const Color(0xFF8D503B), width: 8));
    canvas.drawPath(spoon, _ink(width: 3));

    // Wooden spoon head
    canvas.drawOval(
      Rect.fromCenter(center: Offset(c.dx + size.width * .02, c.dy + size.height * .04), width: size.width * .09, height: size.height * .07),
      _ink(color: const Color(0xFFD7A36B), width: 1, style: PaintingStyle.fill),
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(c.dx + size.width * .02, c.dy + size.height * .04), width: size.width * .09, height: size.height * .07),
      _ink(width: 2.5),
    );
    canvas.restore();
  }

  void _paintSeasonAction(Canvas canvas, Size size, Offset c) {
    // Tilted Seasoning Shaker bottle top right
    final shakerPos = Offset(c.dx + size.width * .18, c.dy - size.height * .22);
    canvas.save();
    canvas.translate(shakerPos.dx, shakerPos.dy);
    canvas.rotate(-.55);

    final shakerBody = RRect.fromRectAndRadius(const Rect.fromLTWH(-16, -30, 32, 48), const Radius.circular(6));
    canvas.drawRRect(shakerBody, _ink(color: const Color(0xFFF0F4F8), width: 1, style: PaintingStyle.fill));
    canvas.drawRRect(shakerBody, _ink(width: 3.5));

    // Stainless shaker cap with holes
    final cap = RRect.fromRectAndRadius(const Rect.fromLTWH(-14, 18, 28, 12), const Radius.circular(3));
    canvas.drawRRect(cap, _ink(color: const Color(0xFFB0BEC5), width: 1, style: PaintingStyle.fill));
    canvas.drawRRect(cap, _ink(width: 2.5));
    canvas.restore();

    // Falling seasoning particles streaming down
    final spice = _ink(color: const Color(0xFFD35400), width: 1, style: PaintingStyle.fill);
    final salt = _ink(color: const Color(0xFFFFFFFF), width: 1, style: PaintingStyle.fill);
    final outline = _ink(color: const Color(0xFF4A3328), width: 1);

    for (var i = 0; i < 14; i++) {
      final seed = (i * 17 + 5);
      final pT = (progress * 2.5 + i * .12) % 1.0;
      final px = c.dx - size.width * .10 + (seed % 100) / 100.0 * size.width * .30;
      final py = (shakerPos.dy + size.height * .06) + pT * (size.height * .26);

      final isSalt = i.isEven;
      final pPaint = isSalt ? salt : spice;
      final r = isSalt ? 2.2 : 1.8;

      canvas.drawCircle(Offset(px, py), r, pPaint);
      canvas.drawCircle(Offset(px, py), r, outline);
    }
  }

  void _paintGentleActionAccent(Canvas canvas, Size size, Offset c) {
    final accent = _ink(color: const Color(0xFF6E8A4F), width: 3);
    canvas.drawLine(Offset(c.dx + size.width * .24, c.dy - size.height * .18),
      Offset(c.dx + size.width * .29, c.dy - size.height * .22), accent);
    canvas.drawLine(Offset(c.dx + size.width * .27, c.dy - size.height * .14),
      Offset(c.dx + size.width * .33, c.dy - size.height * .14), accent);
  }

  void _paintBowl(Canvas canvas, Size size, Offset c) {
    final bowl = Rect.fromCenter(
      center: Offset(c.dx, c.dy + size.height * .06),
      width: size.width * .58,
      height: size.height * .40,
    );
    // Outer shadow
    canvas.drawOval(bowl.shift(const Offset(3, 5)), _ink(color: const Color(0xFFDED2C0), width: 1, style: PaintingStyle.fill));
    canvas.drawOval(bowl, _ink(color: const Color(0xFFF7EFE2), width: 1, style: PaintingStyle.fill));
    canvas.drawOval(bowl, _ink(width: 4));
    // Ceramic inner rim shadow
    canvas.drawArc(
      Rect.fromCenter(center: bowl.center.translate(0, -bowl.height * .15),
        width: bowl.width * .94, height: bowl.height * .42),
      math.pi, math.pi, false, _ink(color: const Color(0xFFD8C3A5), width: 3),
    );
  }

  void _paintPan(Canvas canvas, Size size, Offset c, CookingAction sceneAction) {
    final panCenter = Offset(c.dx, c.dy + size.height * .08);
    // Burner flames behind pan for heat actions
    if (sceneAction == CookingAction.fry || sceneAction == CookingAction.boil || sceneAction == CookingAction.steam) {
      _paintBurnerFlames(canvas, size, panCenter);
    }
    final panRect = Rect.fromCenter(
      center: panCenter,
      width: size.width * .60,
      height: size.height * .36,
    );
    final handle = Path()
      ..moveTo(panRect.right - 4, panCenter.dy)
      ..lineTo(panRect.right + size.width * .18, panCenter.dy - size.height * .06)
      ..lineTo(panRect.right + size.width * .20, panCenter.dy + size.height * .015);
    canvas.drawPath(handle, _ink(color: const Color(0xFF5C3D29), width: 13));
    canvas.drawPath(handle, _ink(width: 4));

    // Metallic outer pan body
    canvas.drawOval(panRect.shift(const Offset(2, 4)), _ink(color: const Color(0xFF333839), width: 1, style: PaintingStyle.fill));
    canvas.drawOval(panRect, _ink(color: const Color(0xFF393633), width: 1, style: PaintingStyle.fill));
    canvas.drawOval(panRect, _ink(color: const Color(0xFF2E2925), width: 4));

    // Matte charcoal non-stick surface with a warm hand-sketched rim.
    canvas.drawOval(panRect.deflate(9), _ink(color: const Color(0xFF514B46), width: 2, style: PaintingStyle.fill));
    canvas.drawArc(panRect.deflate(5), math.pi * .25, math.pi * .75, false, _ink(color: const Color(0xFFD7C6AE).withValues(alpha: .75), width: 2));

    if (sceneAction == CookingAction.fry) {
      _paintSpatula(canvas, size, panCenter);
    }
    if (sceneAction == CookingAction.boil || sceneAction == CookingAction.steam) {
      _paintHeatAction(canvas, size, panCenter);
    }
  }

  void _paintPlate(Canvas canvas, Size size, Offset c) {
    final plate = Rect.fromCenter(
      center: Offset(c.dx, c.dy + size.height * .06),
      width: size.width * .62,
      height: size.height * .39,
    );
    canvas.drawOval(plate.shift(const Offset(3, 6)),
      _ink(color: const Color(0xFFDFD6C8), width: 1, style: PaintingStyle.fill));
    canvas.drawOval(plate, _ink(color: const Color(0xFFFFFFFF), width: 1, style: PaintingStyle.fill));
    canvas.drawOval(plate, _ink(width: 4));
    canvas.drawOval(plate.deflate(11), _ink(color: const Color(0xFFE5DACB), width: 2));
    // Plate ceramic sheen
    canvas.drawArc(plate.deflate(4), math.pi * .3, math.pi * .5, false, _ink(color: const Color(0xFFF0F0F0), width: 3));
  }

  void _paintSink(Canvas canvas, Size size, Offset c) {
    final basin = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(c.dx, c.dy + size.height * .07),
        width: size.width * .64,
        height: size.height * .38,
      ),
      const Radius.circular(24),
    );
    canvas.drawRRect(basin, _ink(color: const Color(0xFFDBE4E1), width: 1, style: PaintingStyle.fill));
    canvas.drawRRect(basin, _ink(width: 4));
    final faucet = Path()
      ..moveTo(c.dx - size.width * .12, basin.top - 2)
      ..lineTo(c.dx - size.width * .12, basin.top - size.height * .11)
      ..quadraticBezierTo(c.dx - size.width * .12, basin.top - size.height * .17,
        c.dx - size.width * .04, basin.top - size.height * .17)
      ..lineTo(c.dx + size.width * .04, basin.top - size.height * .17)
      ..lineTo(c.dx + size.width * .04, basin.top - size.height * .08);
    canvas.drawPath(faucet, _ink(color: const Color(0xFF8D9896), width: 7));
    canvas.drawPath(faucet, _ink(width: 3));
    final water = _ink(color: const Color(0xFF77B8C6), width: 2.5);
    for (var i = 0; i < 3; i++) {
      final x = c.dx + size.width * (.015 + i * .035);
      canvas.drawLine(Offset(x, basin.top - size.height * .08),
        Offset(x - 2, basin.top - size.height * .015), water);
    }
  }

  void _paintOvenTray(Canvas canvas, Size size, Offset c) {
    final tray = Path()
      ..moveTo(c.dx - size.width * .32, c.dy - size.height * .02)
      ..lineTo(c.dx + size.width * .24, c.dy - size.height * .16)
      ..lineTo(c.dx + size.width * .34, c.dy + size.height * .10)
      ..lineTo(c.dx - size.width * .22, c.dy + size.height * .24)
      ..close();
    canvas.drawPath(tray, _ink(color: const Color(0xFFB7B8B4), width: 1, style: PaintingStyle.fill));
    canvas.drawPath(tray, _ink(width: 4));
    for (var i = 0; i < 3; i++) {
      canvas.drawLine(
        Offset(c.dx - size.width * .20 + i * size.width * .14, c.dy + size.height * .05 - i * size.height * .035),
        Offset(c.dx - size.width * .16 + i * size.width * .14, c.dy + size.height * .12 - i * size.height * .035),
        _ink(color: const Color(0xFF888D8B), width: 1.5),
      );
    }
  }

  void _paintPouringScene(Canvas canvas, Size size, Offset c) {
    _paintBowl(canvas, size, c);
    _paintRecognisableIngredient(canvas, size, c.translate(0, size.height * .12));
    // A tilted jug and a curved stream make this scene visually different from
    // chopping or stirring, while the dotted path communicates pour direction.
    canvas.save();
    canvas.translate(c.dx - size.width * .22, c.dy - size.height * .12);
    canvas.rotate(-.42);
    final jug = RRect.fromRectAndRadius(
      const Rect.fromLTWH(-25, -35, 55, 66), const Radius.circular(9));
    canvas.drawRRect(jug, _ink(color: const Color(0xFFFFF0CF), width: 1, style: PaintingStyle.fill));
    canvas.drawRRect(jug, _ink(width: 4));
    canvas.drawLine(const Offset(27, -19), const Offset(43, -12), _ink(width: 4));
    canvas.restore();
    final stream = Path()
      ..moveTo(c.dx - size.width * .12, c.dy - size.height * .07)
      ..quadraticBezierTo(c.dx - size.width * .06, c.dy + size.height * .02,
        c.dx + size.width * .01, c.dy + size.height * .11);
    canvas.drawPath(stream, _ink(color: const Color(0xFF78B9C7), width: 4));
    final dropTravel = (progress * .15) % 1.0;
    final drop = Offset(
      c.dx - size.width * .12 + size.width * .13 * dropTravel,
      c.dy - size.height * .07 + size.height * .18 * dropTravel,
    );
    canvas.drawCircle(
      drop,
      4, _ink(color: const Color(0xFF78B9C7), style: PaintingStyle.fill),
    );
  }

  /// Draws cut pieces that match the ingredient instead of using the same
  /// tomato-red cubes for every chopping instruction. The pieces separate
  /// gradually so the user can see the whole-to-cut transition.
  void _paintChoppedPieces(
    Canvas canvas,
    Size size,
    Offset c,
    String rawIngredient,
  ) {
    final name = rawIngredient.toLowerCase();
    final isCarrot = name.contains('carrot');
    final isTomato = name.contains('tomato');
    final isOnion = name.contains('onion');
    final isGarlic = name.contains('garlic');
    final isTofu = name.contains('tofu');
    final isPotato = name.contains('potato');
    final isCucumber = name.contains('cucumber') ||
        name.contains('zucchini') || name.contains('courgette');
    final isPepper = name.contains('pepper') || name.contains('capsicum');
    final fill = isCarrot
        ? const Color(0xFFE58B35)
        : isTomato
            ? const Color(0xFFD94D3F)
            : isOnion
                ? const Color(0xFFE9D8C5)
                : isGarlic
                    ? const Color(0xFFF3E7C9)
                    : isTofu
                        ? const Color(0xFFFFF0D1)
                        : isPotato
                            ? const Color(0xFFC7A16A)
                            : isCucumber
                                ? const Color(0xFF78A65E)
                                : isPepper
                                    ? const Color(0xFFD94D3F)
                                    : const Color(0xFFD9B987);
    final fillPaint = _ink(color: fill, width: 1, style: PaintingStyle.fill);
    final outline = _ink(width: 2.1);
    final reveal = Curves.easeOutCubic.transform(
      progress.clamp(0.0, 1.0).toDouble(),
    );
    for (var i = 0; i < 5; i++) {
      final column = i % 3;
      final row = i ~/ 3;
      final stagger = (reveal * 1.35 - i * .10).clamp(0.0, 1.0).toDouble();
      if (stagger <= 0) continue;
      final separation = stagger * size.width * .035;
      final center = Offset(
        c.dx - size.width * .20 + column * size.width * .075 +
            (column - 1) * separation,
        c.dy + size.height * (.10 + row * .055 + (i.isEven ? .008 : -.006)),
      );
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate((i - 2) * .10);
      if (isCarrot || isPotato || isTofu || isPepper) {
        final rect = Rect.fromCenter(
          center: Offset.zero,
          width: size.width * (isTofu ? .052 : .045),
          height: size.height * (isTofu ? .050 : .038),
        );
        final piece = RRect.fromRectAndRadius(
          rect,
          Radius.circular(isTofu ? 3.5 : 2.5),
        );
        canvas.drawRRect(piece, fillPaint);
        canvas.drawRRect(piece, outline);
        if (isPepper) {
          canvas.drawLine(
            Offset(-rect.width * .22, -rect.height * .18),
            Offset(rect.width * .20, rect.height * .18),
            _ink(color: const Color(0xFFFFD18A), width: 1.3),
          );
        }
      } else if (isOnion || isCucumber || isTomato) {
        final oval = Rect.fromCenter(
          center: Offset.zero,
          width: size.width * .052,
          height: size.height * .032,
        );
        canvas.drawOval(oval, fillPaint);
        canvas.drawOval(oval, outline);
        final inner = isCucumber
            ? const Color(0xFFD9E9B4)
            : isTomato
                ? const Color(0xFFFFB18C)
                : const Color(0xFFF8EBDD);
        canvas.drawOval(
          oval.deflate(3),
          _ink(color: inner, width: 1.4),
        );
      } else {
        final radius = size.width * .018;
        canvas.drawCircle(Offset.zero, radius, fillPaint);
        canvas.drawCircle(Offset.zero, radius, outline);
        canvas.drawLine(
          Offset(-radius * .35, 0),
          Offset(radius * .35, 0),
          _ink(color: const Color(0xFFC8B48F), width: 1),
        );
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant CookingActionPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.action != action ||
      oldDelegate.instruction != instruction ||
      oldDelegate.ingredientName != ingredientName ||
      oldDelegate.ingredientNames.join('|') != ingredientNames.join('|') ||
      oldDelegate.ingredientQuantity != ingredientQuantity ||
      oldDelegate.ingredientUnit != ingredientUnit ||
      oldDelegate.timerSeconds != timerSeconds ||
      oldDelegate.foodState != foodState ||
      oldDelegate.overlayOnly != overlayOnly;
}

