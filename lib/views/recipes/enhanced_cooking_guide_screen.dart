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
          MediaQuery.disableAnimationsOf(context)) {
        return;
      }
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
              name.split(' ').any(
                (part) => part.length >= 4 && instruction.contains(part),
              );
        })
        .take(5)
        .toList();
  }

  String _ingredientEmoji(String name) {
    final value = name.toLowerCase();
    if (value.contains('tomato')) return '🍅';
    if (value.contains('carrot')) return '🥕';
    if (value.contains('onion')) return '🧅';
    if (value.contains('garlic')) return '🧄';
    if (value.contains('broccoli')) return '🥦';
    if (value.contains('mushroom')) return '🍄';
    if (value.contains('potato')) return '🥔';
    if (value.contains('chicken')) return '🐔';
    if (value.contains('beef')) return '🥩';
    if (value.contains('pork')) return '🥩';
    if (value.contains('fish')) return '🐟';
    if (value.contains('prawn') || value.contains('shrimp')) return '🦐';
    if (value.contains('egg')) return '🥚';
    if (value.contains('rice')) return '🍚';
    if (value.contains('noodle')) return '🍜';
    if (value.contains('bread')) return '🍞';
    if (value.contains('milk')) return '🥛';
    return '🥘';
  }

  String _guidance(CookingAction action) => switch (action) {
    CookingAction.crackEgg =>
      'Crack on a flat surface, open over the bowl and check for shell pieces.',
    CookingAction.season =>
      'Add seasoning gradually, distribute it evenly, then taste before adding more.',
    CookingAction.fry =>
      'Keep the pan at the required heat and watch the colour change shown in the animation.',
    CookingAction.chop =>
      'Use a stable board, curl your fingertips back and make even cuts.',
    CookingAction.mix =>
      'Move around the full bowl so ingredients combine evenly, including the bottom.',
    CookingAction.pour =>
      'Pour gradually and watch the amount so the mixture does not become too wet.',
    CookingAction.boil =>
      'Watch the bubbles and reduce the heat if the instruction calls for a simmer.',
    CookingAction.bake =>
      'Preheat first when required and avoid opening the oven repeatedly while cooking.',
    CookingAction.steam =>
      'Keep enough water below the steamer and avoid lifting the lid too often.',
    CookingAction.wash =>
      'Rinse thoroughly and drain excess water before moving to the next step.',
    CookingAction.serve =>
      'Plate carefully, add the final garnish and check the serving temperature.',
    CookingAction.prepare =>
      'Read the full instruction first, prepare the needed ingredients, then complete the action.',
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
      backgroundColor: const Color(0xFFFFF8EE),
      appBar: AppBar(
        backgroundColor: const Color(0xFFFFFBF5),
        surfaceTintColor: Colors.transparent,
        title: Text(widget.recipe.title, style: const TextStyle(color: Color(0xFF43251F), fontWeight: FontWeight.w900)),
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
                  LinearProgressIndicator(
                    value: value,
                    minHeight: 7,
                    backgroundColor: const Color(0xFFE8DED0),
                    color: AppColors.green,
                    borderRadius: BorderRadius.circular(10),
                  ),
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
                          backgroundColor: const Color(0xFFFFFDF7),
                          selectedColor: const Color(0xFFD9EDE0),
                          side: const BorderSide(color: Color(0xFF43251F), width: 1.3),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(13),
                          ),
                          label: Text(
                            '${entry.$1 + 1}. ${CookingActionDetector.label(entry.$2).replaceFirst('Animated action: ', '')}',
                            style: const TextStyle(
                              color: Color(0xFF43251F),
                              fontWeight: FontWeight.w800,
                            ),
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
                  if (mentioned.isNotEmpty)
                    Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEAF4ED),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: const Color(0xFFB8D4BE), width: 1.4),
                        border: Border.all(
                          color: const Color(0xFFB8D4BE),
                          width: 1.4,
                        ),
                      ),
                      child: Row(
                        children: [
                          Text(
                            _ingredientEmoji(mentioned.first.name),
                            style: const TextStyle(fontSize: 30),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Ingredient',
                                  style: TextStyle(
                                    color: AppColors.muted,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  mentioned.first.name,
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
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
                            color: const Color(0xFFFFFDF7),
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(
                              color: const Color(0xFF43251F),
                              width: 2.2,
                            ),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x1F43251F),
                                blurRadius: 0,
                                offset: Offset(3, 4),
                              ),
                            ],
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(20),
                            child: CustomPaint(
                              painter: CookingActionPainter(
                                progress: _animation.value,
                                action: _action,
                                instruction: _instruction,
                                ingredientName: mentioned.isEmpty
                                    ? null
                                    : mentioned.first.name,
                                ingredientQuantity: mentioned.isEmpty
                                    ? null
                                    : mentioned.first.quantity,
                                ingredientUnit: mentioned.isEmpty
                                    ? null
                                    : mentioned.first.unit,
                                timerSeconds: _timerTotalSeconds,
                              ),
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
                            border: Border.all(color: const Color(0xFFB8D4BE), width: 1.4),
                            border: Border.all(
                              color: const Color(0xFFB8D4BE),
                              width: 1.4,
                            ),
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
      border: Border.all(color: const Color(0xFFE8C4B1), width: 1.3),
      border: Border.all(
        color: const Color(0xFFE8C4B1),
        width: 1.3,
      ),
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
