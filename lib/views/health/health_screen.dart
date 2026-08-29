import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../viewmodels/viewmodels.dart';
import '../widgets/common_widgets.dart';

class HealthScreen extends StatelessWidget {
  const HealthScreen({super.key});

  Future<void> _addRecord(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _HealthRecordEditor(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<HealthViewModel>();
    final profile = context.watch<ProfileViewModel>().profile;
    return Scaffold(
      appBar: AppBar(title: const Text('Health Dashboard')),
      body: RefreshIndicator(
        onRefresh: vm.load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 100),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    Row(
                      children: [
                        const CircleAvatar(
                          radius: 28,
                          backgroundColor: Color(0xFFE4F3E8),
                          child: Icon(Icons.favorite, color: AppColors.green),
                        ),
                        const SizedBox(width: 14),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Health Connect',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                'Optional health-aware recommendations',
                                style: TextStyle(
                                  color: AppColors.muted,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Switch(
                          value: profile?.healthConnectEnabled ?? false,
                          onChanged: (value) async {
                            final ok = await vm.setConnection(value);
                            if (!context.mounted) return;
                            if (ok) {
                              await context.read<ProfileViewModel>().load();
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    value
                                        ? 'Health Connect authorised and synchronised.'
                                        : 'Health Connect disconnected.',
                                  ),
                                ),
                              );
                            } else {
                              showError(context, vm.error);
                            }
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'The app requests permission before reading steps, active calories, heart rate and sleep. Manual entry remains available when access is unavailable or denied.',
                      style: TextStyle(color: AppColors.muted, height: 1.4),
                    ),
                    if (profile?.healthConnectEnabled == true) ...[
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: vm.isLoading
                            ? null
                            : () async {
                                final ok = await vm.sync();
                                if (!context.mounted) return;
                                if (ok) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'Health data synchronised.',
                                      ),
                                    ),
                                  );
                                } else {
                                  showError(context, vm.error);
                                }
                              },
                        icon: const Icon(Icons.sync),
                        label: const Text('Sync last 24 hours'),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            const SectionTitle('Recent health data'),
            const SizedBox(height: 10),
            if (vm.records.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    'No health records yet. Add manual activity data to support health-aware recommendations.',
                  ),
                ),
              )
            else
              ...vm.records.map(
                (record) => Padding(
                  padding: const EdgeInsets.only(bottom: 9),
                  child: Card(
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: AppColors.peach,
                        child: Icon(
                          _icon(record.type),
                          color: AppColors.primary,
                        ),
                      ),
                      title: Text(
                        _label(record.type),
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      subtitle: Text(
                        '${record.recordedAt.day}/${record.recordedAt.month}/${record.recordedAt.year} • ${record.source}',
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '${quantityLabel(record.value)} ${record.unit}',
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                          IconButton(
                            onPressed: () => vm.delete(record.id),
                            icon: const Icon(Icons.delete_outline),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _addRecord(context),
        icon: const Icon(Icons.add),
        label: const Text('Add activity'),
      ),
    );
  }

  static IconData _icon(String type) => switch (type) {
    'steps' => Icons.directions_walk,
    'calories_burned' => Icons.local_fire_department,
    'heart_rate' => Icons.favorite,
    'sleep' => Icons.bedtime,
    'weight' => Icons.monitor_weight_outlined,
    _ => Icons.fitness_center,
  };

  static String _label(String type) => type
      .split('_')
      .map((word) => '${word[0].toUpperCase()}${word.substring(1)}')
      .join(' ');
}

class _HealthRecordEditor extends StatefulWidget {
  const _HealthRecordEditor();

  @override
  State<_HealthRecordEditor> createState() => _HealthRecordEditorState();
}

class _HealthRecordEditorState extends State<_HealthRecordEditor> {
  String _type = 'steps';
  final _value = TextEditingController();

  String get _unit => switch (_type) {
    'steps' => 'steps',
    'calories_burned' => 'kcal',
    'heart_rate' => 'bpm',
    'sleep' => 'hours',
    'weight' => 'kg',
    _ => 'minutes',
  };

  @override
  void dispose() {
    _value.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final number = double.tryParse(_value.text);
    if (number == null || number < 0) return;
    final vm = context.read<HealthViewModel>();
    final ok = await vm.add(_type, number, _unit);
    if (!mounted) return;
    if (ok) {
      Navigator.pop(context);
    } else {
      showError(context, vm.error);
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(
      20,
      24,
      20,
      MediaQuery.viewInsetsOf(context).bottom + 24,
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Add health activity',
          style: Theme.of(context).textTheme.headlineSmall
              ?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 18),
        DropdownButtonFormField<String>(
          initialValue: _type,
          decoration: const InputDecoration(labelText: 'Record type'),
          items:
              const {
                    'steps': 'Steps',
                    'calories_burned': 'Calories burned',
                    'heart_rate': 'Heart rate',
                    'sleep': 'Sleep',
                    'weight': 'Weight',
                    'manual_activity': 'Activity duration',
                  }.entries
                  .map(
                    (entry) => DropdownMenuItem(
                      value: entry.key,
                      child: Text(entry.value),
                    ),
                  )
                  .toList(),
          onChanged: (value) => setState(() => _type = value ?? 'steps'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _value,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(labelText: 'Value ($_unit)'),
        ),
        const SizedBox(height: 18),
        FilledButton(onPressed: _save, child: const Text('Save activity')),
      ],
    ),
  );
}
