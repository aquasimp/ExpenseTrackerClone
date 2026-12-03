import 'package:drift/drift.dart' show Value;
import 'package:gist_money/data/db/app_database.dart';

/// Collection names under `users/{uid}/{collection}` in Cloud Firestore.
abstract final class SyncCollections {
  static const String accounts = 'accounts';
  static const String categories = 'categories';
  static const String tags = 'tags';
  static const String transactions = 'transactions';
  static const String transactionTags = 'transaction_tags';
  static const String budgets = 'budgets';
  static const String scheduledTxns = 'scheduled_txns';
  static const String lendings = 'lendings';
  static const String lendingRepayments = 'lending_repayments';

  static const List<String> all = [
    accounts,
    categories,
    tags,
    transactions,
    transactionTags,
    budgets,
    scheduledTxns,
    lendings,
    lendingRepayments,
  ];
}

class SyncEnvelope {
  const SyncEnvelope({
    required this.id,
    required this.updatedAt,
    required this.deletedAt,
    required this.data,
  });

  final String id;
  final int updatedAt;
  final int? deletedAt;
  final Map<String, dynamic> data;
}

class LwwMergePlan {
  const LwwMergePlan({
    required this.applyRemoteToLocal,
    required this.pushLocalToRemote,
  });

  final List<SyncEnvelope> applyRemoteToLocal;
  final List<SyncEnvelope> pushLocalToRemote;
}

/// Union-by-id last-write-wins (LWW) resolver based on [updatedAt] UTC ms.
/// Remote tombstones (`deletedAt != null`) win if their `updatedAt` is strictly newer;
/// equally, local newer writes/tombstones are queued to push back to remote.
LwwMergePlan resolveLwwMerge({
  required List<SyncEnvelope> local,
  required List<SyncEnvelope> remote,
}) {
  final localById = {for (final item in local) item.id: item};
  final remoteById = {for (final item in remote) item.id: item};

  final applyRemote = <SyncEnvelope>[];
  final pushLocal = <SyncEnvelope>[];

  for (final r in remote) {
    final l = localById[r.id];
    if (l == null || r.updatedAt > l.updatedAt) {
      applyRemote.add(r);
    }
  }

  for (final l in local) {
    final r = remoteById[l.id];
    if (r == null || l.updatedAt > r.updatedAt) {
      pushLocal.add(l);
    }
  }

  return LwwMergePlan(
    applyRemoteToLocal: applyRemote,
    pushLocalToRemote: pushLocal,
  );
}

int _intVal(dynamic v, [int fallback = 0]) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  if (v is String) return int.tryParse(v) ?? fallback;
  return fallback;
}

int? _nullableInt(dynamic v) {
  if (v == null) return null;
  if (v is int) return v;
  if (v is num) return v.toInt();
  if (v is String) return int.tryParse(v);
  return null;
}

bool _boolVal(dynamic v, [bool fallback = false]) {
  if (v is bool) return v;
  if (v is num) return v != 0;
  return fallback;
}

String _strVal(dynamic v, [String fallback = '']) {
  if (v == null) return fallback;
  return v.toString();
}

String? _nullableStr(dynamic v) {
  if (v == null) return null;
  final s = v.toString();
  return s;
}

abstract final class SyncSerializers {
  static SyncEnvelope accountToEnvelope(Account a) => SyncEnvelope(
        id: a.id,
        updatedAt: a.updatedAt,
        deletedAt: a.deletedAt,
        data: {
          'id': a.id,
          'name': a.name,
          'type': a.type,
          'openingBalancePaise': a.openingBalancePaise,
          'colorHex': a.colorHex,
          'creditLimitPaise': a.creditLimitPaise,
          'statementDay': a.statementDay,
          'paymentDueDay': a.paymentDueDay,
          'billReminderEnabled': a.billReminderEnabled,
          'sortOrder': a.sortOrder,
          'createdAt': a.createdAt,
          'updatedAt': a.updatedAt,
          'deletedAt': a.deletedAt,
        },
      );

