import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../data/models/models.dart';
import '../../viewmodels/viewmodels.dart';
import '../widgets/common_widgets.dart';

class ProfileSetupScreen extends StatefulWidget {
  const ProfileSetupScreen({super.key, required this.onCompleted});

  final VoidCallback onCompleted;

  @override
  State<ProfileSetupScreen> createState() => _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends State<ProfileSetupScreen> {
  final _pageController = PageController();
  final _name = TextEditingController();
  final _customAllergies = TextEditingController();
  final _restrictions = TextEditingController();
  final _favoriteFoods = TextEditingController();
  final _dislikedFoods = TextEditingController();

  final Set<String> _allergies = {};
  final Set<String> _goals = {};
  final Set<String> _cuisines = {};
  final Set<String> _meals = {};

  bool _initialized = false;
  int _step = 0;
  String _dietaryLifestyle = 'omnivore';
  String _healthGoal = 'maintenance';
  String _spiceLevel = 'medium';
  String _oilLevel = 'medium';
  String _saltLevel = 'medium';
  int _maxPrepTime = 60;
  int _servingPreference = 2;
  int _warningDays = 3;
  bool _healthConnect = false;
  bool _dailyMealReminders = true;
  bool _notifications = true;

  static const _allergyOptions = {
    'Dairy': Icons.water_drop_outlined,
    'Peanuts': Icons.grass_outlined,
    'Gluten': Icons.bakery_dining_outlined,
    'Shellfish': Icons.set_meal_outlined,
    'Eggs': Icons.egg_alt_outlined,
    'None': Icons.block,
  };

  static const _goalOptions = {
    'eat_healthier': ('Eat Healthier', Icons.favorite_outline),
    'save_money': ('Save Money', Icons.savings_outlined),
    'reduce_waste': ('Reduce Waste', Icons.eco_outlined),
    'learn_to_cook': ('Learn to Cook', Icons.menu_book_outlined),
    'save_time': ('Save Time', Icons.schedule_outlined),
  };

  static const _cuisineOptions = [
    'Malaysian',
    'Chinese',
    'Indian',
    'Italian',
    'Japanese',
    'Korean',
    'Western',
  ];

  static const _mealOptions = [
    'breakfast',
    'lunch',
    'dinner',
    'snack',
  ];

  void _initialize(Profile profile) {
    if (_initialized) return;
    _initialized = true;
    _name.text = profile.displayName;
    final known = _allergyOptions.keys.map((item) => item.toLowerCase()).toSet();
    _allergies.addAll(
      profile.allergies.where((item) => known.contains(item.toLowerCase())),
    );
    _customAllergies.text = profile.allergies
        .where((item) => !known.contains(item.toLowerCase()))
        .join(', ');
    _restrictions.text = profile.dietaryRestrictions.join(', ');
    _favoriteFoods.text = profile.favoriteFoods.join(', ');
    _dislikedFoods.text = profile.dislikedFoods.join(', ');
    _dietaryLifestyle = profile.dietaryLifestyle;
    _goals.addAll(profile.goals);
    _cuisines.addAll(profile.preferredCuisines);
    _meals.addAll(profile.preferredMealTypes);
    _healthGoal = profile.healthGoal;
    _spiceLevel = profile.spiceLevel;
    _oilLevel = profile.oilLevel;
    _saltLevel = profile.saltLevel;
    _maxPrepTime = profile.maxPrepTime;
    _servingPreference = profile.servingPreference.clamp(1, 6).toInt();
    _warningDays = profile.expiryWarningDays;
    _healthConnect = profile.healthConnectEnabled;
    _dailyMealReminders = profile.dailyMealReminders;
    _notifications = profile.notificationEnabled;
  }

  List<String> _asList(String text) => text
      .split(',')
      .map((value) => value.trim())
      .where((value) => value.isNotEmpty)
      .toList();

  void _toggleAllergy(String value) {
    setState(() {
      if (value == 'None') {
        _allergies
          ..clear()
          ..add('None');
        return;
      }
      _allergies.remove('None');
      _allergies.contains(value)
          ? _allergies.remove(value)
          : _allergies.add(value);
    });
  }

  void _next() {
    if (_step == 0 && _name.text.trim().length < 2) {
      showError(context, 'Please enter your display name.');
      return;
    }
    setState(() => _step += 1);
    _pageController.animateToPage(
      _step,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOut,
    );
  }

  void _back() {
    setState(() => _step -= 1);
    _pageController.animateToPage(
      _step,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOut,
    );
  }

  Future<void> _finish(Profile current) async {
    final selectedAllergies = _allergies.contains('None')
        ? <String>[]
        : [
            ..._allergies,
            ..._asList(_customAllergies.text),
          ];
    final profile = current.copyWith(
      displayName: _name.text.trim(),
      favoriteFoods: _asList(_favoriteFoods.text),
      dislikedFoods: _asList(_dislikedFoods.text),
      allergies: selectedAllergies,
      dietaryRestrictions: _asList(_restrictions.text),
      dietaryLifestyle: _dietaryLifestyle,
      preferredCuisines: _cuisines.toList(),
      preferredMealTypes: _meals.toList(),
      goals: _goals.toList(),
      healthGoal: _healthGoal,
      spiceLevel: _spiceLevel,
      oilLevel: _oilLevel,
      saltLevel: _saltLevel,
      maxPrepTime: _maxPrepTime,
      servingPreference: _servingPreference,
      expiryWarningDays: _warningDays,
      healthConnectEnabled: _healthConnect,
      dailyMealReminders: _dailyMealReminders,
      notificationEnabled: _notifications,
    );
    final vm = context.read<ProfileViewModel>();
    final completed = await vm.completeOnboarding(profile);
    if (!mounted) return;
    if (completed) {
      widget.onCompleted();
    } else {
      showError(context, vm.error);
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    _name.dispose();
    _customAllergies.dispose();
    _restrictions.dispose();
    _favoriteFoods.dispose();
    _dislikedFoods.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<ProfileViewModel>();
    final profile = vm.profile;
    if (profile == null) {
      return Scaffold(
        body: Center(
          child: vm.isLoading
              ? const CircularProgressIndicator()
              : FilledButton(
                  onPressed: vm.load,
                  child: const Text('Load profile setup'),
                ),
        ),
      );
    }
    _initialize(profile);

    return Scaffold(
      appBar: AppBar(
        leading: _step == 0
            ? null
            : IconButton(
                onPressed: vm.isLoading ? null : _back,
                icon: const Icon(Icons.arrow_back),
              ),
        title: const BrandMark(compact: true),
        automaticallyImplyLeading: false,
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: List.generate(
                      3,
                      (index) => Expanded(
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          height: 2,
                          margin: EdgeInsets.only(right: index == 2 ? 0 : 8),
                          decoration: BoxDecoration(
                            color: index <= _step
                                ? AppColors.green
                                : const Color(0xFFEAEDE8),
                            borderRadius: BorderRadius.circular(20),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Step ${_step + 1} of 3',
                    textAlign: TextAlign.right,
                    style: const TextStyle(color: AppColors.muted),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: PageView(
                      controller: _pageController,
                      physics: const NeverScrollableScrollPhysics(),
                      children: [
                        _IdentityAndAllergiesStep(
                          name: _name,
                          allergies: _allergies,
                          customAllergies: _customAllergies,
                          restrictions: _restrictions,
                          favoriteFoods: _favoriteFoods,
                          dislikedFoods: _dislikedFoods,
                          dietaryLifestyle: _dietaryLifestyle,
                          onAllergyTap: _toggleAllergy,
                          onLifestyleChanged: (value) =>
                              setState(() => _dietaryLifestyle = value),
                        ),
                        _GoalsAndCookingStep(
                          goals: _goals,
                          cuisines: _cuisines,
                          meals: _meals,
                          healthGoal: _healthGoal,
                          spiceLevel: _spiceLevel,
                          oilLevel: _oilLevel,
                          saltLevel: _saltLevel,
                          maxPrepTime: _maxPrepTime,
                          onChanged: () => setState(() {}),
                          onHealthGoalChanged: (value) =>
                              setState(() => _healthGoal = value),
                          onSpiceChanged: (value) =>
                              setState(() => _spiceLevel = value),
                          onOilChanged: (value) =>
                              setState(() => _oilLevel = value),
                          onSaltChanged: (value) =>
                              setState(() => _saltLevel = value),
                          onPrepTimeChanged: (value) =>
                              setState(() => _maxPrepTime = value),
                        ),
                        _SyncAndPersonalizeStep(
                          healthConnect: _healthConnect,
                          servingPreference: _servingPreference,
                          dailyMealReminders: _dailyMealReminders,
                          notifications: _notifications,
                          warningDays: _warningDays,
                          onHealthConnectChanged: (value) =>
                              setState(() => _healthConnect = value),
                          onServingChanged: (value) =>
                              setState(() => _servingPreference = value),
                          onDailyRemindersChanged: (value) =>
                              setState(() => _dailyMealReminders = value),
                          onNotificationsChanged: (value) =>
                              setState(() => _notifications = value),
                          onWarningDaysChanged: (value) =>
                              setState(() => _warningDays = value),
                        ),
                      ],
                    ),
                  ),
                  if (vm.error != null)
                    Text(
                      vm.error!,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: vm.isLoading
                        ? null
                        : _step == 2
                            ? () => _finish(profile)
                            : _next,
                    child: Text(
                      vm.isLoading
                          ? 'Saving…'
                          : _step == 2
                              ? 'Finish Setup'
                              : 'Next',
                    ),
                  ),
                  if (_step < 2)
                    TextButton(
                      onPressed: vm.isLoading ? null : _next,
                      child: const Text('Skip for now'),
                    ),
                  if (_step == 2)
                    const Padding(
                      padding: EdgeInsets.only(top: 5),
                      child: Text(
                        'Changes can be made later in Profile settings.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.muted, fontSize: 12),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _IdentityAndAllergiesStep extends StatelessWidget {
  const _IdentityAndAllergiesStep({
    required this.name,
    required this.allergies,
    required this.customAllergies,
    required this.restrictions,
    required this.favoriteFoods,
    required this.dislikedFoods,
    required this.dietaryLifestyle,
    required this.onAllergyTap,
    required this.onLifestyleChanged,
  });

  final TextEditingController name;
  final Set<String> allergies;
  final TextEditingController customAllergies;
  final TextEditingController restrictions;
  final TextEditingController favoriteFoods;
  final TextEditingController dislikedFoods;
  final String dietaryLifestyle;
  final ValueChanged<String> onAllergyTap;
  final ValueChanged<String> onLifestyleChanged;

  @override
  Widget build(BuildContext context) => ListView(
        children: [
          const Text(
            'Tell us how you eat',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 6),
          const Text(
            'Personalize your pantry for a lifestyle tailored to you.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.muted),
          ),
          const SizedBox(height: 20),
          TextField(
            controller: name,
            decoration: const InputDecoration(
              labelText: 'Display name',
              prefixIcon: Icon(Icons.person_outline),
            ),
          ),
          const SizedBox(height: 20),
          const Text('Food Allergies',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _ProfileSetupScreenState._allergyOptions.entries
                .map((entry) => _SelectionCard(
                      icon: entry.value,
                      label: entry.key,
                      selected: allergies.contains(entry.key),
                      onTap: () => onAllergyTap(entry.key),
                    ))
                .toList(),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: customAllergies,
            decoration: const InputDecoration(
              labelText: 'Other allergies',
              helperText: 'Separate values with commas',
            ),
          ),
          const SizedBox(height: 20),
          const Text('Dietary Identity',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [
            ChoiceChip(label: const Text('Omnivore'), selected: dietaryLifestyle == 'omnivore',
              onSelected: (_) => onLifestyleChanged('omnivore'),
              selectedColor: const Color(0xFFDDF2E3), backgroundColor: const Color(0xFFF3F4F1),
              checkmarkColor: const Color(0xFF176B3A), side: BorderSide.none, shape: const StadiumBorder(),
              labelStyle: TextStyle(color: dietaryLifestyle == 'omnivore' ? const Color(0xFF176B3A) : const Color(0xFF525B53))),
            ChoiceChip(label: const Text('Vegetarian'), selected: dietaryLifestyle == 'vegetarian',
              onSelected: (_) => onLifestyleChanged('vegetarian'),
              selectedColor: const Color(0xFFDDF2E3), backgroundColor: const Color(0xFFF3F4F1),
              checkmarkColor: const Color(0xFF176B3A), side: BorderSide.none, shape: const StadiumBorder(),
              labelStyle: TextStyle(color: dietaryLifestyle == 'vegetarian' ? const Color(0xFF176B3A) : const Color(0xFF525B53))),
          ]),
          const SizedBox(height: 14),
          TextField(
            controller: restrictions,
            decoration: const InputDecoration(
              labelText: 'Other dietary restrictions',
              helperText: 'Example: halal, vegan, gluten-free',
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: favoriteFoods,
            decoration: const InputDecoration(
              labelText: 'Favorite foods',
              prefixIcon: Icon(Icons.favorite_border),
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: dislikedFoods,
            decoration: const InputDecoration(
              labelText: 'Foods you dislike',
              prefixIcon: Icon(Icons.thumb_down_alt_outlined),
            ),
          ),
        ],
      );
}

class _GoalsAndCookingStep extends StatelessWidget {
  const _GoalsAndCookingStep({
    required this.goals,
    required this.cuisines,
    required this.meals,
    required this.healthGoal,
    required this.spiceLevel,
    required this.oilLevel,
    required this.saltLevel,
    required this.maxPrepTime,
    required this.onChanged,
    required this.onHealthGoalChanged,
    required this.onSpiceChanged,
    required this.onOilChanged,
    required this.onSaltChanged,
    required this.onPrepTimeChanged,
  });

  final Set<String> goals;
  final Set<String> cuisines;
  final Set<String> meals;
  final String healthGoal;
  final String spiceLevel;
  final String oilLevel;
  final String saltLevel;
  final int maxPrepTime;
  final VoidCallback onChanged;
  final ValueChanged<String> onHealthGoalChanged;
  final ValueChanged<String> onSpiceChanged;
  final ValueChanged<String> onOilChanged;
  final ValueChanged<String> onSaltChanged;
  final ValueChanged<int> onPrepTimeChanged;

  @override
  Widget build(BuildContext context) => ListView(
        children: [
          const Text(
            'What are your goals?',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 6),
          const Text(
            'Select all that apply to customize your experience.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.muted),
          ),
          const SizedBox(height: 20),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _ProfileSetupScreenState._goalOptions.entries
                .map((entry) => _GoalCard(
                      icon: entry.value.$2,
                      label: entry.value.$1,
                      selected: goals.contains(entry.key),
                      onTap: () {
                        goals.contains(entry.key)
                            ? goals.remove(entry.key)
                            : goals.add(entry.key);
                        onChanged();
                      },
                    ))
                .toList(),
          ),
          const SizedBox(height: 12),
          const Text('Primary health goal', style: TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: const {
              'maintenance': 'Maintain health',
              'weight_loss': 'Eat healthier',
              'muscle_gain': 'Gain muscle',
              'low_fat': 'Lower fat intake',
            }.entries.map((entry) => ChoiceChip(
              label: Text(entry.value),
              selected: healthGoal == entry.key,
              onSelected: (_) => onHealthGoalChanged(entry.key),
              selectedColor: const Color(0xFFDDF2E3),
              backgroundColor: const Color(0xFFF3F4F1),
              checkmarkColor: const Color(0xFF176B3A),
              side: BorderSide.none,
              shape: const StadiumBorder(),
              labelStyle: TextStyle(color: healthGoal == entry.key ? const Color(0xFF176B3A) : const Color(0xFF525B53)),
            )).toList(),
          ),
          const SizedBox(height: 20),
          const Text('Cooking Preferences',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
          const SizedBox(height: 10),
          _PreferenceLevel(
            label: 'Spice',
            value: spiceLevel,
            icon: Icons.local_fire_department_outlined,
            options: const {
              'mild': 'Mild',
              'medium': 'Medium',
              'hot': 'Hot',
            },
            onChanged: onSpiceChanged,
          ),
          _PreferenceLevel(
            label: 'Oil',
            value: oilLevel,
            icon: Icons.opacity_outlined,
            options: const {
              'low': 'Low',
              'medium': 'Medium',
              'high': 'High',
            },
            onChanged: onOilChanged,
          ),
          _PreferenceLevel(
            label: 'Salt',
            value: saltLevel,
            icon: Icons.grain,
            options: const {
              'low': 'Low',
              'medium': 'Medium',
              'high': 'High',
            },
            onChanged: onSaltChanged,
          ),
          const SizedBox(height: 10),
          const Text('Maximum cooking time', style: TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: const {
              20: '20 min',
              30: '30 min',
              45: '45 min',
              60: '60 min',
              90: '90 min',
            }.entries.map((entry) => ChoiceChip(
              label: Text(entry.value),
              selected: maxPrepTime == entry.key,
              onSelected: (_) => onPrepTimeChanged(entry.key),
              selectedColor: const Color(0xFFDDF2E3),
              backgroundColor: const Color(0xFFF3F4F1),
              checkmarkColor: const Color(0xFF176B3A),
              side: BorderSide.none,
              shape: const StadiumBorder(),
              labelStyle: TextStyle(color: maxPrepTime == entry.key ? const Color(0xFF176B3A) : const Color(0xFF525B53)),
            )).toList(),
          ),
          const SizedBox(height: 20),
          const Text('Preferred cuisines',
              style: TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: _ProfileSetupScreenState._cuisineOptions.map((value) {
              return FilterChip(
                shape: const StadiumBorder(),
                side: BorderSide.none,
                backgroundColor: const Color(0xFFF3F4F1),
                selectedColor: const Color(0xFFDDF2E3),
                checkmarkColor: const Color(0xFF176B3A),
                labelStyle: TextStyle(color: cuisines.contains(value) ? const Color(0xFF176B3A) : const Color(0xFF525B53), fontWeight: FontWeight.w600),
                label: Text(value),
                selected: cuisines.contains(value),
                onSelected: (selected) {
                  selected ? cuisines.add(value) : cuisines.remove(value);
                  onChanged();
                },
              );
            }).toList(),
          ),
          const SizedBox(height: 18),
          const Text('Preferred meal types',
              style: TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: _ProfileSetupScreenState._mealOptions.map((value) {
              return FilterChip(
                shape: const StadiumBorder(),
                side: BorderSide.none,
                backgroundColor: const Color(0xFFF3F4F1),
                selectedColor: const Color(0xFFDDF2E3),
                checkmarkColor: const Color(0xFF176B3A),
                labelStyle: TextStyle(color: meals.contains(value) ? const Color(0xFF176B3A) : const Color(0xFF525B53), fontWeight: FontWeight.w600),
                label: Text(value[0].toUpperCase() + value.substring(1)),
                selected: meals.contains(value),
                onSelected: (selected) {
                  selected ? meals.add(value) : meals.remove(value);
                  onChanged();
                },
              );
            }).toList(),
          ),
        ],
      );
}

class _SyncAndPersonalizeStep extends StatelessWidget {
  const _SyncAndPersonalizeStep({
    required this.healthConnect,
    required this.servingPreference,
    required this.dailyMealReminders,
    required this.notifications,
    required this.warningDays,
    required this.onHealthConnectChanged,
    required this.onServingChanged,
    required this.onDailyRemindersChanged,
    required this.onNotificationsChanged,
    required this.onWarningDaysChanged,
  });

  final bool healthConnect;
  final int servingPreference;
  final bool dailyMealReminders;
  final bool notifications;
  final int warningDays;
  final ValueChanged<bool> onHealthConnectChanged;
  final ValueChanged<int> onServingChanged;
  final ValueChanged<bool> onDailyRemindersChanged;
  final ValueChanged<bool> onNotificationsChanged;
  final ValueChanged<int> onWarningDaysChanged;

  @override
  Widget build(BuildContext context) => ListView(
        children: [
          const Text(
            'Sync & Personalize',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 18),
          Card(
            child: SwitchListTile(
              value: healthConnect,
              onChanged: onHealthConnectChanged,
              secondary: const Icon(Icons.favorite_outline,
                  color: AppColors.primary),
              title: const Text('Health Connect',
                  style: TextStyle(fontWeight: FontWeight.w900)),
              subtitle:
                  const Text('Sync activity for tailored nutrition.'),
            ),
          ),
          const SizedBox(height: 18),
          const Text('Household Size',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
          const SizedBox(height: 5),
          Center(
            child: Text(
              servingPreference == 6
                  ? '6+ People'
                  : '$servingPreference ${servingPreference == 1 ? 'Person' : 'People'}',
              style: const TextStyle(
                  color: AppColors.primary,
                  fontSize: 18,
                  fontWeight: FontWeight.w900),
            ),
          ),
          Slider(
            value: servingPreference.toDouble(),
            min: 1,
            max: 6,
            divisions: 5,
            label: servingPreference == 6 ? '6+' : '$servingPreference',
            onChanged: (value) => onServingChanged(value.round()),
          ),
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('1'),
              Text('2'),
              Text('3'),
              Text('4'),
              Text('5'),
              Text('6+'),
            ],
          ),
          const SizedBox(height: 22),
          const Text('Notification Preferences',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  value: dailyMealReminders,
                  onChanged: onDailyRemindersChanged,
                  secondary: const Icon(Icons.restaurant_menu),
                  title: const Text('Daily Meal Reminders'),
                ),
                const Divider(height: 1),
                SwitchListTile(
                  value: notifications,
                  onChanged: onNotificationsChanged,
                  secondary: const Icon(Icons.notifications_active_outlined),
                  title: const Text('Expiring Item Alerts'),
                ),
                if (notifications)
                  ListTile(
                    title: const Text('Warn me before food expires'),
                    subtitle: Slider(
                      value: warningDays.toDouble(),
                      min: 1,
                      max: 14,
                      divisions: 13,
                      label: '$warningDays days',
                      onChanged: (value) =>
                          onWarningDaysChanged(value.round()),
                    ),
                    trailing: Text('$warningDays days'),
                  ),
              ],
            ),
          ),
        ],
      );
}

class _SelectionCard extends StatelessWidget {
  const _SelectionCard({required this.icon, required this.label, required this.selected, required this.onTap});
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ChoiceChip(
    avatar: Icon(icon, size: 17, color: selected ? const Color(0xFF176B3A) : AppColors.muted),
    label: Text(label),
    selected: selected,
    onSelected: (_) => onTap(),
    showCheckmark: true,
    checkmarkColor: const Color(0xFF176B3A),
    selectedColor: const Color(0xFFDDF2E3),
    backgroundColor: const Color(0xFFF3F4F1),
    side: BorderSide.none,
    shape: const StadiumBorder(),
    labelStyle: TextStyle(color: selected ? const Color(0xFF176B3A) : const Color(0xFF525B53), fontWeight: FontWeight.w600),
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
  );
}

class _GoalCard extends StatelessWidget {
  const _GoalCard({required this.icon, required this.label, required this.selected, required this.onTap});
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ChoiceChip(
    avatar: Icon(icon, size: 17, color: selected ? const Color(0xFF176B3A) : AppColors.muted),
    label: Text(label),
    selected: selected,
    onSelected: (_) => onTap(),
    showCheckmark: true,
    checkmarkColor: const Color(0xFF176B3A),
    selectedColor: const Color(0xFFDDF2E3),
    backgroundColor: const Color(0xFFF3F4F1),
    side: BorderSide.none,
    shape: const StadiumBorder(),
    labelStyle: TextStyle(color: selected ? const Color(0xFF176B3A) : const Color(0xFF525B53), fontWeight: FontWeight.w600),
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
  );
}

class _PreferenceLevel extends StatelessWidget {
  const _PreferenceLevel({
    required this.label,
    required this.value,
    required this.icon,
    required this.options,
    required this.onChanged,
  });

  final String label;
  final String value;
  final IconData icon;
  final Map<String, String> options;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(
          children: [
            SizedBox(
              width: 78,
              child: Row(
                children: [
                  Icon(icon, size: 19, color: AppColors.primary),
                  const SizedBox(width: 6),
                  Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
                ],
              ),
            ),
            Expanded(
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: options.entries.map((entry) => ChoiceChip(
                  label: Text(entry.value),
                  selected: value == entry.key,
                  onSelected: (_) => onChanged(entry.key),
                  selectedColor: const Color(0xFFDDF2E3),
                  backgroundColor: const Color(0xFFF3F4F1),
                  checkmarkColor: const Color(0xFF176B3A),
                  side: BorderSide.none,
                  shape: const StadiumBorder(),
                  labelStyle: TextStyle(color: value == entry.key ? const Color(0xFF176B3A) : const Color(0xFF525B53)),
                )).toList(),
              ),
            ),

          ],
        ),
      );
}
