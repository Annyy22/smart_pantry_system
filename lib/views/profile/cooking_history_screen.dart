import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../viewmodels/viewmodels.dart';
import '../widgets/common_widgets.dart';
import '../widgets/recipe_image.dart';

class CookingHistoryScreen extends StatelessWidget {
  const CookingHistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<CookingHistoryViewModel>();

    return Scaffold(
      appBar: AppBar(title: const Text('Cooking History')),
      body: RefreshIndicator(
        onRefresh: vm.load,
        child: vm.isLoading && vm.entries.isEmpty
            ? const Center(child: CircularProgressIndicator())
            : vm.entries.isEmpty
                ? const CustomScrollView(
                    physics: AlwaysScrollableScrollPhysics(),
                    slivers: [
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: EmptyState(
                          icon: Icons.history_toggle_off,
                          title: 'No cooking history yet',
                          message:
                              'Recipes you confirm as cooked will appear here.',
                        ),
                      ),
                    ],
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(18, 14, 18, 28),
                    itemCount: vm.entries.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final entry = vm.entries[index];
                      return Card(
                        color: AppColors.paper,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                          side: const BorderSide(
                            color: AppColors.ink,
                            width: 1.4,
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Row(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(14),
                                child: SizedBox(
                                  width: 64,
                                  height: 64,
                                  child: RecipeImage(
                                    title: entry.recipeTitle,
                                    imageUrl: entry.recipeImageUrl,
                                    width: 64,
                                    height: 64,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      entry.recipeTitle,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 16,
                                      ),
                                    ),
                                    const SizedBox(height: 5),
                                    Text(
                                      '${entry.selectedServings.toStringAsFixed(entry.selectedServings % 1 == 0 ? 0 : 1)} '
                                      '${entry.selectedServings == 1 ? 'serving' : 'servings'}',
                                      style: const TextStyle(
                                        color: AppColors.muted,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      DateFormat('d MMM yyyy, h:mm a')
                                          .format(entry.confirmedAt.toLocal()),
                                      style: const TextStyle(
                                        color: AppColors.muted,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Column(
                                children: [
                                  const Icon(
                                    Icons.check_circle,
                                    color: AppColors.green,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    entry.status.replaceAll('_', ' '),
                                    style: const TextStyle(
                                      color: AppColors.green,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 11,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
      ),
    );
  }
}
