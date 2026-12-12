import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:gist_money/core/theme/app_colors.dart';
import 'package:gist_money/data/db/seed_ids.dart';
import 'package:uuid/uuid.dart';

part 'app_database.g.dart';

class Accounts extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  // cash | bank | credit_card | wallet | savings | investments
  TextColumn get type => text()();
  IntColumn get openingBalancePaise => integer().withDefault(const Constant(0))();
  IntColumn get colorHex => integer()();
  IntColumn get creditLimitPaise => integer().nullable()();
  IntColumn get statementDay => integer().nullable()();
  IntColumn get paymentDueDay => integer().nullable()();
  BoolColumn get billReminderEnabled => boolean().withDefault(const Constant(false))();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();
  IntColumn get deletedAt => integer().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

class Categories extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  // expense | income | both
  TextColumn get type => text()();
  TextColumn get iconKey => text()();
  IntColumn get colorHex => integer()();
  BoolColumn get isDefault => boolean().withDefault(const Constant(false))();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();
  IntColumn get deletedAt => integer().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

class Tags extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get emoji => text().nullable()();
  IntColumn get colorHex => integer()();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();
  IntColumn get deletedAt => integer().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

@TableIndex(name: 'idx_txn_date', columns: {#dateTimeMs})
@TableIndex(name: 'idx_txn_account', columns: {#accountId})
@TableIndex(name: 'idx_txn_to_account', columns: {#toAccountId})
@TableIndex(name: 'idx_txn_category', columns: {#categoryId})
@TableIndex(name: 'idx_txn_updated', columns: {#updatedAt})
class Transactions extends Table {
  TextColumn get id => text()();
  // expense | income | transfer
  TextColumn get type => text()();
  IntColumn get amountPaise => integer()();
  IntColumn get dateTimeMs => integer()();
  TextColumn get accountId => text()();
  TextColumn get toAccountId => text().nullable()();
  TextColumn get categoryId => text().nullable()();
  TextColumn get note => text().nullable()();
  TextColumn get tagIdsJson => text().withDefault(const Constant('[]'))();
  TextColumn get scheduledTxnId => text().nullable()();
  TextColumn get lendingId => text().nullable()();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();
  IntColumn get deletedAt => integer().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

class TransactionTags extends Table {
  TextColumn get transactionId => text()();
  TextColumn get tagId => text()();
  IntColumn get updatedAt => integer()();
  IntColumn get deletedAt => integer().nullable()();

  @override
  Set<Column> get primaryKey => {transactionId, tagId};
}

@TableIndex(name: 'idx_att_txn', columns: {#transactionId})
class Attachments extends Table {
  TextColumn get id => text()();
  TextColumn get transactionId => text()();
  TextColumn get localPath => text()();
  TextColumn get fileName => text()();
  IntColumn get sizeBytes => integer()();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();
  IntColumn get deletedAt => integer().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

class Budgets extends Table {
  TextColumn get id => text()();
  TextColumn get categoryId => text().nullable()();
  IntColumn get limitPaise => integer()();
  TextColumn get monthKey => text().withDefault(const Constant('recurring'))();
  BoolColumn get alertAt80 => boolean().withDefault(const Constant(true))();
  BoolColumn get alertAt100 => boolean().withDefault(const Constant(true))();
  IntColumn get lastNotifiedTier => integer().withDefault(const Constant(0))();
  TextColumn get lastNotifiedMonth => text().nullable()();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();
  IntColumn get deletedAt => integer().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

class ScheduledTxns extends Table {
  TextColumn get id => text()();
  TextColumn get title => text()();
  TextColumn get type => text()();
  IntColumn get amountPaise => integer()();
  TextColumn get accountId => text()();
  TextColumn get toAccountId => text().nullable()();
  TextColumn get categoryId => text().nullable()();
  TextColumn get note => text().nullable()();
  // daily | weekly | monthly | yearly
  TextColumn get frequency => text()();
  IntColumn get intervalCount => integer().withDefault(const Constant(1))();
  IntColumn get nextRunMs => integer()();
  BoolColumn get reminderEnabled => boolean().withDefault(const Constant(true))();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();
  IntColumn get deletedAt => integer().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

class Lendings extends Table {
  TextColumn get id => text()();
  TextColumn get personName => text()();
  // lent | borrowed
  TextColumn get direction => text()();
  IntColumn get amountPaise => integer()();
  IntColumn get paidPaise => integer().withDefault(const Constant(0))();
  IntColumn get dateMs => integer()();
  IntColumn get dueDateMs => integer().nullable()();
  TextColumn get note => text().nullable()();
  // pending | partial | settled
  TextColumn get status => text()();
  BoolColumn get reminderEnabled => boolean().withDefault(const Constant(true))();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();
  IntColumn get deletedAt => integer().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

@TableIndex(name: 'idx_lend_rep', columns: {#lendingId})
class LendingRepayments extends Table {
  TextColumn get id => text()();
  TextColumn get lendingId => text()();
  IntColumn get amountPaise => integer()();
  IntColumn get dateMs => integer()();
  TextColumn get note => text().nullable()();
  TextColumn get linkedTransactionId => text().nullable()();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();
  IntColumn get deletedAt => integer().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

class AppSettings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}

@DriftDatabase(
  tables: [
    Accounts,
    Categories,
    Tags,
    Transactions,
    TransactionTags,
    Attachments,
    Budgets,
    ScheduledTxns,
    Lendings,
    LendingRepayments,
    AppSettings,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor])
    : super(executor ?? driftDatabase(name: 'gist_money'));

  static const _uuid = Uuid();

  /// Optional hook invoked whenever local state becomes dirty for cloud sync.
  static void Function()? onPendingSyncMarked;

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
      await seedDefaults();
    },
  );

  static String newId() => _uuid.v4();

  static int nowMs() => DateTime.now().toUtc().millisecondsSinceEpoch;

  /// Seeds default Cash account, 12 standard categories, and 3 starter tags.
  Future<void> seedDefaults() async {
    final now = nowMs();

    await batch((b) {
      b.insertAllOnConflictUpdate(accounts, [
        AccountsCompanion.insert(
          id: SeedIds.cashAccountId,
          name: 'Cash',
          type: 'cash',
          openingBalancePaise: const Value(0),
          colorHex: AppColors.accentCash.toARGB32(),
          sortOrder: const Value(0),
          createdAt: now,
          updatedAt: now,
        ),
      ]);

      final defaultCats = <(String, String, String, String, int, int)>[
        (
          SeedIds.catFood,
          'Food & Dining',
          'expense',
          'utensils',
          AppColors.catAmber.toARGB32(),
          0,
        ),
        (
          SeedIds.catGroceries,
          'Groceries',
          'expense',
          'groceries',
          AppColors.catGreen.toARGB32(),
          1,
        ),
        (
          SeedIds.catShopping,
          'Shopping',
          'expense',
          'shopping',
          AppColors.catBlue.toARGB32(),
          2,
        ),
        (
          SeedIds.catEntertainment,
          'Entertainment',
          'expense',
          'entertainment',
          AppColors.catGreen.toARGB32(),
          3,
        ),
        (
          SeedIds.catTravel,
          'Travel',
          'expense',
          'travel',
          AppColors.catPurple.toARGB32(),
          4,
        ),
        (SeedIds.catBills, 'Bills', 'expense', 'bills', AppColors.catCrimson.toARGB32(), 5),
        (SeedIds.catRent, 'Rent', 'expense', 'rent', AppColors.catDarkTeal.toARGB32(), 6),
        (
          SeedIds.catHealth,
          'Health',
          'expense',
          'health',
          AppColors.catTerracotta.toARGB32(),
          7,
        ),
        (
          SeedIds.catEducation,
          'Education',
          'expense',
          'education',
          AppColors.catBlue.toARGB32(),
          8,
        ),
        (
          SeedIds.catTransport,
          'Transport',
          'expense',
          'transport',
          AppColors.catAmber.toARGB32(),
          9,
        ),
        (SeedIds.catSalary, 'Salary', 'income', 'salary', AppColors.income.toARGB32(), 10),
        (
          SeedIds.catOthers,
          'Others',
          'both',
          'others',
          AppColors.textSecondary.toARGB32(),
          11,
        ),
      ];

      b.insertAllOnConflictUpdate(
        categories,
        defaultCats
            .map(
              (c) => CategoriesCompanion.insert(
                id: c.$1,
                name: c.$2,
                type: c.$3,
                iconKey: c.$4,
                colorHex: c.$5,
                isDefault: const Value(true),
                sortOrder: Value(c.$6),
                createdAt: now,
                updatedAt: now,
              ),
            )
            .toList(),
      );

      b.insertAllOnConflictUpdate(tags, [
        TagsCompanion.insert(
          id: SeedIds.tagVacation,
          name: 'vacation',
          emoji: const Value('🌴'),
          colorHex: AppColors.catGreen.toARGB32(),
          createdAt: now,
          updatedAt: now,
        ),
        TagsCompanion.insert(
          id: SeedIds.tagAmazon,
          name: 'amazon',
          emoji: const Value('📦'),
          colorHex: AppColors.catAmber.toARGB32(),
          createdAt: now,
          updatedAt: now,
        ),
        TagsCompanion.insert(
          id: SeedIds.tagBusiness,
          name: 'business',
          emoji: const Value(null),
          colorHex: AppColors.catBlue.toARGB32(),
          createdAt: now,
          updatedAt: now,
        ),
      ]);

      b.insertAllOnConflictUpdate(appSettings, [
        AppSettingsCompanion.insert(key: 'profile_name', value: 'Guest User'),
        AppSettingsCompanion.insert(key: 'show_balances', value: 'false'),
        AppSettingsCompanion.insert(key: 'currency_symbol', value: '₹'),
        AppSettingsCompanion.insert(key: 'currency_code', value: 'INR'),
        AppSettingsCompanion.insert(
          key: 'default_account_id',
          value: SeedIds.cashAccountId,
        ),
        AppSettingsCompanion.insert(key: 'first_day_of_week', value: '1'),
        AppSettingsCompanion.insert(key: 'first_day_of_month', value: '1'),
        AppSettingsCompanion.insert(key: 'date_format', value: 'dd MMM yyyy'),
        AppSettingsCompanion.insert(key: 'use_24h_time', value: 'false'),
        AppSettingsCompanion.insert(key: 'pending_changes', value: 'false'),
        AppSettingsCompanion.insert(key: 'app_lock_enabled', value: 'false'),
        AppSettingsCompanion.insert(key: 'biometric_enabled', value: 'false'),
        AppSettingsCompanion.insert(key: 'notify_budgets', value: 'true'),
        AppSettingsCompanion.insert(key: 'notify_scheduled', value: 'true'),
        AppSettingsCompanion.insert(key: 'notify_cc_bills', value: 'true'),
        AppSettingsCompanion.insert(key: 'notify_lending', value: 'true'),
        AppSettingsCompanion.insert(key: 'notify_daily_reminder', value: 'false'),
        AppSettingsCompanion.insert(key: 'notify_daily_time', value: '20:30'),
        AppSettingsCompanion.insert(key: 'notify_weekly_digest', value: 'false'),
        AppSettingsCompanion.insert(key: 'alerts_configured', value: 'false'),
        AppSettingsCompanion.insert(key: 'cash_flow_visible', value: 'true'),
      ]);
    });
  }

  // -------------------- SETTINGS --------------------

  Stream<Map<String, String>> watchAllSettings() {
    return select(appSettings).watch().map((rows) {
      return {for (final r in rows) r.key: r.value};
    });
  }

  Future<String?> getSetting(String key) async {
    final row = await (select(
      appSettings,
    )..where((t) => t.key.equals(key))).getSingleOrNull();
    return row?.value;
  }

  Future<void> setSetting(String key, String value) async {
    await into(appSettings)
        .insertOnConflictUpdate(AppSettingsCompanion.insert(key: key, value: value));
  }

  Future<void> markPendingSync() async {
    await setSetting('pending_changes', 'true');
    onPendingSyncMarked?.call();
  }

  // -------------------- ACCOUNTS --------------------

  Stream<List<Account>> watchActiveAccounts() {
    return (select(accounts)
          ..where((t) => t.deletedAt.isNull())
          ..orderBy([
            (t) => OrderingTerm(expression: t.sortOrder),
            (t) => OrderingTerm(expression: t.createdAt),
          ]))
        .watch();
  }

  Future<List<Account>> getActiveAccounts() {
    return (select(accounts)
          ..where((t) => t.deletedAt.isNull())
          ..orderBy([
            (t) => OrderingTerm(expression: t.sortOrder),
            (t) => OrderingTerm(expression: t.createdAt),
          ]))
        .get();
  }

  Future<void> upsertAccount({
    String? id,
    required String name,
    required String type,
    required int openingBalancePaise,
    required int colorHex,
    int? creditLimitPaise,
    int? statementDay,
    int? paymentDueDay,
    bool billReminderEnabled = false,
  }) async {
    final now = nowMs();
    final targetId = id ?? newId();
    final existing = await (select(
      accounts,
    )..where((t) => t.id.equals(targetId))).getSingleOrNull();

    await into(accounts).insertOnConflictUpdate(
      AccountsCompanion.insert(
        id: targetId,
        name: name.trim(),
        type: type,
        openingBalancePaise: Value(openingBalancePaise),
        colorHex: colorHex,
        creditLimitPaise: Value(creditLimitPaise),
        statementDay: Value(statementDay),
        paymentDueDay: Value(paymentDueDay),
        billReminderEnabled: Value(billReminderEnabled),
        sortOrder: Value(existing?.sortOrder ?? 10),
        createdAt: existing?.createdAt ?? now,
        updatedAt: now,
        deletedAt: const Value(null),
      ),
    );
    await markPendingSync();
  }

  Future<void> softDeleteAccount(String id) async {
    final now = nowMs();
    await (update(accounts)..where((t) => t.id.equals(id))).write(
      AccountsCompanion(deletedAt: Value(now), updatedAt: Value(now)),
    );
    await markPendingSync();
  }

  // -------------------- CATEGORIES --------------------

  Stream<List<Category>> watchActiveCategories() {
    return (select(categories)
          ..where((t) => t.deletedAt.isNull())
          ..orderBy([
            (t) => OrderingTerm(expression: t.sortOrder),
            (t) => OrderingTerm(expression: t.name),
          ]))
        .watch();
  }

  Future<List<Category>> getActiveCategories() {
    return (select(categories)
          ..where((t) => t.deletedAt.isNull())
          ..orderBy([
            (t) => OrderingTerm(expression: t.sortOrder),
            (t) => OrderingTerm(expression: t.name),
          ]))
        .get();
  }

  Future<String> upsertCategory({
    String? id,
    required String name,
    required String type,
    required String iconKey,
    required int colorHex,
  }) async {
    final now = nowMs();
    final targetId = id ?? newId();
    final existing = await (select(
      categories,
    )..where((t) => t.id.equals(targetId))).getSingleOrNull();

    await into(categories).insertOnConflictUpdate(
      CategoriesCompanion.insert(
        id: targetId,
        name: name.trim(),
        type: type,
        iconKey: iconKey,
        colorHex: colorHex,
        isDefault: Value(existing?.isDefault ?? false),
        sortOrder: Value(existing?.sortOrder ?? 50),
        createdAt: existing?.createdAt ?? now,
        updatedAt: now,
        deletedAt: const Value(null),
      ),
    );
    await markPendingSync();
    return targetId;
  }

  Future<void> softDeleteCategory(String id) async {
    final now = nowMs();
    await (update(categories)..where((t) => t.id.equals(id))).write(
      CategoriesCompanion(deletedAt: Value(now), updatedAt: Value(now)),
    );
    await markPendingSync();
  }

  // -------------------- TAGS --------------------

  Stream<List<Tag>> watchActiveTags() {
    return (select(tags)
          ..where((t) => t.deletedAt.isNull())
          ..orderBy([(t) => OrderingTerm(expression: t.name)]))
        .watch();
  }

  Future<List<Tag>> getActiveTags() {
    return (select(tags)
          ..where((t) => t.deletedAt.isNull())
          ..orderBy([(t) => OrderingTerm(expression: t.name)]))
        .get();
  }

  Future<String> upsertTag({
    String? id,
    required String name,
    String? emoji,
    required int colorHex,
  }) async {
    final now = nowMs();
    final targetId = id ?? newId();
    final existing = await (select(
      tags,
    )..where((t) => t.id.equals(targetId))).getSingleOrNull();

    await into(tags).insertOnConflictUpdate(
      TagsCompanion.insert(
        id: targetId,
        name: name.trim(),
        emoji: Value(emoji?.trim().isEmpty == true ? null : emoji?.trim()),
        colorHex: colorHex,
        createdAt: existing?.createdAt ?? now,
        updatedAt: now,
        deletedAt: const Value(null),
      ),
    );
    await markPendingSync();
    return targetId;
  }

  Future<void> softDeleteTag(String id) async {
    final now = nowMs();
    await (update(tags)..where((t) => t.id.equals(id))).write(
      TagsCompanion(deletedAt: Value(now), updatedAt: Value(now)),
    );
    await markPendingSync();
  }

  // -------------------- TRANSACTIONS & ATTACHMENTS --------------------

  Stream<List<Transaction>> watchActiveTransactions() {
    return (select(transactions)
          ..where((t) => t.deletedAt.isNull())
          ..orderBy([
            (t) => OrderingTerm.desc(t.dateTimeMs),
            (t) => OrderingTerm.desc(t.createdAt),
          ]))
        .watch();
  }

  Future<List<Transaction>> getActiveTransactions() {
    return (select(transactions)
          ..where((t) => t.deletedAt.isNull())
          ..orderBy([
            (t) => OrderingTerm.desc(t.dateTimeMs),
            (t) => OrderingTerm.desc(t.createdAt),
          ]))
        .get();
  }

  Future<Transaction?> getTransactionById(String id) {
    return (select(
      transactions,
    )..where((t) => t.id.equals(id) & t.deletedAt.isNull())).getSingleOrNull();
  }

  Stream<List<Attachment>> watchAttachmentsForTransaction(String txnId) {
    return (select(
      attachments,
    )..where((a) => a.transactionId.equals(txnId) & a.deletedAt.isNull())).watch();
  }

  Future<List<Attachment>> getAttachmentsForTransaction(String txnId) {
    return (select(
      attachments,
    )..where((a) => a.transactionId.equals(txnId) & a.deletedAt.isNull())).get();
  }

  Future<String> upsertTransaction({
    String? id,
    required String type,
    required int amountPaise,
    required int dateTimeMs,
    required String accountId,
    String? toAccountId,
    String? categoryId,
    String? note,
    List<String> tagIds = const [],
    String? scheduledTxnId,
    String? lendingId,
    List<({String id, String localPath, String fileName, int sizeBytes})> newAttachments =
        const [],
    List<String> removedAttachmentIds = const [],
  }) async {
    final now = nowMs();
    final targetId = id ?? newId();

    await transaction(() async {
      final existing = await (select(
        transactions,
      )..where((t) => t.id.equals(targetId))).getSingleOrNull();

      final cleanNote = (note == null || note.trim().isEmpty) ? null : note.trim();
      final uniqueTagIds = tagIds.toSet().toList();

      await into(transactions).insertOnConflictUpdate(
        TransactionsCompanion.insert(
          id: targetId,
          type: type,
          amountPaise: amountPaise,
          dateTimeMs: dateTimeMs,
          accountId: accountId,
          toAccountId: Value(toAccountId),
          categoryId: Value(categoryId),
          note: Value(cleanNote),
          tagIdsJson: Value(jsonEncode(uniqueTagIds)),
          scheduledTxnId: Value(scheduledTxnId),
          lendingId: Value(lendingId),
          createdAt: existing?.createdAt ?? now,
          updatedAt: now,
          deletedAt: const Value(null),
        ),
      );

      // Update transaction_tags tombstones cleanly.
      final existingJoins = await (select(
        transactionTags,
      )..where((jt) => jt.transactionId.equals(targetId))).get();
      final existingByTag = {for (final j in existingJoins) j.tagId: j};

      for (final tagId in uniqueTagIds) {
        await into(transactionTags).insertOnConflictUpdate(
          TransactionTagsCompanion.insert(
            transactionId: targetId,
            tagId: tagId,
            updatedAt: now,
            deletedAt: const Value(null),
          ),
        );
      }

      for (final oldTagId in existingByTag.keys) {
        if (!uniqueTagIds.contains(oldTagId) &&
            existingByTag[oldTagId]!.deletedAt == null) {
          await (update(transactionTags)..where(
                (jt) => jt.transactionId.equals(targetId) & jt.tagId.equals(oldTagId),
              ))
              .write(
                TransactionTagsCompanion(deletedAt: Value(now), updatedAt: Value(now)),
              );
        }
      }

      for (final att in newAttachments) {
        await into(attachments).insertOnConflictUpdate(
          AttachmentsCompanion.insert(
            id: att.id,
            transactionId: targetId,
            localPath: att.localPath,
            fileName: att.fileName,
            sizeBytes: att.sizeBytes,
            createdAt: now,
            updatedAt: now,
          ),
        );
      }

      for (final attId in removedAttachmentIds) {
        await (update(attachments)..where((a) => a.id.equals(attId))).write(
          AttachmentsCompanion(deletedAt: Value(now), updatedAt: Value(now)),
        );
      }
      await setSetting('pending_changes', 'true');
    });

    onPendingSyncMarked?.call();
    return targetId;
  }

  Future<void> softDeleteTransaction(String id) async {
    final now = nowMs();
    await transaction(() async {
      await (update(transactions)..where((t) => t.id.equals(id))).write(
        TransactionsCompanion(deletedAt: Value(now), updatedAt: Value(now)),
      );
      await (update(transactionTags)..where((jt) => jt.transactionId.equals(id))).write(
        TransactionTagsCompanion(deletedAt: Value(now), updatedAt: Value(now)),
      );
      await (update(attachments)..where((a) => a.transactionId.equals(id))).write(
        AttachmentsCompanion(deletedAt: Value(now), updatedAt: Value(now)),
      );
    });
    await markPendingSync();
  }

  /// Bulk insert imported transactions inside a single Drift transaction.
  Future<void> bulkInsertTransactions(
    List<TransactionsCompanion> txns,
    List<TransactionTagsCompanion> tagLinks,
  ) async {
    await transaction(() async {
      await batch((b) {
        if (txns.isNotEmpty) {
          b.insertAllOnConflictUpdate(transactions, txns);
        }
        if (tagLinks.isNotEmpty) {
          b.insertAllOnConflictUpdate(transactionTags, tagLinks);
        }
      });
    });
    await markPendingSync();
  }

  // -------------------- BUDGETS --------------------

  Stream<List<Budget>> watchActiveBudgets() {
    return (select(budgets)
          ..where((b) => b.deletedAt.isNull())
          ..orderBy([(b) => OrderingTerm(expression: b.createdAt)]))
        .watch();
  }

  Future<List<Budget>> getActiveBudgets() {
    return (select(budgets)
          ..where((b) => b.deletedAt.isNull())
          ..orderBy([(b) => OrderingTerm(expression: b.createdAt)]))
        .get();
  }

  Future<String> upsertBudget({
    String? id,
    String? categoryId,
    required int limitPaise,
    String monthKey = 'recurring',
    bool alertAt80 = true,
    bool alertAt100 = true,
  }) async {
    final now = nowMs();
    final targetId = id ?? newId();
    final existing = await (select(
      budgets,
    )..where((b) => b.id.equals(targetId))).getSingleOrNull();

    await into(budgets).insertOnConflictUpdate(
      BudgetsCompanion.insert(
        id: targetId,
        categoryId: Value(categoryId),
        limitPaise: limitPaise,
        monthKey: Value(monthKey),
        alertAt80: Value(alertAt80),
        alertAt100: Value(alertAt100),
        lastNotifiedTier: Value(existing?.lastNotifiedTier ?? 0),
        lastNotifiedMonth: Value(existing?.lastNotifiedMonth),
        createdAt: existing?.createdAt ?? now,
        updatedAt: now,
        deletedAt: const Value(null),
      ),
    );
    await markPendingSync();
    return targetId;
  }

  Future<void> updateBudgetNotified({
    required String id,
    required int tier,
    required String monthKey,
  }) async {
    await (update(budgets)..where((b) => b.id.equals(id))).write(
      BudgetsCompanion(lastNotifiedTier: Value(tier), lastNotifiedMonth: Value(monthKey)),
    );
  }

  Future<void> softDeleteBudget(String id) async {
    final now = nowMs();
    await (update(budgets)..where((b) => b.id.equals(id))).write(
      BudgetsCompanion(deletedAt: Value(now), updatedAt: Value(now)),
    );
    await markPendingSync();
  }

  // -------------------- SCHEDULED TRANSACTIONS --------------------

  Stream<List<ScheduledTxn>> watchActiveScheduledTxns() {
    return (select(scheduledTxns)
          ..where((s) => s.deletedAt.isNull())
          ..orderBy([(s) => OrderingTerm(expression: s.nextRunMs)]))
        .watch();
  }

  Future<List<ScheduledTxn>> getActiveScheduledTxns() {
    return (select(scheduledTxns)
          ..where((s) => s.deletedAt.isNull())
          ..orderBy([(s) => OrderingTerm(expression: s.nextRunMs)]))
        .get();
  }

  Future<String> upsertScheduledTxn({
    String? id,
    required String title,
    required String type,
    required int amountPaise,
    required String accountId,
    String? toAccountId,
    String? categoryId,
    String? note,
    required String frequency,
    int intervalCount = 1,
    required int nextRunMs,
    bool reminderEnabled = true,
    bool isActive = true,
  }) async {
    final now = nowMs();
    final targetId = id ?? newId();
    final existing = await (select(
      scheduledTxns,
    )..where((s) => s.id.equals(targetId))).getSingleOrNull();

    await into(scheduledTxns).insertOnConflictUpdate(
      ScheduledTxnsCompanion.insert(
        id: targetId,
        title: title.trim(),
        type: type,
        amountPaise: amountPaise,
        accountId: accountId,
        toAccountId: Value(toAccountId),
        categoryId: Value(categoryId),
        note: Value(note?.trim().isEmpty == true ? null : note?.trim()),
        frequency: frequency,
        intervalCount: Value(intervalCount),
        nextRunMs: nextRunMs,
        reminderEnabled: Value(reminderEnabled),
        isActive: Value(isActive),
        createdAt: existing?.createdAt ?? now,
        updatedAt: now,
        deletedAt: const Value(null),
      ),
    );
    await markPendingSync();
    return targetId;
  }

  /// Claim the occurrence before inserting its entries. A stale screen or
  /// competing worker must not post the same occurrence twice.
  Future<bool> postScheduledEntries(ScheduledTxn rule, List<int> dates, int nextRunMs) =>
      transaction(() async {
        final claimed =
            await (update(scheduledTxns)..where(
                  (s) =>
                      s.id.equals(rule.id) &
                      s.deletedAt.isNull() &
                      s.updatedAt.equals(rule.updatedAt) &
                      s.nextRunMs.equals(rule.nextRunMs) &
                      s.isActive.equals(rule.isActive),
                ))
                .write(
                  ScheduledTxnsCompanion(
                    nextRunMs: Value(nextRunMs),
                    updatedAt: Value(nowMs()),
                  ),
                );
        if (claimed == 0) return false;
        for (final date in dates) {
          await upsertTransaction(
            type: rule.type,
            amountPaise: rule.amountPaise,
            dateTimeMs: date,
            accountId: rule.accountId,
            toAccountId: rule.toAccountId,
            categoryId: rule.categoryId,
            note: rule.note ?? rule.title,
            scheduledTxnId: rule.id,
          );
        }
        return true;
      });

  Future<void> softDeleteScheduledTxn(String id) async {
    final now = nowMs();
    await (update(scheduledTxns)..where((s) => s.id.equals(id))).write(
      ScheduledTxnsCompanion(deletedAt: Value(now), updatedAt: Value(now)),
    );
    await markPendingSync();
  }

  // -------------------- LENDING & BORROWING --------------------

  Stream<List<Lending>> watchActiveLendings() {
    return (select(lendings)
          ..where((l) => l.deletedAt.isNull())
          ..orderBy([
            (l) => OrderingTerm(expression: l.status),
            (l) => OrderingTerm.desc(l.dateMs),
          ]))
        .watch();
  }

  Future<List<Lending>> getActiveLendings() {
    return (select(lendings)
          ..where((l) => l.deletedAt.isNull())
          ..orderBy([(l) => OrderingTerm.desc(l.dateMs)]))
        .get();
  }

  Stream<List<LendingRepayment>> watchAllLendingRepayments() {
    return (select(lendingRepayments)
          ..where((r) => r.deletedAt.isNull())
          ..orderBy([(r) => OrderingTerm.desc(r.dateMs)]))
        .watch();
  }

  Future<String> upsertLending({
    String? id,
    required String personName,
    required String direction,
    required int amountPaise,
    required int dateMs,
    int? dueDateMs,
    String? note,
    bool reminderEnabled = true,
  }) async {
    final now = nowMs();
    final targetId = id ?? newId();
    final existing = await (select(
      lendings,
    )..where((l) => l.id.equals(targetId))).getSingleOrNull();

    final paid = existing?.paidPaise ?? 0;
    final status = paid >= amountPaise
        ? 'settled'
        : paid > 0
        ? 'partial'
        : 'pending';

    await into(lendings).insertOnConflictUpdate(
      LendingsCompanion.insert(
        id: targetId,
        personName: personName.trim(),
        direction: direction,
        amountPaise: amountPaise,
        paidPaise: Value(paid),
        dateMs: dateMs,
        dueDateMs: Value(dueDateMs),
        note: Value(note?.trim().isEmpty == true ? null : note?.trim()),
        status: status,
        reminderEnabled: Value(reminderEnabled),
        createdAt: existing?.createdAt ?? now,
        updatedAt: now,
        deletedAt: const Value(null),
      ),
    );
    await markPendingSync();
    return targetId;
  }

  Future<void> recordLendingRepayment({
    required String lendingId,
    required int amountPaise,
    required int dateMs,
    String? note,
    String? linkedAccountId,
  }) async {
    final now = nowMs();
    await transaction(() async {
      final record = await (select(
        lendings,
      )..where((l) => l.id.equals(lendingId) & l.deletedAt.isNull())).getSingleOrNull();
      if (record == null) return;

      String? linkedTxnId;
      if (linkedAccountId != null) {
        linkedTxnId = newId();
        final txnType = record.direction == 'lent' ? 'income' : 'expense';
        final txnNote = record.direction == 'lent'
            ? 'Repayment from ${record.personName}'
            : 'Repayment to ${record.personName}';
        await into(transactions).insert(
          TransactionsCompanion.insert(
            id: linkedTxnId,
            type: txnType,
            amountPaise: amountPaise,
            dateTimeMs: dateMs,
            accountId: linkedAccountId,
            categoryId: Value(SeedIds.catOthers),
            note: Value(note?.trim().isNotEmpty == true ? note!.trim() : txnNote),
            lendingId: Value(lendingId),
            createdAt: now,
            updatedAt: now,
          ),
        );
      }

      await into(lendingRepayments).insert(
        LendingRepaymentsCompanion.insert(
          id: newId(),
          lendingId: lendingId,
          amountPaise: amountPaise,
          dateMs: dateMs,
          note: Value(note?.trim().isEmpty == true ? null : note?.trim()),
          linkedTransactionId: Value(linkedTxnId),
          createdAt: now,
          updatedAt: now,
        ),
      );

      final newPaid = (record.paidPaise + amountPaise).clamp(0, record.amountPaise);
      final newStatus = newPaid >= record.amountPaise
          ? 'settled'
          : newPaid > 0
          ? 'partial'
          : 'pending';

      await (update(lendings)..where((l) => l.id.equals(lendingId))).write(
        LendingsCompanion(
          paidPaise: Value(newPaid),
          status: Value(newStatus),
          updatedAt: Value(now),
        ),
      );
    });
    await markPendingSync();
  }

  Future<void> softDeleteLending(String id) async {
    final now = nowMs();
    await transaction(() async {
      await (update(lendings)..where((l) => l.id.equals(id))).write(
        LendingsCompanion(deletedAt: Value(now), updatedAt: Value(now)),
      );
      await (update(lendingRepayments)..where((r) => r.lendingId.equals(id))).write(
        LendingRepaymentsCompanion(deletedAt: Value(now), updatedAt: Value(now)),
      );
    });
    await markPendingSync();
  }

  // -------------------- CLOUD SYNC & RESET --------------------

  Future<List<Account>> getAccountsSince(int sinceMs) =>
      (select(accounts)..where((t) => t.updatedAt.isBiggerThanValue(sinceMs))).get();

  Future<List<Category>> getCategoriesSince(int sinceMs) =>
      (select(categories)..where((t) => t.updatedAt.isBiggerThanValue(sinceMs))).get();

  Future<List<Tag>> getTagsSince(int sinceMs) =>
      (select(tags)..where((t) => t.updatedAt.isBiggerThanValue(sinceMs))).get();

  Future<List<Transaction>> getTransactionsSince(int sinceMs) =>
      (select(transactions)..where((t) => t.updatedAt.isBiggerThanValue(sinceMs))).get();

  Future<List<TransactionTag>> getTransactionTagsSince(int sinceMs) =>
      (select(transactionTags)..where((t) => t.updatedAt.isBiggerThanValue(sinceMs))).get();

  Future<List<Budget>> getBudgetsSince(int sinceMs) =>
      (select(budgets)..where((t) => t.updatedAt.isBiggerThanValue(sinceMs))).get();

  Future<List<ScheduledTxn>> getScheduledTxnsSince(int sinceMs) =>
      (select(scheduledTxns)..where((t) => t.updatedAt.isBiggerThanValue(sinceMs))).get();

  Future<List<Lending>> getLendingsSince(int sinceMs) =>
      (select(lendings)..where((t) => t.updatedAt.isBiggerThanValue(sinceMs))).get();

  Future<List<LendingRepayment>> getLendingRepaymentsSince(int sinceMs) => (select(
    lendingRepayments,
  )..where((t) => t.updatedAt.isBiggerThanValue(sinceMs))).get();

  /// Applies winning remote entities locally in a single transaction without marking pending sync.
  Future<void> applySyncedBatch({
    List<AccountsCompanion> accountsList = const [],
    List<CategoriesCompanion> categoriesList = const [],
    List<TagsCompanion> tagsList = const [],
    List<TransactionsCompanion> txnsList = const [],
    List<TransactionTagsCompanion> txnTagsList = const [],
    List<BudgetsCompanion> budgetsList = const [],
    List<ScheduledTxnsCompanion> scheduledList = const [],
    List<LendingsCompanion> lendingsList = const [],
    List<LendingRepaymentsCompanion> repaymentsList = const [],
  }) async {
    await transaction(() async {
      await batch((b) {
        if (accountsList.isNotEmpty) {
          b.insertAllOnConflictUpdate(accounts, accountsList);
        }
        if (categoriesList.isNotEmpty) {
          b.insertAllOnConflictUpdate(categories, categoriesList);
        }
        if (tagsList.isNotEmpty) {
          b.insertAllOnConflictUpdate(tags, tagsList);
        }
        if (txnsList.isNotEmpty) {
          b.insertAllOnConflictUpdate(transactions, txnsList);
        }
        if (txnTagsList.isNotEmpty) {
          b.insertAllOnConflictUpdate(transactionTags, txnTagsList);
        }
        if (budgetsList.isNotEmpty) {
          b.insertAllOnConflictUpdate(budgets, budgetsList);
        }
        if (scheduledList.isNotEmpty) {
          b.insertAllOnConflictUpdate(scheduledTxns, scheduledList);
        }
        if (lendingsList.isNotEmpty) {
          b.insertAllOnConflictUpdate(lendings, lendingsList);
        }
        if (repaymentsList.isNotEmpty) {
          b.insertAllOnConflictUpdate(lendingRepayments, repaymentsList);
        }
      });
    });
  }

  /// Wipes all user data (used on Settings -> Delete all data or Sign Out) and re-seeds defaults.
  Future<void> resetAllData() async {
    await transaction(() async {
      await delete(lendingRepayments).go();
      await delete(lendings).go();
      await delete(scheduledTxns).go();
      await delete(budgets).go();
      await delete(attachments).go();
      await delete(transactionTags).go();
      await delete(transactions).go();
      await delete(tags).go();
      await delete(categories).go();
      await delete(accounts).go();
      await delete(appSettings).go();
    });
    await seedDefaults();
  }
}
