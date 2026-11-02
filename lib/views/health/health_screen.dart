import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../data/models/models.dart';
import '../../viewmodels/viewmodels.dart';
import '../widgets/common_widgets.dart';

class HealthScreen extends StatefulWidget {
  const HealthScreen({this.showAppBar = true, super.key});

  final bool showAppBar;

  @override
  State<HealthScreen> createState() => _HealthScreenState();
}

class _HealthScreenState extends State<HealthScreen> {
  String _filter = 'all';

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

  Future<void> _sync(BuildContext context) async {
    final vm = context.read<HealthViewModel>();
    final ok = await vm.sync();
    if (!context.mounted) return;
    if (!ok) {
      showError(context, vm.error);
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Health data synchronised.')),
    );
  }

  List<HealthRecord> _filtered(List<HealthRecord> records) {
    if (_filter == 'all') return records;
    return records.where((record) => record.type == _filter).toList();
  }

  Map<DateTime, List<HealthRecord>> _groupByDay(List<HealthRecord> records) {
    final grouped = <DateTime, List<HealthRecord>>{};
    for (final record in records) {
      final local = record.recordedAt.toLocal();
      final day = DateTime(local.year, local.month, local.day);
      grouped.putIfAbsent(day, () => []).add(record);
    }
    final sortedKeys = grouped.keys.toList()..sort((a, b) => b.compareTo(a));
    return {for (final key in sortedKeys) key: grouped[key]!};
  }

  String _dayTitle(DateTime day) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    if (day == today) return 'Today';
    if (day == today.subtract(const Duration(days: 1))) return 'Yesterday';
    return DateFormat('EEEE, d MMM yyyy').format(day);
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<HealthViewModel>();
    final connected =
        context.watch<ProfileViewModel>().profile?.healthConnectEnabled ?? false;

    final records = _filtered(vm.records);
    final grouped = _groupByDay(records);
    final steps = vm.latestToday('steps');
    final burn = vm.latestToday('calories_burned');
    final heart = vm.latestToday('heart_rate');
    final sleep = vm.latestToday('sleep');

    return Scaffold(
      appBar: widget.showAppBar
          ? AppBar(title: const Text('Health Dashboard'))
          : null,
      body: RefreshIndicator(
        onRefresh: () async {
          if (connected) {
            await vm.load();
          } else {
            await context.read<ProfileViewModel>().load();
          }
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 110),
          children: [
            if (!connected)
              _ConnectCard(
                loading: vm.isLoading,
                onConnect: () => _setConnection(context, true),
              )
            else ...[
              _ConnectedCard(
                loading: vm.isLoading,
                lastRecord: vm.records.isEmpty ? null : vm.records.first,
                onReconnect: () => _setConnection(context, true),
                onSync: () => _sync(context),
                onDisconnect: () => _setConnection(context, false),
              ),
              const SizedBox(height: 18),
              const SectionTitle('Today'),
              const SizedBox(height: 10),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 1.65,
                children: [
                  _MetricCard(
                    icon: Icons.directions_walk,
                    label: 'Steps',
                    record: steps,
                    accent: AppColors.amber,
                  ),
                  _MetricCard(
                    icon: Icons.local_fire_department,
                    label: 'Daily Burn',
                    record: burn,
                    accent: AppColors.primary,
                  ),
                  _MetricCard(
                    icon: Icons.favorite,
                    label: 'Heart Rate',
                    record: heart,
                    accent: AppColors.red,
                  ),
                  _MetricCard(
                    icon: Icons.bedtime,
                    label: 'Sleep',
                    record: sleep,
                    accent: AppColors.green,
                  ),
                ],
              ),
              const SizedBox(height: 18),
              _SevenDayTrend(records: vm.records),
              const SizedBox(height: 22),
              Row(
                children: [
                  const Expanded(child: SectionTitle('Health History')),
                  Text(
                    '${vm.records.length} records',
                    style: const TextStyle(
                      color: AppColors.muted,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: {
                    'all': 'All',
                    'steps': 'Steps',
                    'calories_burned': 'Burn',
                    'heart_rate': 'Heart',
                    'sleep': 'Sleep',
                    'weight': 'Weight',
                  }.entries
                      .map(
                        (entry) => Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(entry.value),
                            selected: _filter == entry.key,
                            onSelected: (_) => setState(() => _filter = entry.key),
                          ),
                        ),
                      )
                      .toList(),
                ),
              ),
              const SizedBox(height: 14),
              if (records.isEmpty)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'No records match this filter. Sync Health Connect or add activity manually.',
                    ),
                  ),
                )
              else
                for (final entry in grouped.entries) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(2, 10, 2, 8),
                    child: Text(
                      _dayTitle(entry.key),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  ...entry.value.map(
                    (record) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _HealthRecordTile(
                        record: record,
                        onDelete: () => vm.delete(record.id),
                      ),
                    ),
                  ),
                ],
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
}

