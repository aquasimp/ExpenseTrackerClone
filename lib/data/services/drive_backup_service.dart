import 'dart:convert';
import 'dart:io';

import 'package:gist_money/data/db/app_database.dart';
import 'package:gist_money/data/services/cloud_sync_service.dart';
import 'package:gist_money/data/services/sync_merge.dart';

class DriveBackupMetadata {
  const DriveBackupMetadata({
    required this.fileId,
    required this.name,
    this.modifiedTimeIso,
    this.sizeBytes,
  });

  final String fileId;
  final String name;
  final String? modifiedTimeIso;
  final int? sizeBytes;
}

class DriveBackupService {
  DriveBackupService._();
  static final DriveBackupService instance = DriveBackupService._();

  static const String backupFileName = 'gist_money_backup.json';

  /// Builds a portable JSON snapshot of all Drift entities (excluding local attachments).
  Future<String> buildBackupJson(AppDatabase db) async {
    final payload = <String, dynamic>{
      'schemaVersion': 1,
      'exportedAtMs': AppDatabase.nowMs(),
      'preferences': {
        'profile_name': await db.getSetting('profile_name'),
        'currency_symbol': await db.getSetting('currency_symbol'),
        'currency_code': await db.getSetting('currency_code'),
        'default_account_id': await db.getSetting('default_account_id'),
        'first_day_of_week': await db.getSetting('first_day_of_week'),
        'first_day_of_month': await db.getSetting('first_day_of_month'),
        'date_format': await db.getSetting('date_format'),
        'use_24h_time': await db.getSetting('use_24h_time'),
      },
      'collections': {
        SyncCollections.accounts: (await db.getAccountsSince(0))
            .map((e) => SyncSerializers.accountToEnvelope(e).data)
            .toList(growable: false),
        SyncCollections.categories: (await db.getCategoriesSince(0))
            .map((e) => SyncSerializers.categoryToEnvelope(e).data)
            .toList(growable: false),
        SyncCollections.tags: (await db.getTagsSince(0))
            .map((e) => SyncSerializers.tagToEnvelope(e).data)
            .toList(growable: false),
        SyncCollections.transactions: (await db.getTransactionsSince(0))
            .map((e) => SyncSerializers.transactionToEnvelope(e).data)
            .toList(growable: false),
        SyncCollections.transactionTags: (await db.getTransactionTagsSince(0))
            .map((e) => SyncSerializers.transactionTagToEnvelope(e).data)
            .toList(growable: false),
        SyncCollections.budgets: (await db.getBudgetsSince(0))
            .map((e) => SyncSerializers.budgetToEnvelope(e).data)
            .toList(growable: false),
        SyncCollections.scheduledTxns: (await db.getScheduledTxnsSince(0))
            .map((e) => SyncSerializers.scheduledToEnvelope(e).data)
            .toList(growable: false),
        SyncCollections.lendings: (await db.getLendingsSince(0))
            .map((e) => SyncSerializers.lendingToEnvelope(e).data)
            .toList(growable: false),
        SyncCollections.lendingRepayments:
            (await db.getLendingRepaymentsSince(0))
                .map((e) => SyncSerializers.lendingRepaymentToEnvelope(e).data)
                .toList(growable: false),
      },
    };
    return jsonEncode(payload);
  }

  /// Restores a Drive backup JSON snapshot into [db] using union-by-id LWW merge.
  /// Returns total restored/updated records applied locally.
  Future<int> restoreFromBackupJson(AppDatabase db, String jsonStr) async {
    final decoded = jsonDecode(jsonStr);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Invalid backup JSON format.');
    }
    final collections = decoded['collections'];
    if (collections is! Map<String, dynamic>) {
      throw const FormatException('Missing collections block in backup.');
    }

    List<SyncEnvelope> parseCol(String key) {
      final raw = collections[key];
      if (raw is! List) return const [];
      return raw.whereType<Map>().map((item) {
        final m = Map<String, dynamic>.from(item);
        final id = (m['id'] ?? '').toString();
        final upd = (m['updatedAt'] as num?)?.toInt() ?? 0;
        final del = (m['deletedAt'] as num?)?.toInt();
        return SyncEnvelope(id: id, updatedAt: upd, deletedAt: del, data: m);
      }).toList(growable: false);
    }

