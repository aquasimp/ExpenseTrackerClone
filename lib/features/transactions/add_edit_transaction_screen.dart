import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gist_money/core/theme/app_colors.dart';
import 'package:gist_money/core/theme/app_theme.dart';
import 'package:gist_money/core/utils/category_icons.dart';
import 'package:gist_money/core/utils/date_formatter.dart';
import 'package:gist_money/core/utils/money_formatter.dart';
import 'package:gist_money/data/db/app_database.dart';
import 'package:gist_money/data/db/seed_ids.dart';
import 'package:gist_money/data/providers/database_providers.dart';
import 'package:gist_money/data/services/attachment_service.dart';
import 'package:gist_money/data/services/automation_service.dart';
import 'package:gist_money/shared/widgets/calculator_sheet.dart';
import 'package:gist_money/shared/widgets/category_icon_badge.dart';
import 'package:gist_money/shared/widgets/pinch_image_viewer.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

class AddEditTransactionScreen extends ConsumerStatefulWidget {
  const AddEditTransactionScreen({
    super.key,
    this.transactionId,
    this.initialType,
  });

  final String? transactionId;
  final String? initialType;

  @override
  ConsumerState<AddEditTransactionScreen> createState() =>
      _AddEditTransactionScreenState();
}

class _AddEditTransactionScreenState
    extends ConsumerState<AddEditTransactionScreen> {
  final _amountCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  final _amountFocus = FocusNode();
  final _attachmentService = AttachmentService();

  String _type = 'expense';
  DateTime _dateTime = DateTime.now();
  String? _accountId;
  String? _toAccountId;
  String? _categoryId;
  final Set<String> _selectedTagIds = {};

  List<Attachment> _existingAttachments = [];
  final List<String> _removedAttachmentIds = [];
  final List<PickedCompressedAttachment> _newAttachments = [];

  bool _loadedEdit = false;
  bool _saving = false;

  bool get _isEditing => widget.transactionId != null;

  @override
  void initState() {
    super.initState();
    if (widget.initialType != null &&
        const ['expense', 'income', 'transfer'].contains(widget.initialType)) {
      _type = widget.initialType!;
    }
    if (_isEditing) {
      _loadTransaction();
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _amountFocus.requestFocus();
      });
    }
  }

  Future<void> _loadTransaction() async {
    final db = ref.read(appDatabaseProvider);
    final txn = await db.getTransactionById(widget.transactionId!);
    if (txn == null || !mounted) return;
    final atts = await db.getAttachmentsForTransaction(txn.id);
    if (!mounted) return;
    setState(() {
      _type = txn.type;
      _dateTime = DateTime.fromMillisecondsSinceEpoch(txn.dateTimeMs);
      _amountCtrl.text = MoneyFormatter.formatPlainInput(txn.amountPaise);
      _accountId = txn.accountId;
      _toAccountId = txn.toAccountId;
      _categoryId = txn.categoryId;
      _noteCtrl.text = txn.note ?? '';
      _selectedTagIds
        ..clear()
        ..addAll(decodeTagIds(txn.tagIdsJson));
      _existingAttachments = atts;
      _loadedEdit = true;
    });
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    _amountFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final currencySymbol = ref.watch(currencySymbolProvider);
    final defaultAccountId = ref.watch(defaultAccountIdProvider);
    final accounts =
        ref.watch(accountsStreamProvider).asData?.value ?? const [];
    final categories =
        ref.watch(categoriesStreamProvider).asData?.value ?? const [];
    final tags = ref.watch(tagsStreamProvider).asData?.value ?? const [];

    // Ensure defaults once streams arrive
    final effectiveAccountId = _accountId ??
        (accounts.any((a) => a.id == defaultAccountId)
            ? defaultAccountId
            : (accounts.isNotEmpty ? accounts.first.id : SeedIds.cashAccountId));

    final effectiveToAccountId = _toAccountId ??
        accounts.where((a) => a.id != effectiveAccountId).firstOrNull?.id;

    final filteredCats = categories
        .where((c) => c.type == _type || c.type == 'both')
        .toList(growable: false);

    final effectiveCatId = _categoryId != null &&
            filteredCats.any((c) => c.id == _categoryId)
        ? _categoryId!
        : (filteredCats.any((c) => c.id == SeedIds.catOthers)
            ? SeedIds.catOthers
            : (filteredCats.isNotEmpty
                ? filteredCats.first.id
                : SeedIds.catOthers));

    final selectedCat =
        categories.where((c) => c.id == effectiveCatId).firstOrNull;
    final selectedAccount =
        accounts.where((a) => a.id == effectiveAccountId).firstOrNull;
    final selectedToAccount = effectiveToAccountId == null
        ? null
        : accounts.where((a) => a.id == effectiveToAccountId).firstOrNull;

    final bottomPad = MediaQuery.viewPaddingOf(context).bottom;

    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      floatingActionButton: SizedBox(
        width: 58,
        height: 58,
        child: FloatingActionButton(
          backgroundColor: AppColors.primaryButtonBg,
          foregroundColor: AppColors.primaryButtonFg,
          shape: const CircleBorder(),
          elevation: 6,
          onPressed: _saving
              ? null
              : () => _save(
                    effectiveAccountId: effectiveAccountId,
                    effectiveToAccountId: effectiveToAccountId,
                    effectiveCategoryId: effectiveCatId,
                  ),
          child: _saving
              ? const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    color: AppColors.primaryButtonFg,
                  ),
                )
              : const Icon(Icons.save_outlined, size: 24),
        ),
      ),
      body: SafeArea(
        child: (_isEditing && !_loadedEdit)
            ? const Center(child: CircularProgressIndicator())
            : SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(16, 10, 16, 96 + bottomPad),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Header row matching SS7
                    Row(
                      children: [
                        _CircleBackButton(onTap: () => context.pop()),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Text(
                            _isEditing ? 'Edit transaction' : 'Add transaction',
                            style: AppTheme.titleStyle(
                              size: 21,
                              weight: FontWeight.w600,
                            ),
                          ),
                        ),
                        if (_isEditing)
                          IconButton(
                            onPressed: _confirmDelete,
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              color: AppColors.expense,
                            ),
                            tooltip: 'Delete transaction',
                          ),
                      ],
                    ),
                    const SizedBox(height: 18),

                    // Segmented Expense | Income | Transfer pill
                    _TypeSegmentedBar(
                      selected: _type,
                      onChanged: (next) => setState(() => _type = next),
                    ),
                    const SizedBox(height: 22),

                    // Date & Time row matching SS7
                    Row(
                      children: [
                        Expanded(
                          child: InkWell(
                            onTap: _pickDate,
                            borderRadius: BorderRadius.circular(12),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.calendar_month_outlined,
                                    color: AppColors.textSecondary,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 14),
                                  Text(
                                    DateFormatter.formatDate(_dateTime),
                                    style: AppTheme.titleStyle(
                                      size: 16.5,
                                      weight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: InkWell(
                            onTap: _pickTime,
                            borderRadius: BorderRadius.circular(12),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.access_time_rounded,
                                    color: AppColors.textSecondary,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 14),
                                  Text(
                                    DateFormatter.formatTime(_dateTime),
                                    style: AppTheme.titleStyle(
                                      size: 16.5,
                                      weight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 22),

                    // Amount label & field matching SS7
                    Padding(
                      padding: const EdgeInsets.only(left: 34),
                      child: Text(
                        'Amount',
                        style: AppTheme.bodyStyle(
                          size: 13,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        SizedBox(
                          width: 34,
                          child: Text(
                            currencySymbol,
                            style: AppTheme.titleStyle(
                              size: 24,
                              weight: FontWeight.w500,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                        Expanded(
                          child: TextField(
                            controller: _amountCtrl,
                            focusNode: _amountFocus,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(
                                RegExp(r'^\d*\.?\d{0,2}'),
                              ),
                            ],
                            style: AppTheme.amountStyle(
                              size: 34,
                              weight: FontWeight.w600,
                            ),
                            decoration: InputDecoration(
                              hintText: '0',
                              hintStyle: AppTheme.amountStyle(
                                size: 34,
                                weight: FontWeight.w500,
                                color: AppColors.textSecondary,
                              ),
                              filled: false,
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              contentPadding: const EdgeInsets.symmetric(
                                vertical: 4,
                              ),
                            ),
                          ),
                        ),
                        InkWell(
                          onTap: _openCalculator,
                          customBorder: const CircleBorder(),
                          child: Container(
                            width: 40,
                            height: 40,
                            decoration: const BoxDecoration(
                              color: AppColors.surfaceElevated,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.calculate_outlined,
                              color: AppColors.textSecondary,
                              size: 20,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    if (_type != 'transfer') ...[
                      _PickerRow(
                        label: 'Category',
                        value: selectedCat?.name ?? 'Others',
                        leading: Icon(
                          CategoryIcons.fromKey(selectedCat?.iconKey ?? 'others'),
                          color: selectedCat != null
                              ? Color(selectedCat.colorHex)
                              : AppColors.textSecondary,
                          size: 22,
                        ),
                        onTap: () => _pickCategory(filteredCats, effectiveCatId),
                      ),
                      const SizedBox(height: 16),
                      _PickerRow(
                        label: 'Payment mode',
                        value: selectedAccount?.name ?? 'Cash',
                        leading: Icon(
                          _accountIcon(selectedAccount?.type ?? 'cash'),
                          color: AppColors.textSecondary,
                          size: 22,
                        ),
                        onTap: () => _pickAccount(
                          accounts: accounts,
                          selectedId: effectiveAccountId,
                          title: 'Select payment mode',
                          onSelect: (id) => setState(() => _accountId = id),
                        ),
                      ),
                    ] else ...[
                      _PickerRow(
                        label: 'From account',
                        value: selectedAccount?.name ?? 'Cash',
                        leading: Icon(
                          _accountIcon(selectedAccount?.type ?? 'cash'),
                          color: AppColors.expense,
                          size: 22,
                        ),
                        onTap: () => _pickAccount(
                          accounts: accounts,
                          selectedId: effectiveAccountId,
                          title: 'Transfer from',
                          onSelect: (id) => setState(() => _accountId = id),
                        ),
                      ),
                      const SizedBox(height: 16),
                      _PickerRow(
                        label: 'To account',
                        value: selectedToAccount?.name ?? 'Select account',
                        leading: Icon(
                          _accountIcon(selectedToAccount?.type ?? 'bank'),
                          color: AppColors.income,
                          size: 22,
                        ),
                        onTap: () => _pickAccount(
                          accounts: accounts,
                          selectedId: effectiveToAccountId,
                          title: 'Transfer to',
                          onSelect: (id) => setState(() => _toAccountId = id),
                        ),
                      ),
                    ],

                    const SizedBox(height: 24),
                    Text(
                      'Other details',
                      style: AppTheme.titleStyle(
                        size: 15.5,
                        weight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Write a note row matching SS7
                    Row(
                      children: [
                        const Icon(
                          Icons.notes_rounded,
                          color: AppColors.textSecondary,
                          size: 21,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: TextField(
                            controller: _noteCtrl,
                            textCapitalization: TextCapitalization.sentences,
                            style: AppTheme.bodyStyle(size: 15.5),
                            decoration: InputDecoration(
                              hintText: 'Write a note',
                              hintStyle: AppTheme.bodyStyle(
                                size: 15.5,
                                color: AppColors.textHint,
                              ),
                              filled: false,
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              contentPadding:
                                  const EdgeInsets.symmetric(vertical: 8),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Add tags header + ? help button
                    Row(
                      children: [
                        const Icon(
                          Icons.tag_rounded,
                          color: AppColors.textSecondary,
                          size: 21,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Text(
                            'Add tags',
                            style: AppTheme.bodyStyle(
                              size: 15,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: _showTagsHelp,
                          icon: const Icon(
                            Icons.help_outline_rounded,
                            color: AppColors.textSecondary,
                            size: 21,
                          ),
                          visualDensity: VisualDensity.compact,
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Padding(
                      padding: const EdgeInsets.only(left: 34),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final tag in tags)
                            _TagSelectChip(
                              tag: tag,
                              selected: _selectedTagIds.contains(tag.id),
                              onTap: () {
                                setState(() {
                                  if (_selectedTagIds.contains(tag.id)) {
                                    _selectedTagIds.remove(tag.id);
                                  } else {
                                    _selectedTagIds.add(tag.id);
                                  }
                                });
                              },
                            ),
                          ActionChip(
                            backgroundColor: AppColors.cardBg,
                            side: const BorderSide(color: AppColors.cardBorder),
                            shape: const StadiumBorder(),
                            label: Text(
                              '+ New tag',
                              style: AppTheme.bodyStyle(
                                size: 13,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            onPressed: _createTagOnTheFly,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),

                    // Add attachment row matching SS7
                    InkWell(
                      onTap: _pickAttachmentSheet,
                      borderRadius: BorderRadius.circular(14),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.attach_file_rounded,
                              color: AppColors.textSecondary,
                              size: 21,
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Text(
                                'Add attachment',
                                style: AppTheme.bodyStyle(
                                  size: 15.5,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ),
                            const Icon(
                              Icons.chevron_right_rounded,
                              color: AppColors.textSecondary,
                              size: 22,
                            ),
                          ],
                        ),
                      ),
                    ),

                    if (_existingAttachments.isNotEmpty ||
                        _newAttachments.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Padding(
                        padding: const EdgeInsets.only(left: 34),
                        child: Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: [
                            for (final att in _existingAttachments)
                              _AttachmentThumb(
                                path: att.localPath,
                                onTap: () =>
                                    PinchImageViewer.open(context, att.localPath),
                                onRemove: () {
                                  setState(() {
                                    _existingAttachments.remove(att);
                                    _removedAttachmentIds.add(att.id);
                                  });
                                },
                              ),
                            for (final att in _newAttachments)
                              _AttachmentThumb(
                                path: att.localPath,
                                onTap: () =>
                                    PinchImageViewer.open(context, att.localPath),
                                onRemove: () {
                                  setState(() {
                                    _newAttachments.remove(att);
                                  });
                                },
                              ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
      ),
    );
  }

  IconData _accountIcon(String type) {
    return switch (type) {
      'bank' => Icons.account_balance_rounded,
      'credit_card' => Icons.credit_card_rounded,
      'wallet' => Icons.account_balance_wallet_rounded,
      'savings' => Icons.savings_rounded,
      'investments' => Icons.trending_up_rounded,
      _ => Icons.payments_outlined,
    };
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _dateTime,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(() {
      _dateTime = DateTime(
        picked.year,
        picked.month,
        picked.day,
        _dateTime.hour,
        _dateTime.minute,
      );
    });
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_dateTime),
    );
    if (picked == null) return;
    setState(() {
      _dateTime = DateTime(
        _dateTime.year,
        _dateTime.month,
        _dateTime.day,
        picked.hour,
        picked.minute,
      );
    });
  }

  Future<void> _openCalculator() async {
    final resultPaise = await CalculatorSheet.show(
      context,
      initial: _amountCtrl.text.trim(),
    );
    if (resultPaise != null && mounted) {
      _amountCtrl.text = MoneyFormatter.formatPlainInput(resultPaise);
    }
  }

  Future<void> _pickCategory(List<Category> initialCats, String currentId) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.cardBg,
      builder: (ctx) {
        var search = '';
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return Consumer(
              builder: (ctx, sheetRef, _) {
                final allCats = sheetRef
                        .watch(categoriesStreamProvider)
                        .asData
                        ?.value ??
                    initialCats;
                final cats = allCats
                    .where((c) =>
                        (c.type == _type || c.type == 'both') &&
                        c.name.toLowerCase().contains(search.toLowerCase()))
                    .toList(growable: false);

                return SafeArea(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      16,
                      14,
                      16,
                      16 + MediaQuery.viewInsetsOf(ctx).bottom,
                    ),
                    child: SizedBox(
                      height: MediaQuery.sizeOf(ctx).height * 0.65,
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Select category',
                                style: AppTheme.titleStyle(size: 18),
                              ),
                              TextButton.icon(
                                onPressed: () =>
                                    _createCategoryOnTheFly(ctx),
                                icon: const Icon(Icons.add_rounded, size: 18),
                                label: const Text('Create new'),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            onChanged: (v) => setSheetState(() => search = v),
                            decoration: const InputDecoration(
                              hintText: 'Search categories',
                              prefixIcon: Icon(Icons.search_rounded),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Expanded(
                            child: ListView.separated(
                              itemCount: cats.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(height: 6),
                              itemBuilder: (_, idx) {
                                final cat = cats[idx];
                                final isSel = cat.id == currentId;
                                return ListTile(
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  tileColor: isSel
                                      ? AppColors.surfaceElevated
                                      : Colors.transparent,
                                  leading: CategoryIconBadge(
                                    iconKey: cat.iconKey,
                                    color: Color(cat.colorHex),
                                    size: 38,
                                    iconSize: 18,
                                  ),
                                  title: Text(
                                    cat.name,
                                    style: AppTheme.bodyStyle(
                                      size: 15,
                                      weight: isSel
                                          ? FontWeight.w600
                                          : FontWeight.w400,
                                    ),
                                  ),
                                  trailing: isSel
                                      ? const Icon(
                                          Icons.check_rounded,
                                          color: AppColors.income,
                                        )
                                      : null,
                                  onTap: () {
                                    setState(() => _categoryId = cat.id);
                                    Navigator.of(ctx).pop();
                                  },
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  Future<void> _createCategoryOnTheFly(BuildContext sheetCtx) async {
    final nameCtrl = TextEditingController();
    var selectedColor = AppColors.categoryPalette.first;
    var selectedIcon = 'utensils';

    final createdId = await showDialog<String>(
      context: context,
      builder: (dlgCtx) {
        return StatefulBuilder(
          builder: (dlgCtx, setDlgState) {
            return AlertDialog(
              title: Text('New category', style: AppTheme.titleStyle(size: 18)),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      controller: nameCtrl,
                      autofocus: true,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        hintText: 'Category name',
                      ),
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final color in AppColors.categoryPalette)
                          GestureDetector(
                            onTap: () =>
                                setDlgState(() => selectedColor = color),
                            child: Container(
                              width: 28,
                              height: 28,
                              decoration: BoxDecoration(
                                color: color,
                                shape: BoxShape.circle,
                                border: selectedColor == color
                                    ? Border.all(color: Colors.white, width: 2.5)
                                    : null,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final entry in CategoryIcons.allEntries.take(12))
                          InkWell(
                            onTap: () =>
                                setDlgState(() => selectedIcon = entry.key),
                            borderRadius: BorderRadius.circular(10),
                            child: Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: selectedIcon == entry.key
                                    ? selectedColor.withValues(alpha: 0.25)
                                    : AppColors.scaffoldBg,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: selectedIcon == entry.key
                                      ? selectedColor
                                      : AppColors.cardBorder,
                                ),
                              ),
                              child: Icon(
                                entry.value,
                                size: 18,
                                color: selectedIcon == entry.key
                                    ? selectedColor
                                    : AppColors.textSecondary,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dlgCtx),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primaryButtonBg,
                    foregroundColor: AppColors.primaryButtonFg,
                  ),
                  onPressed: () async {
                    final name = nameCtrl.text.trim();
                    if (name.isEmpty) return;
                    final id = await ref.read(appDatabaseProvider).upsertCategory(
                          name: name,
                          type: _type == 'income' ? 'income' : 'expense',
                          iconKey: selectedIcon,
                          colorHex: selectedColor.toARGB32(),
                        );
                    if (dlgCtx.mounted) Navigator.pop(dlgCtx, id);
                  },
                  child: const Text('Create'),
                ),
              ],
            );
          },
        );
      },
    );

    if (createdId != null && mounted) {
      setState(() => _categoryId = createdId);
      if (sheetCtx.mounted) Navigator.of(sheetCtx).pop();
    }
  }

  Future<void> _pickAccount({
    required List<Account> accounts,
    required String? selectedId,
    required String title,
    required ValueChanged<String> onSelect,
  }) async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.cardBg,
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppTheme.titleStyle(size: 18)),
                const SizedBox(height: 12),
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: accounts.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 6),
                    itemBuilder: (_, idx) {
                      final acc = accounts[idx];
                      final isSel = acc.id == selectedId;
                      return ListTile(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        tileColor: isSel
                            ? AppColors.surfaceElevated
                            : Colors.transparent,
                        leading: CircleAvatar(
                          backgroundColor:
                              Color(acc.colorHex).withValues(alpha: 0.2),
                          child: Icon(
                            _accountIcon(acc.type),
                            color: Color(acc.colorHex),
                            size: 20,
                          ),
                        ),
                        title: Text(acc.name, style: AppTheme.bodyStyle(size: 15)),
                        subtitle: Text(
                          acc.type.replaceAll('_', ' ').toUpperCase(),
                          style: AppTheme.bodyStyle(
                            size: 11,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        trailing: isSel
                            ? const Icon(Icons.check_rounded,
                                color: AppColors.income)
                            : null,
                        onTap: () {
                          onSelect(acc.id);
                          Navigator.of(ctx).pop();
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _createTagOnTheFly() async {
    final nameCtrl = TextEditingController();
    final emojiCtrl = TextEditingController();
    var selectedColor = AppColors.accentTags;

    final createdId = await showDialog<String>(
      context: context,
      builder: (dlgCtx) {
        return StatefulBuilder(
          builder: (dlgCtx, setDlgState) {
            return AlertDialog(
              title: Text('New tag', style: AppTheme.titleStyle(size: 18)),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nameCtrl,
                    autofocus: true,
                    decoration: const InputDecoration(hintText: 'Tag name'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: emojiCtrl,
                    decoration: const InputDecoration(
                      hintText: 'Optional emoji (e.g. ✈️)',
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final color in AppColors.categoryPalette)
                        GestureDetector(
                          onTap: () =>
                              setDlgState(() => selectedColor = color),
                          child: Container(
                            width: 26,
                            height: 26,
                            decoration: BoxDecoration(
                              color: color,
                              shape: BoxShape.circle,
                              border: selectedColor == color
                                  ? Border.all(color: Colors.white, width: 2.5)
                                  : null,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dlgCtx),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primaryButtonBg,
                    foregroundColor: AppColors.primaryButtonFg,
                  ),
                  onPressed: () async {
                    final n = nameCtrl.text.trim();
                    if (n.isEmpty) return;
                    final id = await ref.read(appDatabaseProvider).upsertTag(
                          name: n,
                          emoji: emojiCtrl.text,
                          colorHex: selectedColor.toARGB32(),
                        );
                    if (dlgCtx.mounted) Navigator.pop(dlgCtx, id);
                  },
                  child: const Text('Add'),
                ),
              ],
            );
          },
        );
      },
    );

    if (createdId != null && mounted) {
      setState(() => _selectedTagIds.add(createdId));
    }
  }

  void _showTagsHelp() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Tags for deeper insights',
            style: AppTheme.titleStyle(size: 18)),
        content: Text(
          'Group transactions across categories — for example, track every meal, flight, and ticket for a "vacation 🌴" trip or separate "business" expenses.',
          style: AppTheme.bodyStyle(size: 14, color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Got it'),
          ),
        ],
      ),
    );
  }

  Future<void> _pickAttachmentSheet() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: AppColors.cardBg,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.photo_library_outlined),
                title: const Text('Choose from gallery'),
                onTap: () => Navigator.pop(ctx, ImageSource.gallery),
              ),
              ListTile(
                leading: const Icon(Icons.camera_alt_outlined),
                title: const Text('Take a photo'),
                onTap: () => Navigator.pop(ctx, ImageSource.camera),
              ),
            ],
          ),
        ),
      ),
    );
    if (source == null) return;

    try {
      final picked = await _attachmentService.pickAndCompress(source);
      if (picked != null && mounted) {
        setState(() => _newAttachments.add(picked));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not attach image: $e')),
        );
      }
    }
  }

  Future<void> _save({
    required String effectiveAccountId,
    required String? effectiveToAccountId,
    required String effectiveCategoryId,
  }) async {
    final paise = MoneyFormatter.parseToPaise(_amountCtrl.text);
    if (paise == null || paise <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter an amount greater than 0')),
      );
      return;
    }

    if (_type == 'transfer') {
      if (effectiveToAccountId == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Add a second account before making a transfer')),
        );
        return;
      }
      if (effectiveAccountId == effectiveToAccountId) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Source and destination accounts must differ')),
        );
        return;
      }
    }

    setState(() => _saving = true);
    try {
      final db = ref.read(appDatabaseProvider);
      await db.upsertTransaction(
        id: widget.transactionId,
        type: _type,
        amountPaise: paise,
        dateTimeMs: _dateTime.millisecondsSinceEpoch,
        accountId: effectiveAccountId,
        toAccountId: _type == 'transfer' ? effectiveToAccountId : null,
        categoryId: _type == 'transfer' ? null : effectiveCategoryId,
        note: _noteCtrl.text,
        tagIds: _selectedTagIds.toList(),
        newAttachments: _newAttachments
            .map((a) => (
                  id: a.id,
                  localPath: a.localPath,
                  fileName: a.fileName,
                  sizeBytes: a.sizeBytes,
                ))
            .toList(growable: false),
        removedAttachmentIds: _removedAttachmentIds,
      );
      if (_type == 'expense') {
        await AutomationService.evaluateBudgetsForMonth(db, _dateTime);
      }
      if (mounted) context.pop();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _confirmDelete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete transaction?', style: AppTheme.titleStyle(size: 18)),
        content: Text(
          'This will remove the transaction and update your account balance.',
          style: AppTheme.bodyStyle(size: 14, color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.expense,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok == true && mounted) {
      await ref
          .read(appDatabaseProvider)
          .softDeleteTransaction(widget.transactionId!);
      if (mounted) context.pop();
    }
  }
}

class _CircleBackButton extends StatelessWidget {
  const _CircleBackButton({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      customBorder: const CircleBorder(),
      child: Container(
        width: 40,
        height: 40,
        decoration: const BoxDecoration(
          color: AppColors.surfaceElevated,
          shape: BoxShape.circle,
        ),
        child: const Icon(
          Icons.arrow_back_rounded,
          color: AppColors.textPrimary,
          size: 20,
        ),
      ),
    );
  }
}

class _TypeSegmentedBar extends StatelessWidget {
  const _TypeSegmentedBar({
    required this.selected,
    required this.onChanged,
  });

  final String selected;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    const items = [
      ('expense', 'Expense'),
      ('income', 'Income'),
      ('transfer', 'Transfer'),
    ];
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.cardBg,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Row(
        children: [
          for (final item in items)
            Expanded(
              child: GestureDetector(
                onTap: () => onChanged(item.$1),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: selected == item.$1
                        ? AppColors.pillActive
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(24),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    item.$2,
                    style: AppTheme.titleStyle(
                      size: 14.5,
                      weight: selected == item.$1
                          ? FontWeight.w600
                          : FontWeight.w500,
                      color: selected == item.$1
                          ? AppColors.textPrimary
                          : AppColors.textSecondary,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _PickerRow extends StatelessWidget {
  const _PickerRow({
    required this.label,
    required this.value,
    required this.leading,
    required this.onTap,
  });

  final String label;
  final String value;
  final Widget leading;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            SizedBox(width: 24, child: Center(child: leading)),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: AppTheme.bodyStyle(
                      size: 12.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.titleStyle(
                      size: 17,
                      weight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              color: AppColors.textSecondary,
              size: 22,
            ),
          ],
        ),
      ),
    );
  }
}

class _TagSelectChip extends StatelessWidget {
  const _TagSelectChip({
    required this.tag,
    required this.selected,
    required this.onTap,
  });

  final Tag tag;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tagColor = Color(tag.colorHex);
    final labelText = tag.emoji != null && tag.emoji!.isNotEmpty
        ? '${tag.name} ${tag.emoji}'
        : tag.name;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected
              ? tagColor.withValues(alpha: 0.22)
              : AppColors.cardBg,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: selected ? tagColor : AppColors.cardBorder,
            width: selected ? 1.4 : 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: selected ? tagColor : AppColors.scaffoldBg,
                shape: BoxShape.circle,
                border: Border.all(
                  color: selected ? tagColor : AppColors.textSubtle,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              labelText,
              style: AppTheme.bodyStyle(
                size: 13.5,
                weight: selected ? FontWeight.w600 : FontWeight.w400,
                color: AppColors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AttachmentThumb extends StatelessWidget {
  const _AttachmentThumb({
    required this.path,
    required this.onTap,
    required this.onRemove,
  });

  final String path;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        GestureDetector(
          onTap: onTap,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Image.file(
              File(path),
              width: 74,
              height: 74,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => Container(
                width: 74,
                height: 74,
                color: AppColors.cardBg,
                child: const Icon(Icons.broken_image_outlined),
              ),
            ),
          ),
        ),
        Positioned(
          top: -6,
          right: -6,
          child: GestureDetector(
            onTap: onRemove,
            child: Container(
              width: 22,
              height: 22,
              decoration: const BoxDecoration(
                color: AppColors.expense,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.close, size: 14, color: Colors.white),
            ),
          ),
        ),
      ],
    );
  }
}
