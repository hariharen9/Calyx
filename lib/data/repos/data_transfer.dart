import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:icalendar_parser/icalendar_parser.dart' as ical;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/ids.dart';
import '../models/countdown.dart';
import '../models/item.dart';
import '../models/log_models.dart';
import '../models/prefs.dart';
import 'backup_service.dart';
import 'ics_service.dart';

/// Reads and writes files for Settings → Your data.
class FileIo {
  const FileIo();

  /// Writes [contents] to a temp file and opens the share sheet.
  Future<void> share(String fileName, String contents, String mime) async {
    final dir = await getTemporaryDirectory();
    final path = '${dir.path}/$fileName';
    await File(path).writeAsString(contents);
    await SharePlus.instance.share(ShareParams(files: <XFile>[XFile(path, mimeType: mime)], subject: 'Calyx'));
  }

  /// Opens the picker; returns the file text or null when cancelled.
  Future<String?> pick(List<String> extensions) async {
    final files = await FilePickerPlatform.instance.pickFiles(
      type: FileType.custom,
      allowedExtensions: extensions,
      androidOptions: const AndroidOptions(),
      webOptions: const WebOptions(),
    );
    final file = files.firstOrNull;
    if (file == null) return null;
    final bytes = await file.readAsBytes();
    return utf8.decode(bytes, allowMalformed: true);
  }
}

/// Everything the Settings data rows need, in one place.
class DataTransfer {
  DataTransfer({this.files = const FileIo(), BackupService? backup, IcsService? ics})
      : backup = backup ?? const BackupService(),
        ics = ics ?? const IcsService();

  final FileIo files;
  final BackupService backup;
  final IcsService ics;

  Future<void> exportBackup(BackupData data, Prefs prefs, DateTime now, {String deviceId = ''}) =>
      files.share(backup.fileName(now), backup.encode(data, prefs, now, deviceId: deviceId), 'application/json');

  Future<void> exportIcs(List<Item> items, DateTime now) =>
      files.share(ics.fileName(now), ics.export(items, now), 'text/calendar');

  Future<String?> pickBackup() => files.pick(<String>['json']);

  Future<String?> pickIcs() => files.pick(<String>['ics', 'ical', 'ifb']);

  /// Validated backup; throws [BackupFormatError] naming the bad field.
  BackupData parseBackup(String raw) => backup.decode(raw);

  Prefs prefsFrom(String raw) => backup.prefsFrom(raw);

  /// Imports .ics text. The `icalendar_parser` package first validates that
  /// the file is a calendar; the mapper then turns VEVENT/VTODO into items.
  List<Item> parseIcs(String raw) {
    final calendar = ical.ICalendar.fromString(raw);
    final hasComponent = calendar.data.any((c) => c['type'] == 'VEVENT' || c['type'] == 'VTODO');
    if (!hasComponent) return const <Item>[];
    return ics.import(raw, () => newId());
  }

  BackupData snapshot({
    required List<Item> items,
    required List<LogDef> logs,
    required List<LogEntry> entries,
    required List<Countdown> countdowns,
  }) =>
      BackupData(items: items, logs: logs, entries: entries, countdowns: countdowns);
}