class _ConnectCard extends StatelessWidget {
  const _ConnectCard({required this.loading, required this.onConnect});
  final bool loading;
  final VoidCallback onConnect;

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 32, 24, 30),
          child: Column(
            children: [
              const CircleAvatar(
                radius: 42,
                backgroundColor: AppColors.mint,
                child: Icon(Icons.watch_outlined, size: 42, color: AppColors.green),
              ),
              const SizedBox(height: 20),
              Text(
                'Connect your health data',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
              ),
              const SizedBox(height: 10),
              const Text(
                'Connect Health Connect to build a dated history of steps, burned calories, heart rate and sleep for personalised nutrition.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.muted, height: 1.45),
              ),
              const SizedBox(height: 22),
              FilledButton.icon(
                onPressed: loading ? null : onConnect,
                icon: const Icon(Icons.favorite_outline),
                label: Text(loading ? 'Connecting…' : 'Connect Health Connect'),
              ),
              const SizedBox(height: 14),
              const Text(
                'Permission is requested before health information is read.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.muted, fontSize: 12),
              ),
            ],
          ),
        ),
      );
}

class _ConnectedCard extends StatelessWidget {
  const _ConnectedCard({
    required this.loading,
    required this.lastRecord,
    required this.onReconnect,
    required this.onSync,
    required this.onDisconnect,
  });
  final bool loading;
  final HealthRecord? lastRecord;
  final VoidCallback onReconnect;
  final VoidCallback onSync;
  final VoidCallback onDisconnect;

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            children: [
              Row(
                children: [
                  const CircleAvatar(
                    radius: 27,
                    backgroundColor: AppColors.mint,
                    child: Icon(Icons.favorite, color: AppColors.green),
                  ),
                  const SizedBox(width: 13),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Health Connect',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                        ),
                        Text(
                          lastRecord == null
                              ? 'Connected • no records yet'
                              : 'Latest data ${DateFormat('d MMM yyyy, h:mm a').format(lastRecord!.recordedAt.toLocal())}',
                          style: const TextStyle(color: AppColors.muted, fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: loading ? null : onDisconnect,
                      icon: const Icon(Icons.link_off),
                      label: const Text('Disconnect'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: loading ? null : onReconnect,
                      icon: const Icon(Icons.link),
                      label: const Text('Reconnect'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: loading ? null : onSync,
                      icon: loading
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.sync),
                      label: const Text('Sync now'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.icon,
    required this.label,
    required this.record,
    required this.accent,
  });
  final IconData icon;
  final String label;
  final HealthRecord? record;
  final Color accent;

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          color: AppColors.paper,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.ink.withValues(alpha: .10), width: 1),
        ),
        child: Padding(
          padding: const EdgeInsets.all(13),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: accent.withValues(alpha: .12),
                foregroundColor: accent,
                child: Icon(icon),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(label, style: const TextStyle(fontSize: 11, color: AppColors.muted)),
                    Text(
                      record == null
                          ? '--'
                          : '${quantityLabel(record!.value)} ${record!.unit}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15),
                    ),
                    if (record != null)
                      Text(
                        DateFormat('h:mm a').format(record!.recordedAt.toLocal()),
                        style: const TextStyle(color: AppColors.muted, fontSize: 9),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
}

class _SevenDayTrend extends StatelessWidget {
  const _SevenDayTrend({required this.records});
  final List<HealthRecord> records;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final days = List.generate(7, (index) {
      final value = DateTime(now.year, now.month, now.day)
          .subtract(Duration(days: 6 - index));
      final dailySteps = records.where((record) {
        final local = record.recordedAt.toLocal();
        return record.type == 'steps' &&
            local.year == value.year &&
            local.month == value.month &&
            local.day == value.day;
      }).fold<double>(0, (best, record) => record.value > best ? record.value : best);
      return (value, dailySteps);
    });
    final maxSteps = days.fold<double>(1, (best, entry) => entry.$2 > best ? entry.$2 : best);

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '7-day activity trend',
              style: TextStyle(fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 3),
            const Text(
              'Daily steps from your stored health history',
              style: TextStyle(color: AppColors.muted, fontSize: 11),
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 118,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final entry in days)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Text(
                              entry.$2 == 0 ? '' : '${(entry.$2 / 1000).toStringAsFixed(1)}k',
                              style: const TextStyle(fontSize: 8, color: AppColors.muted),
                            ),
                            const SizedBox(height: 3),
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 450),
                              height: 12 + 62 * (entry.$2 / maxSteps),
                              decoration: BoxDecoration(
                                color: AppColors.green.withValues(alpha: .72),
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              DateFormat('E').format(entry.$1).substring(0, 1),
                              style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w700),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HealthRecordTile extends StatelessWidget {
  const _HealthRecordTile({required this.record, required this.onDelete});
  final HealthRecord record;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final local = record.recordedAt.toLocal();
    return Card(
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: AppColors.peach,
          child: Icon(_icon(record.type), color: AppColors.primary),
        ),
        title: Row(
          children: [
            Expanded(
              child: Text(
                _label(record.type),
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
            Text(
              '${quantityLabel(record.value)} ${record.unit}',
              style: const TextStyle(fontWeight: FontWeight.w900),
            ),
          ],
        ),
        subtitle: Text(
          '${DateFormat('d MMM yyyy • h:mm a').format(local)}\n${record.source == 'health_connect' ? 'Health Connect' : 'Manual entry'}',
        ),
        isThreeLine: true,
        trailing: PopupMenuButton<String>(
          tooltip: 'Record actions',
          onSelected: (value) {
            if (value == 'delete') onDelete();
          },
          itemBuilder: (_) => const [
            PopupMenuItem(value: 'delete', child: Text('Delete record')),
          ],
        ),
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
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
            ),
            const SizedBox(height: 18),
            DropdownButtonFormField<String>(
              initialValue: _type,
              decoration: const InputDecoration(labelText: 'Record type'),
              items: const {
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