    final accPlan = resolveLwwMerge(
      local: (await db.getAccountsSince(0))
          .map(SyncSerializers.accountToEnvelope)
          .toList(growable: false),
      remote: parseCol(SyncCollections.accounts),
    );
    final catPlan = resolveLwwMerge(
      local: (await db.getCategoriesSince(0))
          .map(SyncSerializers.categoryToEnvelope)
          .toList(growable: false),
      remote: parseCol(SyncCollections.categories),
    );
    final tagPlan = resolveLwwMerge(
      local: (await db.getTagsSince(0))
          .map(SyncSerializers.tagToEnvelope)
          .toList(growable: false),
      remote: parseCol(SyncCollections.tags),
    );
    final txnPlan = resolveLwwMerge(
      local: (await db.getTransactionsSince(0))
          .map(SyncSerializers.transactionToEnvelope)
          .toList(growable: false),
      remote: parseCol(SyncCollections.transactions),
    );
    final ttPlan = resolveLwwMerge(
      local: (await db.getTransactionTagsSince(0))
          .map(SyncSerializers.transactionTagToEnvelope)
          .toList(growable: false),
      remote: parseCol(SyncCollections.transactionTags),
    );
    final bdgPlan = resolveLwwMerge(
      local: (await db.getBudgetsSince(0))
          .map(SyncSerializers.budgetToEnvelope)
          .toList(growable: false),
      remote: parseCol(SyncCollections.budgets),
    );
    final schPlan = resolveLwwMerge(
      local: (await db.getScheduledTxnsSince(0))
          .map(SyncSerializers.scheduledToEnvelope)
          .toList(growable: false),
      remote: parseCol(SyncCollections.scheduledTxns),
    );
    final lendPlan = resolveLwwMerge(
      local: (await db.getLendingsSince(0))
          .map(SyncSerializers.lendingToEnvelope)
          .toList(growable: false),
      remote: parseCol(SyncCollections.lendings),
    );
    final repPlan = resolveLwwMerge(
      local: (await db.getLendingRepaymentsSince(0))
          .map(SyncSerializers.lendingRepaymentToEnvelope)
          .toList(growable: false),
      remote: parseCol(SyncCollections.lendingRepayments),
    );

    await db.applySyncedBatch(
      accountsList: accPlan.applyRemoteToLocal
          .map((e) => SyncSerializers.accountFromMap(e.id, e.data))
          .toList(growable: false),
      categoriesList: catPlan.applyRemoteToLocal
          .map((e) => SyncSerializers.categoryFromMap(e.id, e.data))
          .toList(growable: false),
      tagsList: tagPlan.applyRemoteToLocal
          .map((e) => SyncSerializers.tagFromMap(e.id, e.data))
          .toList(growable: false),
      txnsList: txnPlan.applyRemoteToLocal
          .map((e) => SyncSerializers.transactionFromMap(e.id, e.data))
          .toList(growable: false),
      txnTagsList: ttPlan.applyRemoteToLocal
          .map((e) => SyncSerializers.transactionTagFromMap(e.data))
          .toList(growable: false),
      budgetsList: bdgPlan.applyRemoteToLocal
          .map((e) => SyncSerializers.budgetFromMap(e.id, e.data))
          .toList(growable: false),
      scheduledList: schPlan.applyRemoteToLocal
          .map((e) => SyncSerializers.scheduledFromMap(e.id, e.data))
          .toList(growable: false),
      lendingsList: lendPlan.applyRemoteToLocal
          .map((e) => SyncSerializers.lendingFromMap(e.id, e.data))
          .toList(growable: false),
      repaymentsList: repPlan.applyRemoteToLocal
          .map((e) => SyncSerializers.lendingRepaymentFromMap(e.id, e.data))
          .toList(growable: false),
    );

    final prefs = decoded['preferences'];
    if (prefs is Map) {
      for (final key in const [
        'currency_symbol',
        'currency_code',
        'default_account_id',
        'first_day_of_week',
        'first_day_of_month',
        'date_format',
        'use_24h_time',
      ]) {
        final v = prefs[key]?.toString();
        if (v != null && v.isNotEmpty) {
          await db.setSetting(key, v);
        }
      }
    }

    final appliedCount = accPlan.applyRemoteToLocal.length +
        catPlan.applyRemoteToLocal.length +
        tagPlan.applyRemoteToLocal.length +
        txnPlan.applyRemoteToLocal.length +
        ttPlan.applyRemoteToLocal.length +
        bdgPlan.applyRemoteToLocal.length +
        schPlan.applyRemoteToLocal.length +
        lendPlan.applyRemoteToLocal.length +
        repPlan.applyRemoteToLocal.length;

