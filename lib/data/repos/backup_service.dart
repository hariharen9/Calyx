import 'dart:convert';

import '../models/countdown.dart';
import '../models/item.dart';
import '../models/log_models.dart';
import '../models/note_page.dart';
import '../models/prefs.dart';

/// Everything a backup file carries (PLAN.md 5.4).
class BackupData {
  const BackupData({
    required this.items,
    required this.logs,
    required this.entries,
    required this.countdowns,
    this.folders = const <PageFolder>[],
    this.pages = const <NotePage>[],
  });

  final List<Item> items;
  final List<LogDef> logs;
  final List<LogEntry> entries;
  final List<Countdown> countdowns;
  final List<PageFolder> folders;
  final List<NotePage> pages;

  static const BackupData empty = BackupData(items: <Item>[], logs: <LogDef>[], entries: <LogEntry>[], countdowns: <Countdown>[]);
}

/// A validation failure that names the offending field.
class BackupFormatError implements Exception {
  const BackupFormatError(this.field, this.message);
  final String field;
  final String message;
  @override
  String toString() => 'BackupFormatError($field): $message';
}

/// JSON export and import for "one file with everything".
class BackupService {
  const BackupService();

  String encode(BackupData data, Prefs prefs, DateTime now, {String deviceId = ''}) {
    final body = <String, Object?>{
      'app': 'calyx',
      'version': 1,
      'exportedAt': '${now.toUtc().toIso8601String().split('.').first}Z',
      'items': data.items
          .map((i) => <String, Object?>{
                ...i.toJson(),
                'repeat': i.repeat == null ? null : <String, Object?>{'unit': i.repeat!.unit, 'every': i.repeat!.every, if (i.repeat!.days.isNotEmpty) 'days': i.repeat!.days},
              })
          .toList(),
      'logs': <Object?>[
        for (final d in data.logs)
          <String, Object?>{
            ...d.toJson(),
            'entries': data.entries.where((e) => e.logId == d.id).map((e) => e.toJson()).toList(),
          },
      ],
      'countdowns': data.countdowns.map((c) => c.toJson()).toList(),
      'folders': data.folders.map((f) => f.toJson()).toList(),
      'pages': data.pages.map((p) => p.toJson()).toList(),
      'prefs': prefs.toJson(includeLocal: false),
    };
    if (deviceId.isNotEmpty) body['deviceId'] = deviceId;
    return const JsonEncoder.withIndent('  ').convert(body);
  }

  /// File name used by the share sheet: `calyx-backup-YYYYMMDD.json`.
  String fileName(DateTime now) {
    final y = now.year.toString().padLeft(4, '0');
    final m = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    return 'calyx-backup-$y$m$d.json';
  }

  /// Parses and validates a backup. Throws [BackupFormatError] naming the
  /// field that failed; imports nothing on failure.
  BackupData decode(String raw) {
    Object? json;
    try {
      json = jsonDecode(raw);
    } on FormatException catch (e) {
      throw BackupFormatError('file', 'not valid JSON (${e.message})');
    }
    if (json is! Map<String, Object?>) throw const BackupFormatError('root', 'expected a JSON object');
    if (json['app'] != 'calyx') throw BackupFormatError('app', 'expected "calyx", found ${json['app']}');
    final version = json['version'];
    if (version is! num || version > 1) throw BackupFormatError('version', 'unsupported version $version');

    final items = <Item>[];
    final rawItems = _list(json, 'items');
    for (var i = 0; i < rawItems.length; i++) {
      final m = _map(rawItems[i], 'items[$i]');
      final type = m['type'];
      if (type is! String || !ItemType.values.any((t) => t.name == type)) {
        throw BackupFormatError('items[$i].type', 'unknown type $type');
      }
      if (m['id'] is! String) throw BackupFormatError('items[$i].id', 'must be a string');
      if (m['title'] is! String) throw BackupFormatError('items[$i].title', 'must be a string');
      final repeat = m['repeat'];
      if (repeat != null) {
        if (repeat is! Map) throw BackupFormatError('items[$i].repeat', 'must be an object or null');
        final unit = repeat['unit'];
        if (unit is! String) throw BackupFormatError('items[$i].repeat.unit', 'must be a string');
      }
      items.add(Item.fromJson(m));
    }

    final logs = <LogDef>[];
    final entries = <LogEntry>[];
    final rawLogs = _list(json, 'logs');
    for (var i = 0; i < rawLogs.length; i++) {
      final m = _map(rawLogs[i], 'logs[$i]');
      if (m['id'] is! String) throw BackupFormatError('logs[$i].id', 'must be a string');
      if (m['target'] is! num) throw BackupFormatError('logs[$i].target', 'must be a number');
      final def = LogDef.fromJson(m);
      logs.add(def);
      final rawEntries = m['entries'] ?? const <Object?>[];
      if (rawEntries is! List) throw BackupFormatError('logs[$i].entries', 'must be a list');
      for (var j = 0; j < rawEntries.length; j++) {
        final e = _map(rawEntries[j], 'logs[$i].entries[$j]');
        if (e['d'] is! String) throw BackupFormatError('logs[$i].entries[$j].d', 'must be a yyyy-MM-dd string');
        entries.add(LogEntry.fromJson(e, logId: def.id));
      }
    }

    final cds = <Countdown>[];
    final rawCds = _list(json, 'countdowns');
    for (var i = 0; i < rawCds.length; i++) {
      final m = _map(rawCds[i], 'countdowns[$i]');
      if (m['date'] is! String) throw BackupFormatError('countdowns[$i].date', 'must be a yyyy-MM-dd string');
      cds.add(Countdown.fromJson(m));
    }

    final folders = <PageFolder>[];
    final rawFolders = _list(json, 'folders');
    for (var i = 0; i < rawFolders.length; i++) {
      final m = _map(rawFolders[i], 'folders[$i]');
      folders.add(PageFolder.fromJson(m));
    }

    final pages = <NotePage>[];
    final rawPages = _list(json, 'pages');
    for (var i = 0; i < rawPages.length; i++) {
      final m = _map(rawPages[i], 'pages[$i]');
      pages.add(NotePage.fromJson(m));
    }

    return BackupData(items: items, logs: logs, entries: entries, countdowns: cds, folders: folders, pages: pages);
  }

  /// Preferences carried by the backup; `seen` and `syncEnabled` are never
  /// imported.
  Prefs prefsFrom(String raw) {
    final json = jsonDecode(raw) as Map<String, Object?>;
    final p = json['prefs'];
    return p is Map ? Prefs.fromJson(Map<String, Object?>.from(p)) : const Prefs();
  }

  List<Object?> _list(Map<String, Object?> m, String key) {
    final v = m[key] ?? const <Object?>[];
    if (v is! List) throw BackupFormatError(key, 'must be a list');
    return v;
  }

  Map<String, Object?> _map(Object? v, String field) {
    if (v is! Map) throw BackupFormatError(field, 'must be an object');
    return Map<String, Object?>.from(v);
  }
}
