import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

/// Local SQLite cache: favorites, recently viewed, and the OFFLINE WRITE
/// QUEUE for workout sets recorded without connectivity (synced later with
/// idempotent `client_uuid` keys — see docs/ARCHITECTURE.md §2 offline).
class LocalCache {
  LocalCache._(this._db);

  final Database _db;
  static LocalCache? _instance;

  static Future<LocalCache> instance() async {
    if (_instance != null) return _instance!;
    final dir = await getApplicationDocumentsDirectory();
    final db = await openDatabase(
      p.join(dir.path, 'flexanatomy.db'),
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE favorites (
            user_id TEXT NOT NULL,
            entity_type TEXT NOT NULL,
            entity_id TEXT NOT NULL,
            created_at INTEGER NOT NULL,
            PRIMARY KEY (user_id, entity_type, entity_id)
          )''');
        await db.execute('''
          CREATE TABLE recent_exercises (
            user_id TEXT NOT NULL,
            exercise_slug TEXT NOT NULL,
            viewed_at INTEGER NOT NULL,
            PRIMARY KEY (user_id, exercise_slug)
          )''');
        await db.execute('''
          CREATE TABLE offline_sets (
            client_uuid TEXT PRIMARY KEY,
            session_exercise_id TEXT NOT NULL,
            set_number INTEGER NOT NULL,
            reps INTEGER NOT NULL,
            weight_kg REAL NOT NULL,
            is_warmup INTEGER NOT NULL DEFAULT 0,
            created_at INTEGER NOT NULL,
            synced INTEGER NOT NULL DEFAULT 0
          )''');
        await db.execute('CREATE INDEX idx_offline_sets_synced ON offline_sets(synced)');
        await db.execute('''
          CREATE TABLE kv (
            key TEXT PRIMARY KEY,
            value TEXT NOT NULL,
            expires_at INTEGER
          )''');
      },
    );
    _instance = LocalCache._(db);
    return _instance!;
  }

  // ------------------------------------------------------------- favorites --
  Future<void> upsertFavorite(String userId, String entityType, String entityId) =>
      _db.insert(
        'favorites',
        {
          'user_id': userId,
          'entity_type': entityType,
          'entity_id': entityId,
          'created_at': DateTime.now().millisecondsSinceEpoch,
        },
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );

  Future<void> removeFavorite(String userId, String entityType, String entityId) => _db.delete(
        'favorites',
        where: 'user_id = ? AND entity_type = ? AND entity_id = ?',
        whereArgs: [userId, entityType, entityId],
      );

  Future<Set<String>> favoriteIds(String userId, String entityType) async {
    final rows = await _db.query('favorites',
        columns: ['entity_id'], where: 'user_id = ? AND entity_type = ?', whereArgs: [userId, entityType]);
    return rows.map((r) => r['entity_id'] as String).toSet();
  }

  // -------------------------------------------------------- recently viewed --
  Future<void> markViewed(String userId, String exerciseSlug) => _db.insert(
        'recent_exercises',
        {
          'user_id': userId,
          'exercise_slug': exerciseSlug,
          'viewed_at': DateTime.now().millisecondsSinceEpoch,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

  Future<List<String>> recentSlugs(String userId, {int limit = 12}) async {
    final rows = await _db.query('recent_exercises',
        columns: ['exercise_slug'],
        where: 'user_id = ?',
        whereArgs: [userId],
        orderBy: 'viewed_at DESC',
        limit: limit);
    return rows.map((r) => r['exercise_slug'] as String).toList();
  }

  // ------------------------------------------------------- offline set queue --
  /// Queue a set recorded while offline. `clientUuid` is the idempotency key —
  /// the server unique index prevents duplicates on re-sync.
  Future<void> queueOfflineSet({
    required String clientUuid,
    required String sessionExerciseId,
    required int setNumber,
    required int reps,
    required double weightKg,
    bool isWarmup = false,
  }) =>
      _db.insert(
        'offline_sets',
        {
          'client_uuid': clientUuid,
          'session_exercise_id': sessionExerciseId,
          'set_number': setNumber,
          'reps': reps,
          'weight_kg': weightKg,
          'is_warmup': isWarmup ? 1 : 0,
          'created_at': DateTime.now().millisecondsSinceEpoch,
        },
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );

  Future<List<Map<String, dynamic>>> pendingOfflineSets() =>
      _db.query('offline_sets', where: 'synced = 0', orderBy: 'created_at ASC');

  Future<void> markSynced(List<String> clientUuids) async {
    if (clientUuids.isEmpty) return;
    final batch = _db.batch();
    for (final uuid in clientUuids) {
      batch.update('offline_sets', {'synced': 1}, where: 'client_uuid = ?', whereArgs: [uuid]);
    }
    await batch.commit(noResult: true);
  }

  // ------------------------------------------------------------ kv / ttl ----
  Future<void> setCached(String key, String value, {Duration? ttl}) => _db.insert(
        'kv',
        {
          'key': key,
          'value': value,
          'expires_at':
              ttl == null ? null : DateTime.now().add(ttl).millisecondsSinceEpoch,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

  Future<String?> getCached(String key) async {
    final rows = await _db.query('kv',
        where: 'key = ? AND (expires_at IS NULL OR expires_at > ?)',
        whereArgs: [key, DateTime.now().millisecondsSinceEpoch],
        limit: 1);
    if (rows.isEmpty) return null;
    return rows.first['value'] as String;
  }
}

final localCacheProvider = FutureProvider<LocalCache>((ref) => LocalCache.instance());
