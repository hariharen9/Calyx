import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../screens/screen_exports.dart';
import 'backdate_sheet.dart';
import 'briefing_sheet.dart';
import 'composer_sheet.dart';
import 'confirm_sheet.dart';
import 'countdown_sheet.dart';
import 'focus_sheet.dart';
import 'folder_edit_sheet.dart';
import 'item_sheet.dart';
import 'log_menu_sheet.dart';
import 'notification_health_sheet.dart';
import 'page_templates_sheet.dart';
import 'rollover_sheet.dart';
import 'routines_sheet.dart';
import 'sign_in_sheet.dart';
import 'voice_sheet.dart';

/// Maps a [SheetRoute] to its sheet widget. Kept separate from the host so
/// the host only owns the entrance/exit animation.
Widget? sheetFor(BuildContext context, WidgetRef ref, SheetRoute r) {
  switch (r.kind) {
    case SheetKind.composer:
      return ComposerSheet(itemId: r.id, presetType: r.presetType, date: r.date, mode: r.payload as String?);
    case SheetKind.item:
      return ItemSheet(itemId: r.id ?? '');
    case SheetKind.countdown:
      return CountdownSheet(countdownId: r.id, create: r.payload == 'create');
    case SheetKind.countdownCreate:
      return const CountdownSheet(create: true);
    case SheetKind.backdate:
      return BackdateSheet(logId: r.id ?? '');
    case SheetKind.logMenu:
      return LogMenuSheet(logId: r.id ?? '', entryId: r.payload as String?);
    case SheetKind.confirm:
      final p = r.payload;
      return ConfirmSheet(
        kind: p is String ? p : 'demo',
        id: r.id,
        payload: p is Map ? p : null,
      );
    case SheetKind.health:
      return const NotificationHealthSheet();
    case SheetKind.signIn:
      return const SignInSheet();
    case SheetKind.logCreate:
      return const ComposerSheet(mode: 'log');
    case SheetKind.focus:
      final p = r.payload as Map<String, Object?>?;
      return FocusSheet(
        itemId: r.id,
        initialTitle: p?['title'] as String?,
        initialMinutes: p?['minutes'] as int?,
      );
    case SheetKind.briefing:
      return const BriefingSheet();
    case SheetKind.rollover:
      return const RolloverSheet();
    case SheetKind.routines:
      return RoutinesSheet(targetDate: r.date);
    case SheetKind.pageTemplates:
      return PageTemplatesSheet(folderId: r.payload as String?, linkedItemId: r.id);
    case SheetKind.folderEdit:
      return FolderEditSheet(folderId: r.id);
    case SheetKind.voice:
      return VoiceSheet(quick: r.payload == 'quick');
  }
}
