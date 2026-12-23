import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../core/constants/app_constants.dart';
import '../models/audit_log_entry.dart';
import '../models/location_record.dart';
import '../models/safe_zone.dart';

/// Local SQLite cache for offline GPS queue, client-side geofences,
/// joint-oversight audit log, and 7-day automatic retention cleanup.
class LocalDbService {
  static Database? _database;
  static const String _tableLocations = 'locations';
  static const String _tableSafeZones = 'safe_zones';
  static const String _tableAuditLogs = 'audit_logs';

  Future<Database> get database async {
    if (_database != null) return _database!;
    final dbDir = await getDatabasesPath();
    final dbPath = p.join(dbDir, 'guardian_track.db');

    _database = await openDatabase(
      dbPath,
      version: 2,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE $_tableLocations (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            device_id TEXT NOT NULL,
            latitude REAL NOT NULL,
            longitude REAL NOT NULL,
            speed REAL NOT NULL,
            accuracy REAL NOT NULL,
            battery_level INTEGER NOT NULL,
            timestamp_ms INTEGER NOT NULL,
            source TEXT NOT NULL DEFAULT 'gps',
            synced INTEGER NOT NULL DEFAULT 0
          )
        ''');
        await db.execute(
          'CREATE INDEX idx_locations_synced_ts ON $_tableLocations(synced, timestamp_ms)',
        );
        await db.execute(
          'CREATE INDEX idx_locations_device_ts ON $_tableLocations(device_id, timestamp_ms)',
        );
        await _createV2Tables(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await _createV2Tables(db);
        }
      },
    );
    return _database!;
  }

  Future<void> _createV2Tables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $_tableSafeZones (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        latitude REAL NOT NULL,
        longitude REAL NOT NULL,
        radius_meters REAL NOT NULL DEFAULT 200.0,
        enabled INTEGER NOT NULL DEFAULT 1,
        last_inside INTEGER
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $_tableAuditLogs (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        event_type TEXT NOT NULL,
        detail TEXT NOT NULL,
        timestamp_ms INTEGER NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_audit_ts ON $_tableAuditLogs(timestamp_ms)',
    );
  }

  // ---- Locations ----

  Future<int> insertLocation(LocationRecord record) async {
    final db = await database;
    return db.insert(_tableLocations, record.toSqliteMap());
  }

  Future<List<LocationRecord>> getUnsyncedLocations({int limit = 200}) async {
    final db = await database;
    final rows = await db.query(
      _tableLocations,
      where: 'synced = ?',
      whereArgs: [0],
      orderBy: 'timestamp_ms ASC',
      limit: limit,
    );
    return rows.map(LocationRecord.fromSqliteMap).toList();
  }

  Future<int> countUnsyncedLocations() async {
    final db = await database;
    final result = await db.rawQuery(
      'SELECT COUNT(*) as cnt FROM $_tableLocations WHERE synced = 0',
    );
    return Sqflite.firstIntValue(result) ?? 0;
  }

  Future<void> markSynced(List<int> ids) async {
    if (ids.isEmpty) return;
    final db = await database;
    final placeholders = List.filled(ids.length, '?').join(',');
    await db.rawUpdate(
      'UPDATE $_tableLocations SET synced = 1 WHERE id IN ($placeholders)',
      ids,
    );
  }

  Future<int> deleteSyncedRecords() async {
    final db = await database;
    return db.delete(_tableLocations, where: 'synced = 1');
  }

  Future<int> pruneOlderThan({
    int retentionDays = AppConstants.offlineRetentionDays,
  }) async {
    final db = await database;
    final cutoffMs = DateTime.now()
        .subtract(Duration(days: retentionDays))
        .millisecondsSinceEpoch;
    final deletedLocs = await db.delete(
      _tableLocations,
      where: 'timestamp_ms < ?',
      whereArgs: [cutoffMs],
    );
    await db.delete(
      _tableAuditLogs,
      where: 'timestamp_ms < ?',
      whereArgs: [cutoffMs],
    );
    return deletedLocs;
  }

  Future<List<LocationRecord>> getRecentHistory({
    String? deviceId,
    int limit = 200,
  }) async {
    final db = await database;
    final rows = await db.query(
      _tableLocations,
      where: deviceId != null && deviceId.isNotEmpty ? 'device_id = ?' : null,
      whereArgs: deviceId != null && deviceId.isNotEmpty ? [deviceId] : null,
      orderBy: 'timestamp_ms DESC',
      limit: limit,
    );
    return rows.map(LocationRecord.fromSqliteMap).toList();
  }

  // ---- Safe Zones (Client-Side Geofences) ----

  Future<int> insertSafeZone(SafeZone zone) async {
    final db = await database;
    return db.insert(_tableSafeZones, zone.toSqliteMap());
  }

  Future<List<SafeZone>> getSafeZones() async {
    final db = await database;
    final rows = await db.query(_tableSafeZones, orderBy: 'id DESC');
    return rows.map(SafeZone.fromSqliteMap).toList();
  }

  Future<void> updateSafeZoneState(int id, bool isInside) async {
    final db = await database;
    await db.update(
      _tableSafeZones,
      {'last_inside': isInside ? 1 : 0},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> toggleSafeZone(int id, bool enabled) async {
    final db = await database;
    await db.update(
      _tableSafeZones,
      {'enabled': enabled ? 1 : 0},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> deleteSafeZone(int id) async {
    final db = await database;
    await db.delete(_tableSafeZones, where: 'id = ?', whereArgs: [id]);
  }

  // ---- Joint-Oversight Audit Logs ----

  Future<int> insertAuditLog(AuditLogEntry entry) async {
    final db = await database;
    return db.insert(_tableAuditLogs, entry.toSqliteMap());
  }

  Future<List<AuditLogEntry>> getAuditLogs({int limit = 100}) async {
    final db = await database;
    final rows = await db.query(
      _tableAuditLogs,
      orderBy: 'timestamp_ms DESC',
      limit: limit,
    );
    return rows.map(AuditLogEntry.fromSqliteMap).toList();
  }

  Future<void> clearAuditLogs() async {
    final db = await database;
    await db.delete(_tableAuditLogs);
  }
}