    if (appliedCount > 0) {
      await db.markPendingSync();
    }
    return appliedCount;
  }

  /// Uploads (creates or updates) the backup snapshot in Google Drive's hidden `appDataFolder`.
  Future<DriveBackupMetadata> backupToDrive(AppDatabase db) async {
    final headers =
        await CloudSyncService.instance.authorizeDriveAppDataHeaders();
    final jsonBody = await buildBackupJson(db);
    final existing = await _findLatestBackup(headers);

    final client = HttpClient();
    try {
      const boundary = 'gist_money_drive_boundary_v1';
      final metaMap = existing == null
          ? {'name': backupFileName, 'parents': ['appDataFolder']}
          : {'name': backupFileName};

      final multipartBody = StringBuffer()
        ..write('--$boundary\r\n')
        ..write('Content-Type: application/json; charset=UTF-8\r\n\r\n')
        ..write(jsonEncode(metaMap))
        ..write('\r\n--$boundary\r\n')
        ..write('Content-Type: application/json; charset=UTF-8\r\n\r\n')
        ..write(jsonBody)
        ..write('\r\n--$boundary--');

      final uri = existing == null
          ? Uri.parse(
              'https://www.googleapis.com/upload/drive/v3/files?uploadType=multipart&fields=id,name,modifiedTime,size',
            )
          : Uri.parse(
              'https://www.googleapis.com/upload/drive/v3/files/${existing.fileId}?uploadType=multipart&fields=id,name,modifiedTime,size',
            );

      final request = existing == null
          ? await client.postUrl(uri)
          : await client.patchUrl(uri);

      headers.forEach(request.headers.set);
      request.headers.set(
        HttpHeaders.contentTypeHeader,
        'multipart/related; boundary=$boundary',
      );
      request.add(utf8.encode(multipartBody.toString()));

      final response = await request.close();
      final body = await utf8.decoder.bind(response).join();
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw HttpException(
          'Drive backup failed (${response.statusCode}): $body',
          uri: uri,
        );
      }

      final map = jsonDecode(body) as Map<String, dynamic>;
      await db.setSetting(
        'last_drive_backup_at',
        AppDatabase.nowMs().toString(),
      );
      return DriveBackupMetadata(
        fileId: (map['id'] ?? '').toString(),
        name: (map['name'] ?? backupFileName).toString(),
        modifiedTimeIso: map['modifiedTime']?.toString(),
        sizeBytes: int.tryParse((map['size'] ?? '').toString()),
      );
    } finally {
      client.close(force: true);
    }
  }

  /// Queries Google Drive `appDataFolder` for the latest `gist_money_backup.json` metadata.
  Future<DriveBackupMetadata?> findLatestDriveBackup() async {
    final headers =
        await CloudSyncService.instance.authorizeDriveAppDataHeaders();
    return _findLatestBackup(headers);
  }

  /// Downloads and restores the latest backup from Google Drive `appDataFolder`.
  Future<int> restoreLatestFromDrive(AppDatabase db, String fileId) async {
    final headers =
        await CloudSyncService.instance.authorizeDriveAppDataHeaders();
    final uri = Uri.parse(
      'https://www.googleapis.com/drive/v3/files/$fileId?alt=media',
    );
    final client = HttpClient();
    try {
      final req = await client.getUrl(uri);
      headers.forEach(req.headers.set);
      final resp = await req.close();
      final body = await utf8.decoder.bind(resp).join();
      if (resp.statusCode < 200 || resp.statusCode >= 300) {
        throw HttpException(
          'Drive download failed (${resp.statusCode}): $body',
          uri: uri,
        );
      }
      return await restoreFromBackupJson(db, body);
    } finally {
      client.close(force: true);
    }
  }

  Future<DriveBackupMetadata?> _findLatestBackup(
    Map<String, String> headers,
  ) async {
    final uri = Uri.https('www.googleapis.com', '/drive/v3/files', {
      'spaces': 'appDataFolder',
      'q': "name = '$backupFileName' and trashed = false",
      'fields': 'files(id,name,modifiedTime,size)',
      'orderBy': 'modifiedTime desc',
      'pageSize': '1',
    });
    final client = HttpClient();
    try {
      final req = await client.getUrl(uri);
      headers.forEach(req.headers.set);
      final resp = await req.close();
      final body = await utf8.decoder.bind(resp).join();
      if (resp.statusCode < 200 || resp.statusCode >= 300) {
        throw HttpException(
          'Drive lookup failed (${resp.statusCode}): $body',
          uri: uri,
        );
      }
      final map = jsonDecode(body) as Map<String, dynamic>;
      final files = map['files'];
      if (files is! List || files.isEmpty) return null;
      final first = Map<String, dynamic>.from(files.first as Map);
      return DriveBackupMetadata(
        fileId: (first['id'] ?? '').toString(),
        name: (first['name'] ?? backupFileName).toString(),
        modifiedTimeIso: first['modifiedTime']?.toString(),
        sizeBytes: int.tryParse((first['size'] ?? '').toString()),
      );
    } finally {
      client.close(force: true);
    }
  }
}
