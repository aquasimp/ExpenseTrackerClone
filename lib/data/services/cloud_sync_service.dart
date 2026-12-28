import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:gist_money/data/db/app_database.dart';
import 'package:gist_money/data/services/sync_merge.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:workmanager/workmanager.dart';

const String kCloudSyncTask = 'gist_money_cloud_sync';
const String kCloudSyncUniqueName = 'gist_money_cloud_sync_oneoff';

class FirebaseNotConfiguredException implements Exception {
  const FirebaseNotConfiguredException();

  @override
  String toString() =>
      'Firebase is not configured yet. Follow the setup steps in docs/cloud-setup.md (flutterfire configure, SHA-1/SHA-256, Google provider, and Firestore) before signing in.';
}

class SyncBlockedSignOutException implements Exception {
  const SyncBlockedSignOutException(this.message);

  final String message;

  @override
  String toString() => message;
}

class SignInCancelledException implements Exception {
  const SignInCancelledException();
}

class CloudSyncService {
  CloudSyncService._();
  static final CloudSyncService instance = CloudSyncService._();

  bool _firebaseReady = false;
  bool _googleSignInReady = false;
  bool _syncInFlight = false;
  final ValueNotifier<bool> syncingNotifier = ValueNotifier<bool>(false);

  bool get isFirebaseReady => _firebaseReady;

