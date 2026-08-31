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

  Future<void> _setConnection(BuildContext context, bool enabled) async {
    final vm = context.read<HealthViewModel>();
    final ok = await vm.setConnection(enabled);
    if (!context.mounted) return;
    if (!ok) {
      showError(context, vm.error);
      return;
    }
    await context.read<ProfileViewModel>().load();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          enabled
              ? 'Health Connect authorised and synchronised.'
              : 'Health Connect disconnected.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<HealthViewModel>();
    final connected =
        context.watch<ProfileViewModel>().profile?.healthConnectEnabled ??
        false;

    return Scaffold(
      appBar: AppBar(title: const Text('Health Dashboard')),
      body: RefreshIndicator(
        onRefresh: connected
            ? vm.load
            : context.read<ProfileViewModel>().load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 100),
          children: [
            if (!connected)
              Card(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 32, 24, 30),
                  child: Column(
                    children: [
                      const CircleAvatar(
                        radius: 42,
                        backgroundColor: Color(0xFFE4F3E8),
                        child: Icon(
                          Icons.watch_outlined,
                          size: 42,
                          color: AppColors.green,
                        ),
                      ),
                      const SizedBox(height: 20),
                      Text(
                        'Connect your smart watch',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.headlineSmall
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 10),
                      const Text(
                        'Connect Health Connect to display your steps, burned calories and sleep data for tailored nutrition.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.muted, height: 1.45),
                      ),
                      const SizedBox(height: 22),
                      FilledButton.icon(
                        onPressed: vm.isLoading
                            ? null
                            : () => _setConnection(context, true),
                        icon: const Icon(Icons.favorite_outline),
                        label: Text(
                          vm.isLoading
                              ? 'Connecting…'
                              : 'Connect Health Connect',
                        ),
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        'Your permission is requested before any health data is read.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: AppColors.muted,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else ...[
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      const Row(
                        children: [
                          CircleAvatar(
                            radius: 28,
                            backgroundColor: Color(0xFFE4F3E8),
                            child: Icon(
                              Icons.favorite,
                              color: AppColors.green,
                            ),
                          ),
                          SizedBox(width: 14),
                          Expanded(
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
                                  'Live health data connected',
                                  style: TextStyle(
                                    color: AppColors.muted,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: vm.isLoading
                                  ? null
                                  : () => _setConnection(context, false),
                              icon: const Icon(Icons.link_off),
                              label: const Text('Disconnect'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: vm.isLoading
                                  ? null
                                  : () async {
                                      final ok = await vm.sync();
                                      if (!context.mounted) return;
                                      if (ok) {
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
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
                              label: const Text('Sync'),
                            ),
                          ),
                        ],
                      ),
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
                      'No health records yet. Sync your watch or add activity manually.',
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
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                              ),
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
          ],
        ),
      ),
      floatingActionButton: connected
          ? FloatingActionButton.extended(
              onPressed: () => _addRecord(context),
              icon: const Icon(Icons.add),
              label: const Text('Add activity'),
            )
          : null,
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