  static AccountsCompanion accountFromMap(String id, Map<String, dynamic> m) =>
      AccountsCompanion(
        id: Value(id),
        name: Value(_strVal(m['name'], 'Account')),
        type: Value(_strVal(m['type'], 'bank')),
        openingBalancePaise: Value(_intVal(m['openingBalancePaise'])),
        colorHex: Value(_intVal(m['colorHex'], 0xFF2F86B5)),
        creditLimitPaise: Value(_nullableInt(m['creditLimitPaise'])),
        statementDay: Value(_nullableInt(m['statementDay'])),
        paymentDueDay: Value(_nullableInt(m['paymentDueDay'])),
        billReminderEnabled: Value(_boolVal(m['billReminderEnabled'])),
        sortOrder: Value(_intVal(m['sortOrder'])),
        createdAt: Value(_intVal(m['createdAt'])),
        updatedAt: Value(_intVal(m['updatedAt'])),
        deletedAt: Value(_nullableInt(m['deletedAt'])),
      );

  static SyncEnvelope categoryToEnvelope(Category c) => SyncEnvelope(
        id: c.id,
        updatedAt: c.updatedAt,
        deletedAt: c.deletedAt,
        data: {
          'id': c.id,
          'name': c.name,
          'type': c.type,
          'iconKey': c.iconKey,
          'colorHex': c.colorHex,
          'isDefault': c.isDefault,
          'sortOrder': c.sortOrder,
          'createdAt': c.createdAt,
          'updatedAt': c.updatedAt,
          'deletedAt': c.deletedAt,
        },
      );

  static CategoriesCompanion categoryFromMap(
          String id, Map<String, dynamic> m) =>
      CategoriesCompanion(
        id: Value(id),
        name: Value(_strVal(m['name'], 'Others')),
        type: Value(_strVal(m['type'], 'expense')),
        iconKey: Value(_strVal(m['iconKey'], 'others')),
        colorHex: Value(_intVal(m['colorHex'], 0xFF9EA2AA)),
        isDefault: Value(_boolVal(m['isDefault'])),
        sortOrder: Value(_intVal(m['sortOrder'])),
        createdAt: Value(_intVal(m['createdAt'])),
        updatedAt: Value(_intVal(m['updatedAt'])),
        deletedAt: Value(_nullableInt(m['deletedAt'])),
      );

  static SyncEnvelope tagToEnvelope(Tag t) => SyncEnvelope(
        id: t.id,
        updatedAt: t.updatedAt,
        deletedAt: t.deletedAt,
        data: {
          'id': t.id,
          'name': t.name,
          'emoji': t.emoji,
          'colorHex': t.colorHex,
          'createdAt': t.createdAt,
          'updatedAt': t.updatedAt,
          'deletedAt': t.deletedAt,
        },
      );

  static TagsCompanion tagFromMap(String id, Map<String, dynamic> m) =>
      TagsCompanion(
        id: Value(id),
        name: Value(_strVal(m['name'], 'tag')),
        emoji: Value(_nullableStr(m['emoji'])),
        colorHex: Value(_intVal(m['colorHex'], 0xFF6FCBD8)),
        createdAt: Value(_intVal(m['createdAt'])),
        updatedAt: Value(_intVal(m['updatedAt'])),
        deletedAt: Value(_nullableInt(m['deletedAt'])),
      );

  static SyncEnvelope transactionToEnvelope(Transaction t) => SyncEnvelope(
        id: t.id,
        updatedAt: t.updatedAt,
        deletedAt: t.deletedAt,
        data: {
          'id': t.id,
          'type': t.type,
          'amountPaise': t.amountPaise,
          'dateTimeMs': t.dateTimeMs,
          'accountId': t.accountId,
          'toAccountId': t.toAccountId,
          'categoryId': t.categoryId,
          'note': t.note,
          'tagIdsJson': t.tagIdsJson,
          'scheduledTxnId': t.scheduledTxnId,
          'lendingId': t.lendingId,
          'createdAt': t.createdAt,
          'updatedAt': t.updatedAt,
          'deletedAt': t.deletedAt,
        },
      );