  /// Safely initializes Firebase and enables Firestore offline persistence.
  /// Returns `false` cleanly if `google-services.json` / `firebase_options` is not yet configured.
  Future<bool> ensureFirebaseInitialized() async {
    if (_firebaseReady) return true;
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp();
      }
      FirebaseFirestore.instance.settings = const Settings(
        persistenceEnabled: true,
      );
      _firebaseReady = true;
      return true;
    } catch (_) {
      _firebaseReady = false;
      return false;
    }
  }

  Future<void> _ensureGoogleSignInInitialized() async {
    if (_googleSignInReady) return;
    await GoogleSignIn.instance.initialize();
    _googleSignInReady = true;
  }

  User? get currentFirebaseUser =>
      _firebaseReady ? FirebaseAuth.instance.currentUser : null;

  /// Connects [AppDatabase.onPendingSyncMarked] to WorkManager network-constrained sync.
  void attachDatabaseSyncHook(AppDatabase db) {
    AppDatabase.onPendingSyncMarked = () {
      unawaited(scheduleBackgroundSyncIfSignedIn(db));
    };
  }

  Future<void> scheduleBackgroundSyncIfSignedIn(AppDatabase db) async {
    final uid = await db.getSetting('firebase_uid');
    if (uid == null || uid.isEmpty) return;
    try {
      await Workmanager().registerOneOffTask(
        kCloudSyncUniqueName,
        kCloudSyncTask,
        constraints: Constraints(networkType: NetworkType.connected),
        existingWorkPolicy: ExistingWorkPolicy.replace,
        backoffPolicy: BackoffPolicy.exponential,
        backoffPolicyDelay: const Duration(seconds: 30),
      );
    } catch (_) {
      // Safe fallback in headless tests
    }
  }

  /// Signs in with Google via Firebase Auth (`google_sign_in` v7 API) and performs initial sync/merge.
  Future<void> signInWithGoogle(AppDatabase db) async {
    final ok = await ensureFirebaseInitialized();
    if (!ok) {
      throw const FirebaseNotConfiguredException();
    }

    await _ensureGoogleSignInInitialized();
    final GoogleSignInAccount googleAccount;
    try {
      googleAccount = await GoogleSignIn.instance.authenticate();
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) {
        throw const SignInCancelledException();
      }
      rethrow;
    }

    final idToken = googleAccount.authentication.idToken;
    String? accessToken;
    try {
      final authz = await googleAccount.authorizationClient
          .authorizationForScopes(['email', 'profile']);
      accessToken = authz?.accessToken;
    } catch (_) {}

    if (idToken == null || idToken.isEmpty) {
      throw StateError(
        'Google Sign-In did not return an ID token. Verify SHA-1/SHA-256 and Web Client ID in Firebase Console.',
      );
    }

    final credential = GoogleAuthProvider.credential(
      idToken: idToken,
      accessToken: accessToken,
    );

    final userCred =
        await FirebaseAuth.instance.signInWithCredential(credential);
    final user = userCred.user;
    if (user == null) {
      throw StateError('Google sign-in completed without a Firebase user.');
    }

    await db.setSetting('firebase_uid', user.uid);
    if (user.email != null && user.email!.isNotEmpty) {
      await db.setSetting('user_email', user.email!);
    }
    if (user.photoURL != null && user.photoURL!.isNotEmpty) {
      await db.setSetting('user_photo_url', user.photoURL!);
    }
    final currentName = await db.getSetting('profile_name');
    final googleName = user.displayName ?? googleAccount.displayName;
    if ((currentName == null || currentName == 'Guest User') &&
        googleName != null &&
        googleName.trim().isNotEmpty) {
      await db.setSetting('profile_name', googleName.trim());
    }

    await _initialSignInSync(db, user.uid);
  }

  /// Obtains Google OAuth headers for Drive `appDataFolder` scope using the active Google account.
  Future<Map<String, String>> authorizeDriveAppDataHeaders() async {
    final ok = await ensureFirebaseInitialized();
    if (!ok) {
      throw const FirebaseNotConfiguredException();
    }
    await _ensureGoogleSignInInitialized();
    const scope = 'https://www.googleapis.com/auth/drive.appdata';
    GoogleSignInAccount? account =
        await GoogleSignIn.instance.attemptLightweightAuthentication();
    account ??= await GoogleSignIn.instance.authenticate();

    final headers = await account.authorizationClient.authorizationHeaders(
      [scope],
      promptIfNecessary: true,
    );
    if (headers == null || headers['Authorization'] == null) {
      throw StateError('Google Drive authorization was not granted.');
    }
    return headers;
  }

  /// First sign-in rule:
  /// If cloud has 0 documents, upload all local Guest data.
  /// If cloud already has documents, perform full union-by-id LWW merge so neither side is lost.
  Future<void> _initialSignInSync(AppDatabase db, String uid) async {
    syncingNotifier.value = true;
    try {
      final firestore = FirebaseFirestore.instance;
      final userDoc = firestore.collection('users').doc(uid);

      var cloudHasData = false;
      for (final col in SyncCollections.all) {
        final probe = await userDoc
            .collection(col)
            .limit(1)
            .get(const GetOptions(source: Source.server))
            .timeout(const Duration(seconds: 15));
        if (probe.docs.isNotEmpty) {
          cloudHasData = true;
          break;
        }
      }

      final syncTs = AppDatabase.nowMs();
      if (!cloudHasData) {
        await _pushLocalChangesSince(db, firestore, uid, sinceMs: 0);
        await _pushProfilePreferences(db, firestore, uid);
      } else {
        await _fullMergeWithCloud(db, firestore, uid);
      }

      await db.setSetting('last_synced_at', syncTs.toString());
      await db.setSetting('pending_changes', 'false');
    } finally {
      syncingNotifier.value = false;
    }
  }

  /// Quota-friendly incremental sync using `last_synced_at` cursor.
  Future<void> syncNow(AppDatabase db) async {
    if (_syncInFlight) return;
    final ok = await ensureFirebaseInitialized();
    if (!ok) {
      throw const FirebaseNotConfiguredException();
    }
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw StateError('Sign in with Google before backing up to the cloud.');
    }

    _syncInFlight = true;
    syncingNotifier.value = true;
    try {
      final firestore = FirebaseFirestore.instance;
      final lastSyncedRaw = await db.getSetting('last_synced_at');
      final sinceMs = int.tryParse(lastSyncedRaw ?? '') ?? 0;

      if (sinceMs == 0) {
        await _initialSignInSync(db, user.uid);
        return;
      }

      final syncTs = AppDatabase.nowMs();
      // Pull newer remote changes first, resolve LWW against local changes, then push local winners.
      await _incrementalSync(db, firestore, user.uid, sinceMs: sinceMs);
      await _pushProfilePreferences(db, firestore, user.uid);

      await db.setSetting('last_synced_at', syncTs.toString());
      await db.setSetting('pending_changes', 'false');
    } finally {
      _syncInFlight = false;
      syncingNotifier.value = false;
    }
  }

  /// Background entrypoint called by WorkManager.
  Future<bool> runBackgroundSync(AppDatabase db) async {
    final ready = await ensureFirebaseInitialized();
    if (!ready) return true;
    if (FirebaseAuth.instance.currentUser == null) return true;
    try {
      await syncNow(db);
      return true;
    } catch (_) {
      return false; // Triggers WorkManager exponential backoff retry
    }
  }

  /// Sign out: blocked if pending changes fail to sync (e.g. offline), then wipes local DB cleanly to Guest.
  Future<void> signOut(AppDatabase db) async {
    final pending = (await db.getSetting('pending_changes')) == 'true';
    final hasUser =
        await ensureFirebaseInitialized() &&
        FirebaseAuth.instance.currentUser != null;

    if (pending && hasUser) {
      try {
        await syncNow(db);
      } catch (e) {
        throw SyncBlockedSignOutException(
          'Pending changes could not be backed up. Please connect to the internet and wait for sync to finish before signing out. ($e)',
        );
      }
      final stillPending = (await db.getSetting('pending_changes')) == 'true';
      if (stillPending) {
        throw const SyncBlockedSignOutException(
          'Pending changes remain unsynced. Retry Backup now before signing out.',
        );
      }
    }

    if (_firebaseReady) {
      await FirebaseAuth.instance.signOut();
    }
    try {
      await _ensureGoogleSignInInitialized();
      await GoogleSignIn.instance.signOut();
    } catch (_) {}

    await db.resetAllData();
  }

  Future<void> _pushProfilePreferences(
    AppDatabase db,
    FirebaseFirestore firestore,
    String uid,
  ) async {
    final prefs = <String, dynamic>{
      'updatedAt': AppDatabase.nowMs(),
      'profile_name': await db.getSetting('profile_name'),
      'currency_symbol': await db.getSetting('currency_symbol'),
      'currency_code': await db.getSetting('currency_code'),
      'default_account_id': await db.getSetting('default_account_id'),
      'first_day_of_week': await db.getSetting('first_day_of_week'),
      'first_day_of_month': await db.getSetting('first_day_of_month'),
      'date_format': await db.getSetting('date_format'),
      'use_24h_time': await db.getSetting('use_24h_time'),
    };
    await firestore
        .collection('users')
        .doc(uid)
        .collection('meta')
        .doc('preferences')
        .set(prefs, SetOptions(merge: true))
        .timeout(const Duration(seconds: 15));
  }

  Future<void> _pushLocalChangesSince(
    AppDatabase db,
    FirebaseFirestore firestore,
    String uid, {
    required int sinceMs,
  }) async {
    final userDoc = firestore.collection('users').doc(uid);

    final colMap = <String, List<SyncEnvelope>>{
      SyncCollections.accounts: (await db.getAccountsSince(sinceMs))
          .map(SyncSerializers.accountToEnvelope)
          .toList(growable: false),
      SyncCollections.categories: (await db.getCategoriesSince(sinceMs))
          .map(SyncSerializers.categoryToEnvelope)
          .toList(growable: false),
      SyncCollections.tags: (await db.getTagsSince(sinceMs))
          .map(SyncSerializers.tagToEnvelope)
          .toList(growable: false),
      SyncCollections.transactions: (await db.getTransactionsSince(sinceMs))
          .map(SyncSerializers.transactionToEnvelope)
          .toList(growable: false),
      SyncCollections.transactionTags:
          (await db.getTransactionTagsSince(sinceMs))
              .map(SyncSerializers.transactionTagToEnvelope)
              .toList(growable: false),
      SyncCollections.budgets: (await db.getBudgetsSince(sinceMs))
          .map(SyncSerializers.budgetToEnvelope)
          .toList(growable: false),
      SyncCollections.scheduledTxns: (await db.getScheduledTxnsSince(sinceMs))
          .map(SyncSerializers.scheduledToEnvelope)
          .toList(growable: false),
      SyncCollections.lendings: (await db.getLendingsSince(sinceMs))
          .map(SyncSerializers.lendingToEnvelope)
          .toList(growable: false),
      SyncCollections.lendingRepayments:
          (await db.getLendingRepaymentsSince(sinceMs))
              .map(SyncSerializers.lendingRepaymentToEnvelope)
              .toList(growable: false),
    };

    await _commitEnvelopeWrites(firestore, userDoc, colMap);
  }

  Future<void> _fullMergeWithCloud(
    AppDatabase db,
    FirebaseFirestore firestore,
    String uid,
  ) async {
    await _syncCollections(db, firestore, uid, sinceMs: null);
    final prefSnap = await firestore
        .collection('users')
        .doc(uid)
        .collection('meta')
        .doc('preferences')
        .get(const GetOptions(source: Source.server));
    final pData = prefSnap.data();
    if (pData != null) {
      for (final key in const [
        'currency_symbol',
        'currency_code',
        'default_account_id',
        'first_day_of_week',
        'first_day_of_month',
        'date_format',
        'use_24h_time',
      ]) {
        final v = pData[key]?.toString();
        if (v != null && v.isNotEmpty) {
          await db.setSetting(key, v);
        }
      }
    }
  }

  Future<void> _incrementalSync(
    AppDatabase db,
    FirebaseFirestore firestore,
    String uid, {
    required int sinceMs,
  }) async {
    await _syncCollections(db, firestore, uid, sinceMs: sinceMs);
  }

  Future<void> _syncCollections(
    AppDatabase db,
    FirebaseFirestore firestore,
    String uid, {
    required int? sinceMs,
  }) async {
    final userDoc = firestore.collection('users').doc(uid);

    // Fetch local records once (full for initial merge, or all local modified sinceMs vs remote modified sinceMs;
    // comparing against full local index prevents stale overwrites if clock drifted slightly).
    final localAll = <String, List<SyncEnvelope>>{
      SyncCollections.accounts: (await db.getAccountsSince(0))
          .map(SyncSerializers.accountToEnvelope)
          .toList(growable: false),
      SyncCollections.categories: (await db.getCategoriesSince(0))
          .map(SyncSerializers.categoryToEnvelope)
          .toList(growable: false),
      SyncCollections.tags: (await db.getTagsSince(0))
          .map(SyncSerializers.tagToEnvelope)
          .toList(growable: false),
      SyncCollections.transactions: (await db.getTransactionsSince(0))
          .map(SyncSerializers.transactionToEnvelope)
          .toList(growable: false),
      SyncCollections.transactionTags: (await db.getTransactionTagsSince(0))
          .map(SyncSerializers.transactionTagToEnvelope)
          .toList(growable: false),
      SyncCollections.budgets: (await db.getBudgetsSince(0))
          .map(SyncSerializers.budgetToEnvelope)
          .toList(growable: false),
      SyncCollections.scheduledTxns: (await db.getScheduledTxnsSince(0))
          .map(SyncSerializers.scheduledToEnvelope)
          .toList(growable: false),
      SyncCollections.lendings: (await db.getLendingsSince(0))
          .map(SyncSerializers.lendingToEnvelope)
          .toList(growable: false),
      SyncCollections.lendingRepayments: (await db.getLendingRepaymentsSince(0))
          .map(SyncSerializers.lendingRepaymentToEnvelope)
          .toList(growable: false),
    };

    final pushMap = <String, List<SyncEnvelope>>{};
    final applyRemote = <String, List<SyncEnvelope>>{};

    for (final col in SyncCollections.all) {
      final ref = userDoc.collection(col);
      final snap = sinceMs == null
          ? await ref
              .get(const GetOptions(source: Source.server))
              .timeout(const Duration(seconds: 15))
          : await ref
              .where('updatedAt', isGreaterThan: sinceMs)
              .get(const GetOptions(source: Source.server))
              .timeout(const Duration(seconds: 15));

      final remoteEnvelopes = snap.docs.map((d) {
        final data = d.data();
        final upd = (data['updatedAt'] as num?)?.toInt() ?? 0;
        final del = (data['deletedAt'] as num?)?.toInt();
        return SyncEnvelope(
          id: d.id,
          updatedAt: upd,
          deletedAt: del,
          data: data,
        );
      }).toList(growable: false);

      final localList = localAll[col]!;
      if (sinceMs == null) {
        final plan = resolveLwwMerge(local: localList, remote: remoteEnvelopes);
        applyRemote[col] = plan.applyRemoteToLocal;
        if (plan.pushLocalToRemote.isNotEmpty) {
          pushMap[col] = plan.pushLocalToRemote;
        }
      } else {
        // Incremental: remote changed docs win if newer than local; local dirty docs push if newer than remote.
        final plan = resolveLwwMerge(local: localList, remote: remoteEnvelopes);
        applyRemote[col] = plan.applyRemoteToLocal;

        final remoteById = {for (final r in remoteEnvelopes) r.id: r};
        final toPush = localList.where((l) {
          if (l.updatedAt <= sinceMs) return false;
          final r = remoteById[l.id];
          return r == null || l.updatedAt > r.updatedAt;
        }).toList(growable: false);
        if (toPush.isNotEmpty) {
          pushMap[col] = toPush;
        }
      }
    }

    await db.applySyncedBatch(
      accountsList: (applyRemote[SyncCollections.accounts] ?? const [])
          .map((e) => SyncSerializers.accountFromMap(e.id, e.data))
          .toList(growable: false),
      categoriesList: (applyRemote[SyncCollections.categories] ?? const [])
          .map((e) => SyncSerializers.categoryFromMap(e.id, e.data))
          .toList(growable: false),
      tagsList: (applyRemote[SyncCollections.tags] ?? const [])
          .map((e) => SyncSerializers.tagFromMap(e.id, e.data))
          .toList(growable: false),
      txnsList: (applyRemote[SyncCollections.transactions] ?? const [])
          .map((e) => SyncSerializers.transactionFromMap(e.id, e.data))
          .toList(growable: false),
      txnTagsList: (applyRemote[SyncCollections.transactionTags] ?? const [])
          .map((e) => SyncSerializers.transactionTagFromMap(e.data))
          .toList(growable: false),
      budgetsList: (applyRemote[SyncCollections.budgets] ?? const [])
          .map((e) => SyncSerializers.budgetFromMap(e.id, e.data))
          .toList(growable: false),
      scheduledList: (applyRemote[SyncCollections.scheduledTxns] ?? const [])
          .map((e) => SyncSerializers.scheduledFromMap(e.id, e.data))
          .toList(growable: false),
      lendingsList: (applyRemote[SyncCollections.lendings] ?? const [])
          .map((e) => SyncSerializers.lendingFromMap(e.id, e.data))
          .toList(growable: false),
      repaymentsList:
          (applyRemote[SyncCollections.lendingRepayments] ?? const [])
              .map((e) => SyncSerializers.lendingRepaymentFromMap(e.id, e.data))
              .toList(growable: false),
    );

    if (pushMap.isNotEmpty) {
      await _commitEnvelopeWrites(firestore, userDoc, pushMap);
    }
  }

  Future<void> _commitEnvelopeWrites(
    FirebaseFirestore firestore,
    DocumentReference<Map<String, dynamic>> userDoc,
    Map<String, List<SyncEnvelope>> colMap,
  ) async {
    var batch = firestore.batch();
    var count = 0;

    for (final entry in colMap.entries) {
      final colRef = userDoc.collection(entry.key);
      for (final item in entry.value) {
        batch.set(colRef.doc(item.id), item.data, SetOptions(merge: true));
        count++;
        if (count >= 400) {
          await batch.commit().timeout(const Duration(seconds: 15));
          batch = firestore.batch();
          count = 0;
        }
      }
    }

    if (count > 0) {
      await batch.commit().timeout(const Duration(seconds: 15));
    }
  }
}
