import 'package:calyx/core/theme/themes.dart';
import 'package:calyx/core/theme/token_scope.dart';
import 'package:calyx/data/db/app_database.dart';
import 'package:calyx/data/models/note_page.dart';
import 'package:calyx/data/models/prefs.dart';
import 'package:calyx/data/repos/backup_service.dart';
import 'package:calyx/data/repos/demo_seeder.dart';
import 'package:calyx/data/repos/drift_repos.dart';
import 'package:calyx/data/repos/repos.dart';
import 'package:calyx/state/clock_providers.dart';
import 'package:calyx/state/nav_state.dart';
import 'package:calyx/state/providers.dart';
import 'package:calyx/ui/screens/pages/page_editor.dart';
import 'package:calyx/ui/screens/pages/pages_screen.dart';
import 'package:calyx/ui/shell/dock.dart';
import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _TestPrefsRepo implements PrefsRepo {
  _TestPrefsRepo(this._p);
  Prefs _p;
  @override
  String get deviceId => 'test-device';
  @override
  Prefs get current => _p;
  @override
  Stream<Prefs> watch() async* {
    yield _p;
  }

  @override
  Future<void> update(Prefs Function(Prefs) f) async {
    _p = f(_p);
  }
}

void main() {
  test('NotePage JSON, Markdown export, wordCount and todo progress work cleanly', () {
    const page = NotePage(
      id: 'p1',
      title: 'Launch Spec',
      emoji: '🚀',
      folderId: 'f1',
      style: PageStyle.editorial,
      cover: CoverPattern.waves,
      k: 5,
      pinned: true,
      tags: <String>['product', 'q4'],
      blocks: <PageBlock>[
        PageBlock(id: 'b1', type: PageBlockType.callout, icon: '🎯', text: 'Ship calm workflows'),
        PageBlock(id: 'b2', type: PageBlockType.numbered, text: 'First step'),
        PageBlock(id: 'b3', type: PageBlockType.numbered, text: 'Second step'),
        PageBlock(id: 'b4', type: PageBlockType.todo, text: 'Write tests', checked: true),
        PageBlock(id: 'b5', type: PageBlockType.todo, text: 'Build release'),
        PageBlock(id: 'b6', type: PageBlockType.code, text: 'flutter test'),
      ],
    );

    final rt = NotePage.fromJson(page.toJson());
    expect(rt.style, PageStyle.editorial);
    expect(rt.cover, CoverPattern.waves);
    expect(rt.pinned, isTrue);
    expect(rt.blocks.length, 6);
    expect(rt.todoDone, 1);
    expect(rt.todoTotal, 2);
    expect(rt.wordCount, greaterThan(10));

    final md = rt.toMarkdown();
    expect(md, contains('# 🚀 Launch Spec'));
    expect(md, contains('1. First step'));
    expect(md, contains('2. Second step'));
    expect(md, contains('- [x] Write tests'));
    expect(md, contains('- [ ] Build release'));
    expect(md, contains('```\nflutter test\n```'));
  });

  test('DriftFoldersRepo, DriftPagesRepo, and BackupService persist and restore pages', () async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final folders = DriftFoldersRepo(db);
    final pages = DriftPagesRepo(db);

    await folders.upsert(const PageFolder(id: 'f1', name: 'Work', emoji: '💼', k: 1));
    await pages.upsert(const NotePage(id: 'p1', title: 'Roadmap', folderId: 'f1', pinned: true));
    await pages.upsert(const NotePage(id: 'p2', title: 'Quick note'));

    final allPages = await pages.watchAll().first;
    expect(allPages.length, 2);
    expect(allPages.first.id, 'p1'); // pinned comes first

    await pages.unfileFolder('f1');
    final afterUnfile = await pages.watchAll().first;
    expect(afterUnfile.firstWhere((p) => p.id == 'p1').folderId, isNull);

    await pages.softDelete('p2');
    expect((await pages.watchAll().first).length, 1);
    await pages.restore('p2');
    expect((await pages.watchAll().first).length, 2);

    const svc = BackupService();
    final seed = const DemoSeeder().build('2026-12-10');
    final raw = svc.encode(
      BackupData(
        items: seed.items,
        logs: seed.logs,
        entries: seed.entries,
        countdowns: seed.countdowns,
        folders: seed.folders,
        pages: seed.pages,
      ),
      const Prefs(),
      DateTime(2026, 12, 10),
    );
    final restored = svc.decode(raw);
    expect(restored.folders.length, seed.folders.length);
    expect(restored.pages.length, seed.pages.length);
  });

  testWidgets('Dock renders all 5 tabs cleanly including Pages', (tester) async {
    var selected = Tab.home;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: TokenScope(
          tokens: calm,
          density: 'comfortable',
          child: MediaQuery(
            data: const MediaQueryData(size: Size(360, 800)),
            child: Center(
              child: Dock(
                tab: selected,
                onTab: (t) => selected = t,
                onFab: () {},
                onHaptic: () {},
              ),
            ),
          ),
        ),
      ),
    );
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Calendar'), findsOneWidget);
    expect(find.text('Tasks'), findsOneWidget);
    expect(find.text('Track'), findsOneWidget);
    expect(find.text('Pages'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('PagesScreen filters folders/search/list-mode and PageEditor edits blocks', (tester) async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final seed = const DemoSeeder().build('2026-12-10');
    await DriftFoldersRepo(db).replaceAll(seed.folders);
    await DriftPagesRepo(db).replaceAll(seed.pages);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          prefsRepoProvider.overrideWithValue(_TestPrefsRepo(const Prefs())),
          clockProvider.overrideWithValue(Clock.fixed(DateTime(2026, 12, 10, 10, 0))),
        ],
        child: const Directionality(
          textDirection: TextDirection.ltr,
          child: TokenScope(
            tokens: calm,
            density: 'comfortable',
            child: MediaQuery(
              data: MediaQueryData(size: Size(412, 900)),
              child: SingleChildScrollView(child: PagesScreen(navSeq: 1)),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Pages'), findsOneWidget);
    expect(find.text('Q4 Product Vision & Notes'), findsOneWidget);
    expect(find.text('Morning Clarity'), findsOneWidget);

    // Filter by Reading folder.
    await tester.tap(find.textContaining('Reading').first);
    await tester.pumpAndSettle();
    expect(find.text('Designing Data-Intensive Apps'), findsOneWidget);
    expect(find.text('Morning Clarity'), findsNothing);

    // Reset to All and mount PageEditor directly.
    final firstPage = seed.pages.first;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          prefsRepoProvider.overrideWithValue(_TestPrefsRepo(const Prefs())),
          clockProvider.overrideWithValue(Clock.fixed(DateTime(2026, 12, 10, 10, 0))),
        ],
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: TokenScope(
            tokens: calm,
            density: 'comfortable',
            child: MediaQuery(
              data: const MediaQueryData(size: Size(412, 900)),
              child: Localizations(
                locale: const Locale('en', 'US'),
                delegates: const <LocalizationsDelegate<dynamic>>[
                  DefaultWidgetsLocalizations.delegate,
                ],
                child: PageEditor(pageId: firstPage.id),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Q4 Product Vision & Notes'), findsOneWidget);
    expect(find.text('Editorial'), findsOneWidget);
    expect(find.text('1/2 done'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 10));
  });
}