  static TransactionsCompanion transactionFromMap(
          String id, Map<String, dynamic> m) =>
      TransactionsCompanion(
        id: Value(id),
        type: Value(_strVal(m['type'], 'expense')),
        amountPaise: Value(_intVal(m['amountPaise'])),
        dateTimeMs: Value(_intVal(m['dateTimeMs'])),
        accountId: Value(_strVal(m['accountId'])),
        toAccountId: Value(_nullableStr(m['toAccountId'])),
        categoryId: Value(_nullableStr(m['categoryId'])),
        note: Value(_nullableStr(m['note'])),
        tagIdsJson: Value(_strVal(m['tagIdsJson'], '[]')),
        scheduledTxnId: Value(_nullableStr(m['scheduledTxnId'])),
        lendingId: Value(_nullableStr(m['lendingId'])),
        createdAt: Value(_intVal(m['createdAt'])),
        updatedAt: Value(_intVal(m['updatedAt'])),
        deletedAt: Value(_nullableInt(m['deletedAt'])),
      );

  static String transactionTagDocId(String transactionId, String tagId) =>
      '${transactionId}__$tagId';

  static SyncEnvelope transactionTagToEnvelope(TransactionTag tt) {
    final docId = transactionTagDocId(tt.transactionId, tt.tagId);
    return SyncEnvelope(
      id: docId,
      updatedAt: tt.updatedAt,
      deletedAt: tt.deletedAt,
      data: {
        'id': docId,
        'transactionId': tt.transactionId,
        'tagId': tt.tagId,
        'updatedAt': tt.updatedAt,
        'deletedAt': tt.deletedAt,
      },
    );
  }

  static TransactionTagsCompanion transactionTagFromMap(
          Map<String, dynamic> m) =>
      TransactionTagsCompanion(
        transactionId: Value(_strVal(m['transactionId'])),
        tagId: Value(_strVal(m['tagId'])),
        updatedAt: Value(_intVal(m['updatedAt'])),
        deletedAt: Value(_nullableInt(m['deletedAt'])),
      );

  static SyncEnvelope budgetToEnvelope(Budget b) => SyncEnvelope(
        id: b.id,
        updatedAt: b.updatedAt,
        deletedAt: b.deletedAt,
        data: {
          'id': b.id,
          'categoryId': b.categoryId,
          'limitPaise': b.limitPaise,
          'monthKey': b.monthKey,
          'alertAt80': b.alertAt80,
          'alertAt100': b.alertAt100,
          'lastNotifiedTier': b.lastNotifiedTier,
          'lastNotifiedMonth': b.lastNotifiedMonth,
          'createdAt': b.createdAt,
          'updatedAt': b.updatedAt,
          'deletedAt': b.deletedAt,
        },
      );

  static BudgetsCompanion budgetFromMap(String id, Map<String, dynamic> m) =>
      BudgetsCompanion(
        id: Value(id),
        categoryId: Value(_nullableStr(m['categoryId'])),
        limitPaise: Value(_intVal(m['limitPaise'])),
        monthKey: Value(_strVal(m['monthKey'], 'recurring')),
        alertAt80: Value(_boolVal(m['alertAt80'], true)),
        alertAt100: Value(_boolVal(m['alertAt100'], true)),
        lastNotifiedTier: Value(_intVal(m['lastNotifiedTier'])),
        lastNotifiedMonth: Value(_nullableStr(m['lastNotifiedMonth'])),
        createdAt: Value(_intVal(m['createdAt'])),
        updatedAt: Value(_intVal(m['updatedAt'])),
        deletedAt: Value(_nullableInt(m['deletedAt'])),
      );

  static SyncEnvelope scheduledToEnvelope(ScheduledTxn s) => SyncEnvelope(
        id: s.id,
        updatedAt: s.updatedAt,
        deletedAt: s.deletedAt,
        data: {
          'id': s.id,
          'title': s.title,
          'type': s.type,
          'amountPaise': s.amountPaise,
          'accountId': s.accountId,
          'toAccountId': s.toAccountId,
          'categoryId': s.categoryId,
          'note': s.note,
          'frequency': s.frequency,
          'intervalCount': s.intervalCount,
          'nextRunMs': s.nextRunMs,
          'reminderEnabled': s.reminderEnabled,
          'isActive': s.isActive,
          'createdAt': s.createdAt,
          'updatedAt': s.updatedAt,
          'deletedAt': s.deletedAt,
        },
      );

