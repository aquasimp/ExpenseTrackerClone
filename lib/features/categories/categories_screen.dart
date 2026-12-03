import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gist_money/core/theme/app_colors.dart';
import 'package:gist_money/core/theme/app_theme.dart';
import 'package:gist_money/core/utils/category_icons.dart';
import 'package:gist_money/data/db/app_database.dart';
import 'package:gist_money/data/db/seed_ids.dart';
import 'package:gist_money/data/providers/database_providers.dart';
import 'package:gist_money/shared/widgets/category_icon_badge.dart';

class CategoriesScreen extends ConsumerStatefulWidget {
  const CategoriesScreen({super.key});

  @override
  ConsumerState<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends ConsumerState<CategoriesScreen> {
  String _filterType = 'expense'; // expense | income

  @override
  Widget build(BuildContext context) {
    final categories =
        ref.watch(categoriesStreamProvider).asData?.value ?? const [];
    final filtered = categories
        .where((c) => c.type == _filterType || c.type == 'both')
        .toList(growable: false);

    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(title: const Text('Categories')),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.primaryButtonBg,
        foregroundColor: AppColors.primaryButtonFg,
        onPressed: () => _openCategorySheet(),
        icon: const Icon(Icons.add_rounded),
        label: Text(
          'Add category',
          style: AppTheme.titleStyle(
            size: 14.5,
            weight: FontWeight.w700,
            color: AppColors.primaryButtonFg,
          ),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: AppColors.cardBg,
                borderRadius: BorderRadius.circular(28),
                border: Border.all(color: AppColors.cardBorder),
              ),
              child: Row(
                children: [
                  for (final opt in [
                    ('expense', 'Expense'),
                    ('income', 'Income'),
                  ])
                    Expanded(
                      child: GestureDetector(
                        onTap: () => setState(() => _filterType = opt.$1),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          decoration: BoxDecoration(
                            color: _filterType == opt.$1
                                ? AppColors.pillActive
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(24),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            opt.$2,
                            style: AppTheme.titleStyle(
                              size: 14.5,
                              weight: _filterType == opt.$1
                                  ? FontWeight.w600
                                  : FontWeight.w500,
                              color: _filterType == opt.$1
                                  ? AppColors.textPrimary
                                  : AppColors.textSecondary,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
              itemCount: filtered.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (_, idx) {
                final cat = filtered[idx];
                return Material(
                  color: AppColors.cardBg,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                    side: const BorderSide(color: AppColors.cardBorder),
                  ),
                  child: ListTile(
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    leading: CategoryIconBadge(
                      iconKey: cat.iconKey,
                      color: Color(cat.colorHex),
                    ),
                    title: Text(
                      cat.name,
                      style: AppTheme.titleStyle(
                        size: 15.5,
                        weight: FontWeight.w600,
                      ),
                    ),
                    subtitle: Text(
                      cat.type == 'both'
                          ? 'Expense & Income'
                          : (cat.type == 'income' ? 'Income' : 'Expense'),
                      style: AppTheme.bodyStyle(
                        size: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    trailing: cat.id == SeedIds.catOthers
                        ? null
                        : IconButton(
                            icon: const Icon(
                              Icons.edit_outlined,
                              color: AppColors.textSecondary,
                              size: 20,
                            ),
                            onPressed: () => _openCategorySheet(category: cat),
                          ),
                    onTap: cat.id == SeedIds.catOthers
                        ? null
                        : () => _openCategorySheet(category: cat),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openCategorySheet({Category? category}) async {
    final nameCtrl = TextEditingController(text: category?.name ?? '');
    var type = category?.type ?? _filterType;
    var iconKey = category?.iconKey ?? 'utensils';
    var color = category != null
        ? Color(category.colorHex)
        : AppColors.categoryPalette.first;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.cardBg,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return SafeArea(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  20,
                  18,
                  20,
                  20 + MediaQuery.viewInsetsOf(ctx).bottom,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          category == null ? 'New category' : 'Edit category',
                          style: AppTheme.titleStyle(
                            size: 19,
                            weight: FontWeight.w700,
                          ),
                        ),
                        if (category != null)
                          IconButton(
                            onPressed: () async {
                              await ref
                                  .read(appDatabaseProvider)
                                  .softDeleteCategory(category.id);
                              if (ctx.mounted) Navigator.pop(ctx);
                            },
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              color: AppColors.expense,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: nameCtrl,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Category name',
                      ),
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final t in [
                          ('expense', 'Expense'),
                          ('income', 'Income'),
                          ('both', 'Both'),
                        ])
                          ChoiceChip(
                            label: Text(t.$2),
                            selected: type == t.$1,
                            selectedColor: AppColors.primaryButtonBg,
                            labelStyle: AppTheme.bodyStyle(
                              size: 13,
                              weight: FontWeight.w600,
                              color: type == t.$1
                                  ? AppColors.primaryButtonFg
                                  : AppColors.textSecondary,
                            ),
                            onSelected: (_) => setSheetState(() => type = t.$1),
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text('Colour',
                        style: AppTheme.bodyStyle(
                            size: 13, color: AppColors.textSecondary)),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        for (final c in AppColors.categoryPalette)
                          GestureDetector(
                            onTap: () => setSheetState(() => color = c),
                            child: Container(
                              width: 30,
                              height: 30,
                              decoration: BoxDecoration(
                                color: c,
                                shape: BoxShape.circle,
                                border: color == c
                                    ? Border.all(color: Colors.white, width: 2.5)
                                    : null,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text('Icon',
                        style: AppTheme.bodyStyle(
                            size: 13, color: AppColors.textSecondary)),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final e in CategoryIcons.allEntries)
                          InkWell(
                            onTap: () => setSheetState(() => iconKey = e.key),
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              width: 42,
                              height: 42,
                              decoration: BoxDecoration(
                                color: iconKey == e.key
                                    ? color.withValues(alpha: 0.25)
                                    : AppColors.scaffoldBg,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: iconKey == e.key
                                      ? color
                                      : AppColors.cardBorder,
                                ),
                              ),
                              child: Icon(
                                e.value,
                                size: 20,
                                color: iconKey == e.key
                                    ? color
                                    : AppColors.textSecondary,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primaryButtonBg,
                          foregroundColor: AppColors.primaryButtonFg,
                          shape: const StadiumBorder(),
                        ),
                        onPressed: () async {
                          final n = nameCtrl.text.trim();
                          if (n.isEmpty) return;
                          final db = ref.read(appDatabaseProvider);
                          await db.upsertCategory(
                                id: category?.id,
                                name: n,
                                type: type,
                                iconKey: iconKey,
                                colorHex: color.toARGB32(),
                              );
                          await db.setSetting('categories_customized', 'true');
                          if (ctx.mounted) Navigator.pop(ctx);
                        },
                        child: Text(
                          category == null ? 'Create category' : 'Save',
                          style: AppTheme.titleStyle(
                            size: 16,
                            weight: FontWeight.w700,
                            color: AppColors.primaryButtonFg,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}
