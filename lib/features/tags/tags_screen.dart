import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gist_money/core/theme/app_colors.dart';
import 'package:gist_money/core/theme/app_theme.dart';
import 'package:gist_money/core/utils/money_formatter.dart';
import 'package:gist_money/data/db/app_database.dart';
import 'package:gist_money/data/providers/database_providers.dart';

class TagsScreen extends ConsumerWidget {
  const TagsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currencySymbol = ref.watch(currencySymbolProvider);
    final tags = ref.watch(tagsStreamProvider).asData?.value ?? const [];
    final txns =
        ref.watch(transactionsStreamProvider).asData?.value ?? const [];

    final totals = <String, int>{};
    final counts = <String, int>{};
    for (final t in txns) {
      for (final tagId in decodeTagIds(t.tagIdsJson)) {
        counts[tagId] = (counts[tagId] ?? 0) + 1;
        if (t.type == 'expense') {
          totals[tagId] = (totals[tagId] ?? 0) + t.amountPaise;
        }
      }
    }

    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(title: const Text('Tags')),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.primaryButtonBg,
        foregroundColor: AppColors.primaryButtonFg,
        onPressed: () => _openTagSheet(context, ref),
        icon: const Icon(Icons.add_rounded),
        label: Text(
          'Add tag',
          style: AppTheme.titleStyle(
            size: 14.5,
            weight: FontWeight.w700,
            color: AppColors.primaryButtonFg,
          ),
        ),
      ),
      body: tags.isEmpty
          ? Center(
              child: Text(
                'No tags yet. Tap + Add tag to create one.',
                style: AppTheme.bodyStyle(
                  size: 15,
                  color: AppColors.textSecondary,
                ),
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
              itemCount: tags.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (_, idx) {
                final tag = tags[idx];
                final color = Color(tag.colorHex);
                final totalPaise = totals[tag.id] ?? 0;
                final count = counts[tag.id] ?? 0;
                final title = (tag.emoji != null && tag.emoji!.isNotEmpty)
                    ? '${tag.name} ${tag.emoji}'
                    : tag.name;

                return Material(
                  color: AppColors.cardBg,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                    side: const BorderSide(color: AppColors.cardBorder),
                  ),
                  child: ListTile(
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                    leading: CircleAvatar(
                      backgroundColor: color.withValues(alpha: 0.2),
                      child: Icon(Icons.tag_rounded, color: color, size: 20),
                    ),
                    title: Text(
                      title,
                      style: AppTheme.titleStyle(
                        size: 16,
                        weight: FontWeight.w600,
                      ),
                    ),
                    subtitle: Text(
                      '$count transaction${count == 1 ? '' : 's'}',
                      style: AppTheme.bodyStyle(
                        size: 12.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    trailing: Text(
                      MoneyFormatter.format(totalPaise, symbol: currencySymbol),
                      style: AppTheme.amountStyle(
                        size: 15.5,
                        weight: FontWeight.w600,
                      ),
                    ),
                    onTap: () => _openTagSheet(context, ref, tag: tag),
                  ),
                );
              },
            ),
    );
  }

  Future<void> _openTagSheet(
    BuildContext context,
    WidgetRef ref, {
    Tag? tag,
  }) async {
    final nameCtrl = TextEditingController(text: tag?.name ?? '');
    final emojiCtrl = TextEditingController(text: tag?.emoji ?? '');
    var color = tag != null ? Color(tag.colorHex) : AppColors.accentTags;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.cardBg,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          return SafeArea(
            child: Padding(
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
                        tag == null ? 'New tag' : 'Edit tag',
                        style: AppTheme.titleStyle(
                          size: 19,
                          weight: FontWeight.w700,
                        ),
                      ),
                      if (tag != null)
                        IconButton(
                          onPressed: () async {
                            await ref
                                .read(appDatabaseProvider)
                                .softDeleteTag(tag.id);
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
                    decoration: const InputDecoration(labelText: 'Tag name'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: emojiCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Emoji (optional)',
                      hintText: '🌴',
                    ),
                  ),
                  const SizedBox(height: 14),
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
                        await ref.read(appDatabaseProvider).upsertTag(
                              id: tag?.id,
                              name: n,
                              emoji: emojiCtrl.text,
                              colorHex: color.toARGB32(),
                            );
                        if (ctx.mounted) Navigator.pop(ctx);
                      },
                      child: Text(
                        tag == null ? 'Create tag' : 'Save',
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
      ),
    );
  }
}