  static ScheduledTxnsCompanion scheduledFromMap(
          String id, Map<String, dynamic> m) =>
      ScheduledTxnsCompanion(
        id: Value(id),
        title: Value(_strVal(m['title'], 'Scheduled')),
        type: Value(_strVal(m['type'], 'expense')),
        amountPaise: Value(_intVal(m['amountPaise'])),
        accountId: Value(_strVal(m['accountId'])),
        toAccountId: Value(_nullableStr(m['toAccountId'])),
        categoryId: Value(_nullableStr(m['categoryId'])),
        note: Value(_nullableStr(m['note'])),
        frequency: Value(_strVal(m['frequency'], 'monthly')),
        intervalCount: Value(_intVal(m['intervalCount'], 1)),
        nextRunMs: Value(_intVal(m['nextRunMs'])),
        reminderEnabled: Value(_boolVal(m['reminderEnabled'], true)),
        isActive: Value(_boolVal(m['isActive'], true)),
        createdAt: Value(_intVal(m['createdAt'])),
        updatedAt: Value(_intVal(m['updatedAt'])),
        deletedAt: Value(_nullableInt(m['deletedAt'])),
      );

  static SyncEnvelope lendingToEnvelope(Lending l) => SyncEnvelope(
        id: l.id,
        updatedAt: l.updatedAt,
        deletedAt: l.deletedAt,
        data: {
          'id': l.id,
          'personName': l.personName,
          'direction': l.direction,
          'amountPaise': l.amountPaise,
          'paidPaise': l.paidPaise,
          'dateMs': l.dateMs,
          'dueDateMs': l.dueDateMs,
          'note': l.note,
          'status': l.status,
          'reminderEnabled': l.reminderEnabled,
          'createdAt': l.createdAt,
          'updatedAt': l.updatedAt,
          'deletedAt': l.deletedAt,
        },
      );

  static LendingsCompanion lendingFromMap(
          String id, Map<String, dynamic> m) =>
      LendingsCompanion(
        id: Value(id),
        personName: Value(_strVal(m['personName'], 'Contact')),
        direction: Value(_strVal(m['direction'], 'lent')),
        amountPaise: Value(_intVal(m['amountPaise'])),
        paidPaise: Value(_intVal(m['paidPaise'])),
        dateMs: Value(_intVal(m['dateMs'])),
        dueDateMs: Value(_nullableInt(m['dueDateMs'])),
        note: Value(_nullableStr(m['note'])),
        status: Value(_strVal(m['status'], 'pending')),
        reminderEnabled: Value(_boolVal(m['reminderEnabled'], true)),
        createdAt: Value(_intVal(m['createdAt'])),
        updatedAt: Value(_intVal(m['updatedAt'])),
        deletedAt: Value(_nullableInt(m['deletedAt'])),
      );

  static SyncEnvelope lendingRepaymentToEnvelope(LendingRepayment r) =>
      SyncEnvelope(
        id: r.id,
        updatedAt: r.updatedAt,
        deletedAt: r.deletedAt,
        data: {
          'id': r.id,
          'lendingId': r.lendingId,
          'amountPaise': r.amountPaise,
          'dateMs': r.dateMs,
          'note': r.note,
          'linkedTransactionId': r.linkedTransactionId,
          'createdAt': r.createdAt,
          'updatedAt': r.updatedAt,
          'deletedAt': r.deletedAt,
        },
      );

  static LendingRepaymentsCompanion lendingRepaymentFromMap(
          String id, Map<String, dynamic> m) =>
      LendingRepaymentsCompanion(
        id: Value(id),
        lendingId: Value(_strVal(m['lendingId'])),
        amountPaise: Value(_intVal(m['amountPaise'])),
        dateMs: Value(_intVal(m['dateMs'])),
        note: Value(_nullableStr(m['note'])),
        linkedTransactionId: Value(_nullableStr(m['linkedTransactionId'])),
        createdAt: Value(_intVal(m['createdAt'])),
        updatedAt: Value(_intVal(m['updatedAt'])),
        deletedAt: Value(_nullableInt(m['deletedAt'])),
      );
}
