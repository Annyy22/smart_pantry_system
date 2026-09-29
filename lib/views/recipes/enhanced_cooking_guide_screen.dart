import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../data/models/models.dart';
import 'cooking_guide_screen.dart';

class EnhancedCookingGuideScreen extends StatefulWidget {
  const EnhancedCookingGuideScreen({required this.recipe, super.key});

  final Recipe recipe;

  @override
  State<EnhancedCookingGuideScreen> createState() =>
      _EnhancedCookingGuideScreenState();
}

class _EnhancedCookingGuideScreenState extends State<EnhancedCookingGuideScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animation;
  final Set<int> _completed = {};
  Timer? _timer;
  Timer? _actionTimer;
  int _step = 0;
  int _actionIndex = 0;
  int? _timerTotalSeconds;
  int? _timerRemainingSeconds;
  bool _timerRunning = false;

  @override
  void initState() {
    super.initState();
    _animation = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat();
    _prepareTimer();
    _actionTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!mounted ||
          widget.recipe.instructions.isEmpty ||
          _actions.length < 2 ||
          MediaQuery.disableAnimationsOf(context))
        return;
      setState(() => _actionIndex = (_actionIndex + 1) % _actions.length);
      _animation
        ..reset()
        ..repeat();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _animation.dispose();
    _actionTimer?.cancel();
    super.dispose();
  }

  String get _instruction => widget.recipe.instructions[_step];
  List<CookingAction> get _actions =>
      CookingActionDetector.detectAll(_instruction);
  CookingAction get _action =>
      _actions[_actionIndex.clamp(0, _actions.length - 1)];

  Duration? _durationFor(String instruction) {
    final text = instruction.toLowerCase();
    final match = RegExp(
      r'(\d+(?:\.\d+)?)\s*(seconds?|secs?|minutes?|mins?|hours?|hrs?|秒钟?|分钟|小时)',
    ).firstMatch(text);
    if (match == null) return null;
    final amount = double.tryParse(match.group(1) ?? '');
    if (amount == null) return null;
    final unit = match.group(2) ?? '';
    final seconds = (unit.startsWith('h') || unit == '小时')
        ? (amount * 3600).round()
        : (unit.startsWith('m') || unit == '分钟')
        ? (amount * 60).round()
        : amount.round();
    return Duration(seconds: seconds.clamp(1, 86400));
  }

  void _prepareTimer() {
    _timer?.cancel();
    _timerRunning = false;
    final duration = widget.recipe.instructions.isEmpty
        ? null
        : _durationFor(widget.recipe.instructions[_step]);
    _timerTotalSeconds = duration?.inSeconds;
    _timerRemainingSeconds = duration?.inSeconds;
  }

  void _startTimer() {
    final total = _timerTotalSeconds;
    if (total == null) return;
    if ((_timerRemainingSeconds ?? 0) <= 0) {
      setState(() => _timerRemainingSeconds = total);
    }
    _timer?.cancel();
    setState(() => _timerRunning = true);
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      final next = (_timerRemainingSeconds ?? 0) - 1;
      if (next <= 0) {
        timer.cancel();
        setState(() {
          _timerRemainingSeconds = 0;
          _timerRunning = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Timer finished. Check the food before marking this step complete.',
            ),
          ),
        );
      } else {
        setState(() => _timerRemainingSeconds = next);
      }
    });
  }

  void _pauseTimer() {
    _timer?.cancel();
    setState(() => _timerRunning = false);
  }

  void _resetTimer() {
    _timer?.cancel();
    setState(() {
      _timerRunning = false;
      _timerRemainingSeconds = _timerTotalSeconds;
    });
  }

  void _goTo(int index) {
    if (widget.recipe.instructions.isEmpty) return;
    _timer?.cancel();
    setState(() {
      _step = index.clamp(0, widget.recipe.instructions.length - 1).toInt();
      _actionIndex = 0;
      _prepareTimer();
    });
    _animation
      ..reset()
      ..repeat();
  }

  List<RecipeIngredient> get _mentionedIngredients {
    final instruction = _instruction.toLowerCase();
    return widget.recipe.ingredients
        .where((ingredient) {
          final name = ingredient.name.trim().toLowerCase();
          if (name.isEmpty) return false;
          return instruction.contains(name) ||
              name
                  .split(' ')
                  .any(
                    (part) => part.length >= 4 && instruction.contains(part),
                  );
        })
        .take(5)
        .toList();
  }

  String _guidance(CookingAction action) => switch (action) {
    CookingAction.crackEgg =>
      'Crack on a flat surface, open over the bowl and check for shell pieces.',
    CookingAction.season => 'Add seasoning gradually, distribute it evenly, then taste before adding more.',
    CookingAction.fry => 'Keep the pan at the required heat and watch the colour change shown in the animation.',
    CookingAction.chop =>
      'Use a stable board, curl your fingertips back and make even cuts.',
    CookingAction.mix => 'Move around the full bowl so ingredients combine evenly, including the bottom.',
    CookingAction.pour => 'Pour gradually and watch the amount so the mixture does not become too wet.',
    CookingAction.boil => 'Watch the bubbles and reduce the heat if the instruction calls for a simmer.',
    CookingAction.bake => 'Preheat first when required and avoid opening the oven repeatedly while cooking.',
    CookingAction.steam => 'Keep enough water below the steamer and avoid lifting the lid too often.',
    CookingAction.wash =>
      'Rinse thoroughly and drain excess water before moving to the next step.',
    CookingAction.serve => 'Plate carefully, add the final garnish and check the serving temperature.',
    CookingAction.prepare => 'Read the full instruction first, prepare the needed ingredients, then complete the action.',
  };

  String _formatTimer(int seconds) {
    final minutes = seconds ~/ 60;
    final remainder = seconds.remainder(60);
    return '${minutes.toString().padLeft(2, '0')}:${remainder.toString().padLeft(2, '0')}';
  }

  Future<void> _completeGuide() async {
    setState(() => _completed.add(_step));
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        child: Padding(
          padding: const EdgeInsets.all(26),
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: .5, end: 1),
            duration: const Duration(milliseconds: 650),
            curve: Curves.elasticOut,
            builder: (context, scale, child) =>
                Transform.scale(scale: scale, child: child),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CircleAvatar(
                  radius: 44,
                  backgroundColor: Color(0xFFE3F2E8),
                  foregroundColor: AppColors.green,
                  child: Icon(Icons.celebration, size: 46),
                ),
                const SizedBox(height: 18),
                const Text(
                  'Cooking guide complete!',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 23, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 8),
                Text(
                  'You completed all ${widget.recipe.instructions.length} guided steps for ${widget.recipe.title}.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppColors.muted, height: 1.4),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () => Navigator.pop(dialogContext),
                    icon: const Icon(Icons.check),
                    label: const Text('Finish'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (mounted) Navigator.pop(context);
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

    final mentioned = _mentionedIngredients;
    final complete = _completed.contains(_step);
    final progress = (_step + 1) / instructions.length;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.recipe.title),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Center(
              child: Text(
                '${_completed.length}/${instructions.length} done',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: progress),
              duration: const Duration(milliseconds: 450),
              builder: (_, value, __) =>
                  LinearProgressIndicator(value: value, minHeight: 6),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(18, 18, 18, 120),
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: complete
                              ? const Color(0xFFE3F2E8)
                              : const Color(0xFFFFF0E6),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            AnimatedSwitcher(
                              duration: const Duration(milliseconds: 250),
                              child: Icon(
                                complete
                                    ? Icons.check_circle
                                    : Icons.play_circle_outline,
                                key: ValueKey(complete),
                                size: 18,
                                color: complete
                                    ? AppColors.green
                                    : AppColors.primary,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'Step ${_step + 1} of ${instructions.length}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Spacer(),
                      IconButton.filledTonal(
                        tooltip: 'Replay animation',
                        onPressed: () {
                          _animation
                            ..reset()
                            ..repeat();
                        },
                        icon: const Icon(Icons.replay),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      for (final entry in _actions.indexed)
                        ChoiceChip(
                          label: Text(
                            '${entry.$1 + 1}. ${CookingActionDetector.label(entry.$2).replaceFirst('Animated action: ', '')}',
                          ),
                          selected: _actionIndex == entry.$1,
                          onSelected: (_) {
                            setState(() => _actionIndex = entry.$1);
                            _animation
                              ..reset()
                              ..repeat();
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  AnimatedBuilder(
                    animation: _animation,
                    builder: (context, _) {
                      final pulse =
                          .97 +
                          .03 * math.sin(_animation.value * math.pi * 2).abs();
                      return Transform.scale(
                        scale: pulse,
                        child: Container(
                          height: 310,
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFF4EC),
                            borderRadius: BorderRadius.circular(28),
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.primary.withValues(alpha: .08),
                                blurRadius: 18,
                                offset: const Offset(0, 7),
                              ),
                            ],
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(28),
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                CustomPaint(
                                  painter: CookingActionPainter(
                                    progress: _animation.value,
                                    action: _action,
                                    instruction: _instruction,
                                  ),
                                ),
                                Positioned(
                                  left: 18,
                                  bottom: 18,
                                  child: AnimatedTeachingMascot(
                                    action: _action,
                                    progress: _animation.value,
                                  ),
                                ),
                                Positioned(
                                  left: 14,
                                  top: 14,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(
                                        alpha: .94,
                                      ),
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                    child: Row(
                                      children: [
                                        const Icon(
                                          Icons.animation,
                                          size: 17,
                                          color: AppColors.primary,
                                        ),
                                        const SizedBox(width: 5),
                                        Text(
                                          CookingActionDetector.label(_action)
                                              .replaceFirst(
                                                'Animated action: ',
                                                '',
                                              ),
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 11,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 20),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 380),
                    transitionBuilder: (child, animation) => FadeTransition(
                      opacity: animation,
                      child: SlideTransition(
                        position: Tween<Offset>(
                          begin: const Offset(.08, 0),
                          end: Offset.zero,
                        ).animate(animation),
                        child: child,
                      ),
                    ),
                    child: Column(
                      key: ValueKey(_step),
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _instruction,
                          style: Theme.of(context).textTheme.headlineSmall
                              ?.copyWith(
                                fontWeight: FontWeight.w900,
                                height: 1.35,
                              ),
                        ),
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.all(13),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEAF4ED),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(
                                Icons.tips_and_updates_outlined,
                                color: AppColors.green,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  _guidance(_action),
                                  style: const TextStyle(height: 1.35),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (mentioned.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    const Text(
                      'Ingredients in this step',
                      style: TextStyle(fontWeight: FontWeight.w900),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 7,
                      runSpacing: 7,
                      children: [
                        for (final ingredient in mentioned)
                          Chip(
                            avatar: const Icon(Icons.restaurant, size: 16),
                            label: Text(ingredient.name),
                          ),
                      ],
                    ),
                  ],
                  if (_timerTotalSeconds != null) ...[
                    const SizedBox(height: 16),
                    _TimerPanel(
                      display: _formatTimer(_timerRemainingSeconds ?? 0),
                      running: _timerRunning,
                      complete: (_timerRemainingSeconds ?? 1) == 0,
                      onStartPause: _timerRunning ? _pauseTimer : _startTimer,
                      onReset: _resetTimer,
                    ),
                  ],
                  const SizedBox(height: 18),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 300),
                    child: complete
                        ? Container(
                            key: const ValueKey('complete'),
                            padding: const EdgeInsets.all(13),
                            decoration: BoxDecoration(
                              color: const Color(0xFFE3F2E8),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: const Row(
                              children: [
                                Icon(
                                  Icons.check_circle,
                                  color: AppColors.green,
                                ),
                                SizedBox(width: 9),
                                Expanded(
                                  child: Text(
                                    'Step completed — continue when you are ready.',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          )
                        : SizedBox(
                            key: const ValueKey('mark'),
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              onPressed: () =>
                                  setState(() => _completed.add(_step)),
                              icon: const Icon(Icons.check_circle_outline),
                              label: const Text('Mark this step complete'),
                            ),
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
                    ? _completeGuide
                    : () {
                        setState(() => _completed.add(_step));
                        _goTo(_step + 1);
                      },
                icon: Icon(
                  _step == instructions.length - 1
                      ? Icons.celebration
                      : Icons.arrow_forward,
                ),
                label: Text(
                  _step == instructions.length - 1 ? 'Finish' : 'Next step',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class AnimatedTeachingMascot extends StatelessWidget {
  const AnimatedTeachingMascot({
    required this.action,
    required this.progress,
    super.key,
  });

  final CookingAction action;
  final double progress;

  @override
  Widget build(BuildContext context) {
    final bounce = math.sin(progress * math.pi * 2).abs() * 4;
    final message = switch (action) {
      CookingAction.crackEgg => 'Tap-tap! Crack it gently.',
      CookingAction.season => 'Shake, shake! Add a little.',
      CookingAction.fry => 'Watch it sizzle!',
      CookingAction.chop => 'Slow cuts. Fingers safe!',
      CookingAction.mix => 'Stir round and round!',
      CookingAction.pour => 'Pour slowly. Great!',
      CookingAction.boil => 'Bubble, bubble! Watch the heat.',
      CookingAction.bake => 'Into the oven. Nice and steady!',
      CookingAction.steam => 'Let the steam do the work.',
      CookingAction.wash => 'Rinse it clean!',
      CookingAction.serve => 'Almost done! Plate it nicely.',
      CookingAction.prepare => 'Ready? Let\'s do it together!',
    };

    return Transform.translate(
      offset: Offset(0, -bounce),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Container(
            constraints: const BoxConstraints(maxWidth: 190),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: AppColors.primary.withValues(alpha: .18),
                width: 2,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: .08),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Text(
              message,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                height: 1.2,
              ),
            ),
          ),
          const SizedBox(width: 7),
          CustomPaint(
            size: const Size(58, 72),
            painter: _TeachingMascotPainter(
              progress: progress,
              action: action,
            ),
          ),
        ],
      ),
    );
  }
}

class _TeachingMascotPainter extends CustomPainter {
  const _TeachingMascotPainter({
    required this.progress,
    required this.action,
  });

  final double progress;
  final CookingAction action;

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final bob = math.sin(progress * math.pi * 2) * 2;
    final outline = Paint()
      ..color = const Color(0xFF4E342E)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;

    final fill = Paint()
      ..color = const Color(0xFFFFCC80)
      ..style = PaintingStyle.fill;

    canvas.drawCircle(Offset(cx, 22 + bob), 17, fill);
    canvas.drawCircle(Offset(cx, 22 + bob), 17, outline);

    // Friendly face.
    canvas.drawCircle(Offset(cx - 6, 20 + bob), 2, outline);
    canvas.drawCircle(Offset(cx + 6, 20 + bob), 2, outline);
    canvas.drawArc(
      Rect.fromCenter(
        center: Offset(cx, 25 + bob),
        width: 12,
        height: 8,
      ),
      0,
      math.pi,
      false,
      outline,
    );

    final body = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(cx, 52 + bob),
        width: 28,
        height: 28,
      ),
      const Radius.circular(9),
    );
    canvas.drawRRect(
      body,
      Paint()..color = const Color(0xFF81C784),
    );
    canvas.drawRRect(body, outline);

    // Point toward the animated action to reinforce "watch me".
    final handY = 49 + bob;
    canvas.drawLine(
      Offset(cx - 10, handY),
      Offset(cx - 25, handY - 13),
      outline,
    );
    canvas.drawCircle(
      Offset(cx - 27, handY - 15),
      4,
      Paint()..color = const Color(0xFFFFCC80),
    );

    // Tiny action badge changes with the current cooking action.
    final badge = switch (action) {
      CookingAction.crackEgg => Icons.egg_alt,
      CookingAction.season => Icons.grain,
      CookingAction.fry => Icons.local_fire_department,
      CookingAction.chop => Icons.content_cut,
      CookingAction.mix => Icons.rotate_right,
      CookingAction.pour => Icons.water_drop,
      CookingAction.boil => Icons.bubble_chart,
      CookingAction.bake => Icons.local_fire_department,
      CookingAction.steam => Icons.cloud,
      CookingAction.wash => Icons.water,
      CookingAction.serve => Icons.restaurant,
      CookingAction.prepare => Icons.lightbulb,
    };

    final badgePaint = Paint()..color = Colors.white;
    canvas.drawCircle(Offset(cx + 19, 43 + bob), 9, badgePaint);
    // Paint the icon using a small text glyph so the mascot remains asset-free.
    final painter = TextPainter(
      text: TextSpan(
        text: String.fromCharCode(badge.codePoint),
        style: TextStyle(
          fontSize: 12,
          fontFamily: badge.fontFamily,
          package: badge.fontPackage,
          color: AppColors.primary,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(canvas, Offset(cx + 19 - painter.width / 2, 43 + bob - painter.height / 2));
  }

  @override
  bool shouldRepaint(covariant _TeachingMascotPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.action != action;
}

class _TimerPanel extends StatelessWidget {
  const _TimerPanel({
    required this.display,
    required this.running,
    required this.complete,
    required this.onStartPause,
    required this.onReset,
  });

  final String display;
  final bool running;
  final bool complete;
  final VoidCallback onStartPause;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: const Color(0xFFFFF2EA),
      borderRadius: BorderRadius.circular(18),
    ),
    child: Row(
      children: [
        CircleAvatar(
          backgroundColor: Colors.white,
          foregroundColor: complete ? AppColors.green : AppColors.primary,
          child: Icon(complete ? Icons.check : Icons.timer_outlined),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                complete ? 'Timer complete' : 'Step timer',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              Text(
                display,
                style: const TextStyle(
                  fontSize: 23,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
        ),
        IconButton.filledTonal(
          tooltip: running ? 'Pause timer' : 'Start timer',
          onPressed: onStartPause,
          icon: Icon(running ? Icons.pause : Icons.play_arrow),
        ),
        IconButton(
          tooltip: 'Reset timer',
          onPressed: onReset,
          icon: const Icon(Icons.replay),
        ),
      ],
    ),
  );
}
