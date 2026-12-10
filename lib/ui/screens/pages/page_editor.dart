import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/models/note_page.dart';
import '../screen_exports.dart';
import 'page_cover.dart';

/// Notion-inspired minimal block editor for [NotePage].
class PageEditor extends ConsumerStatefulWidget {
  const PageEditor({super.key, required this.pageId});

  final String pageId;

  @override
  ConsumerState<PageEditor> createState() => _PageEditorState();
}

enum _OverlayPanel { none, style, emoji, folder, more, linkItem, slash }

class _PageEditorState extends ConsumerState<PageEditor> {
  NotePage? _draft;
  Timer? _saveTimer;
  bool _dirty = false;
  bool _saving = false;
  _OverlayPanel _panel = _OverlayPanel.none;
  int? _activeBlockIndex;
  bool _addingTag = false;

  late final TextEditingController _titleCtl = TextEditingController();
  late final FocusNode _titleFocus = FocusNode();
  late final TextEditingController _tagCtl = TextEditingController();
  late final FocusNode _tagFocus = FocusNode();

  final Map<String, TextEditingController> _blockCtls = <String, TextEditingController>{};
  final Map<String, FocusNode> _blockNodes = <String, FocusNode>{};
  final Map<String, TextEditingController> _detailCtls = <String, TextEditingController>{};
  final Map<String, FocusNode> _detailNodes = <String, FocusNode>{};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _initFromProvider());
  }

  void _initFromProvider() {
    if (!mounted || _draft != null) return;
    final p = ref.read(pageByIdProvider(widget.pageId));
    if (p == null) return;
    _loadDraft(p);
  }

  void _loadDraft(NotePage p) {
    final blocks = p.blocks.isEmpty ? <PageBlock>[PageBlock(id: newId())] : List<PageBlock>.of(p.blocks);
    _draft = p.copyWith(blocks: blocks);
    _titleCtl.text = p.title;
    _syncBlockControllers();
    setState(() {});
  }

  void _syncBlockControllers() {
    final blocks = _draft?.blocks ?? const <PageBlock>[];
    final ids = blocks.map((b) => b.id).toSet();
    for (final k in _blockCtls.keys.where((k) => !ids.contains(k)).toList()) {
      _blockCtls.remove(k)?.dispose();
      _blockNodes.remove(k)?.dispose();
      _detailCtls.remove(k)?.dispose();
      _detailNodes.remove(k)?.dispose();
    }
    for (var i = 0; i < blocks.length; i++) {
      final b = blocks[i];
      if (!_blockCtls.containsKey(b.id)) {
        _blockCtls[b.id] = TextEditingController(text: b.text);
        final node = FocusNode();
        node.addListener(() {
          if (node.hasFocus && mounted) {
            final idx = _draft?.blocks.indexWhere((x) => x.id == b.id) ?? -1;
            if (idx >= 0) setState(() => _activeBlockIndex = idx);
          }
        });
        _blockNodes[b.id] = node;
      }
      if (b.type == PageBlockType.toggle && !_detailCtls.containsKey(b.id)) {
        _detailCtls[b.id] = TextEditingController(text: b.detail);
        _detailNodes[b.id] = FocusNode();
      }
    }
  }

  void _scheduleSave({bool immediate = false}) {
    final d = _draft;
    if (d == null) return;
    _dirty = true;
    _saveTimer?.cancel();
    if (immediate) {
      unawaited(_flushSave());
    } else {
      setState(() {});
      _saveTimer = Timer(const Duration(milliseconds: 350), _flushSave);
    }
  }

  Future<void> _flushSave() async {
    _saveTimer?.cancel();
    final d = _draft;
    if (d == null || !_dirty) return;
    _dirty = false;
    if (mounted) setState(() => _saving = true);
    await ref.read(appActionsProvider).savePage(d);
    if (mounted) setState(() => _saving = false);
  }

  Future<void> _closeEditor() async {
    await _flushSave();
    if (mounted) ref.read(navProvider.notifier).closePage();
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    if (_dirty && _draft != null) {
      unawaited(ref.read(pagesRepoProvider).upsert(_draft!));
    }
    _titleCtl.dispose();
    _titleFocus.dispose();
    _tagCtl.dispose();
    _tagFocus.dispose();
    for (final c in _blockCtls.values) {
      c.dispose();
    }
    for (final n in _blockNodes.values) {
      n.dispose();
    }
    for (final c in _detailCtls.values) {
      c.dispose();
    }
    for (final n in _detailNodes.values) {
      n.dispose();
    }
    super.dispose();
  }

  void _mutateDraft(NotePage Function(NotePage) fn, {bool immediate = false}) {
    final cur = _draft;
    if (cur == null) return;
    setState(() {
      _draft = fn(cur);
      _syncBlockControllers();
    });
    _scheduleSave(immediate: immediate);
  }

  void _updateBlock(int index, PageBlock Function(PageBlock) fn, {bool immediate = false}) {
    _mutateDraft((d) {
      final next = List<PageBlock>.of(d.blocks);
      next[index] = fn(next[index]);
      return d.copyWith(blocks: next);
    }, immediate: immediate);
  }

  void _insertBlockAfter(int index, PageBlockType type, {String? linkedItemId, String? text}) {
    final nb = PageBlock(
      id: newId(),
      type: type,
      text: text ?? '',
      k: _draft?.k ?? 1,
      linkedItemId: linkedItemId,
    );
    _mutateDraft((d) {
      final next = List<PageBlock>.of(d.blocks);
      final at = (index + 1).clamp(0, next.length);
      next.insert(at, nb);
      _activeBlockIndex = at;
      return d.copyWith(blocks: next);
    }, immediate: true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _blockNodes[nb.id]?.requestFocus();
    });
  }

  void _convertBlockType(int index, PageBlockType type, {bool stripLeadingSlash = false}) {
    final cur = _draft?.blocks[index];
    if (cur == null) return;
    var text = _blockCtls[cur.id]?.text ?? cur.text;
    if (stripLeadingSlash && text.startsWith('/')) {
      text = text.substring(1).trimLeft();
      _blockCtls[cur.id]?.text = text;
    }
    _updateBlock(index, (b) => b.copyWith(type: type, text: text, k: _draft?.k ?? 1), immediate: true);
    setState(() => _panel = _OverlayPanel.none);
    if (type.hasEditableText) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _blockNodes[cur.id]?.requestFocus());
    }
  }

  void _removeBlock(int index) {
    final blocks = _draft?.blocks ?? const <PageBlock>[];
    if (blocks.length <= 1) {
      final only = blocks.first;
      _blockCtls[only.id]?.clear();
      _updateBlock(0, (b) => b.copyWith(type: PageBlockType.paragraph, text: '', checked: false), immediate: true);
      return;
    }
    final prevId = index > 0 ? blocks[index - 1].id : null;
    _mutateDraft((d) {
      final next = List<PageBlock>.of(d.blocks)..removeAt(index);
      _activeBlockIndex = index > 0 ? index - 1 : 0;
      return d.copyWith(blocks: next);
    }, immediate: true);
    if (prevId != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _blockNodes[prevId]?.requestFocus());
    }
  }

  void _moveBlock(int from, int to) {
    final blocks = _draft?.blocks ?? const <PageBlock>[];
    if (to < 0 || to >= blocks.length || from == to) return;
    _mutateDraft((d) {
      final next = List<PageBlock>.of(d.blocks);
      final moved = next.removeAt(from);
      next.insert(to, moved);
      _activeBlockIndex = to;
      return d.copyWith(blocks: next);
    }, immediate: true);
  }

  TextStyle _titleStyle(CalyxTokens t, CalyxText tx, PageStyle style) {
    final base = tx.shead.copyWith(color: t.text, fontSize: 28, height: 1.18);
    return switch (style) {
      PageStyle.clean => base,
      PageStyle.editorial => base.copyWith(fontFamily: 'Georgia', fontWeight: FontWeight.w700, fontSize: 30, letterSpacing: -0.4),
      PageStyle.mono => base.copyWith(fontFamily: 'monospace', fontSize: 24, fontWeight: FontWeight.w700, letterSpacing: -0.5),
      PageStyle.journal => base.copyWith(fontFamily: 'Georgia', fontWeight: FontWeight.w600, fontSize: 29, letterSpacing: -0.2),
    };
  }

  TextStyle _bodyStyle(CalyxTokens t, CalyxText tx, PageStyle style) {
    final base = tx.body(15.5, color: t.text, height: 1.55);
    return switch (style) {
      PageStyle.clean => base,
      PageStyle.editorial => base.copyWith(fontFamily: 'Georgia', fontSize: 16.5, height: 1.65),
      PageStyle.mono => base.copyWith(fontFamily: 'monospace', fontSize: 14, height: 1.55),
      PageStyle.journal => base.copyWith(fontFamily: 'Georgia', fontSize: 16, height: 1.65),
    };
  }

  @override
  Widget build(BuildContext context) {
    final live = ref.watch(pageByIdProvider(widget.pageId));
    if (_draft == null && live != null) {
      _loadDraft(live);
    }
    final page = _draft;
    if (page == null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text('Page not found', style: context.tx.sheadSmall),
            const SizedBox(height: 12),
            AddButton(label: 'Back to Pages', icon: 'chevL', onTap: () => ref.read(navProvider.notifier).closePage()),
          ],
        ),
      );
    }

    final t = context.t;
    final tx = context.tx;
    final actions = ref.read(appActionsProvider);
    final folders = foldersOrEmpty(ref.watch(foldersProvider));
    final items = itemsOrEmpty(ref.watch(itemsProvider));
    final accent = t.ck(page.k);
    final bgTint = page.style == PageStyle.journal
        ? CalyxTokens.mixTransparent(accent, 6)
        : const Color(0x00000000);

    PageFolder? folder;
    for (final f in folders) {
      if (f.id == page.folderId) {
        folder = f;
        break;
      }
    }

    Item? linkedHeaderItem;
    if (page.linkedItemId != null) {
      for (final it in items) {
        if (it.id == page.linkedItemId) {
          linkedHeaderItem = it;
          break;
        }
      }
    }

    final activeIdx = (_activeBlockIndex != null && _activeBlockIndex! < page.blocks.length)
        ? _activeBlockIndex!
        : (page.blocks.length - 1);
    final activeBlock = page.blocks[activeIdx];
    final kb = MediaQuery.viewInsetsOf(context).bottom;

    // Precompute contiguous numbered list counters.
    final numbers = <int>[];
    var run = 0;
    for (final b in page.blocks) {
      if (b.type == PageBlockType.numbered) {
        run++;
        numbers.add(run);
      } else {
        run = 0;
        numbers.add(0);
      }
    }

    final words = page.wordCount;
    final readMin = (words / 180).ceil().clamp(1, 99);

    return ColoredBox(
      color: bgTint,
      child: Stack(
        children: <Widget>[
          Column(
            children: <Widget>[
              // Top Minimal Chrome
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
                child: Row(
                  children: <Widget>[
                    IconBtn(icon: 'chevL', label: 'Back', onTap: _closeEditor),
                    const SizedBox(width: 8),
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => setState(() => _panel = _panel == _OverlayPanel.folder ? _OverlayPanel.none : _OverlayPanel.folder),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: t.surface,
                          borderRadius: BorderRadius.circular(t.rPill),
                          border: t.bw > 0 ? Border.all(color: t.line, width: t.bw) : null,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Text(folder?.emoji ?? '📄', style: const TextStyle(fontSize: 13)),
                            const SizedBox(width: 5),
                            Text(
                              folder?.name ?? 'Unfiled',
                              style: tx.body(12.5, weight: FontWeight.w600, color: t.muted),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      _saving || _dirty ? 'Saving…' : 'Saved',
                      style: tx.body(11.5, weight: FontWeight.w600, color: t.muted),
                    ),
                    const Spacer(),
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => setState(() => _panel = _panel == _OverlayPanel.style ? _OverlayPanel.none : _OverlayPanel.style),
                      child: Container(
                        height: 36,
                        padding: const EdgeInsets.symmetric(horizontal: 11),
                        decoration: BoxDecoration(
                          color: _panel == _OverlayPanel.style ? t.accentSoft : t.surface,
                          borderRadius: BorderRadius.circular(t.rPill),
                          border: t.bw > 0 ? Border.all(color: t.line, width: t.bw) : null,
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          'Aa',
                          style: tx.body(
                            13.5,
                            weight: FontWeight.w700,
                            color: _panel == _OverlayPanel.style ? t.accent : t.text,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    IconBtn(
                      icon: 'more',
                      label: 'Page options',
                      onTap: () => setState(() => _panel = _panel == _OverlayPanel.more ? _OverlayPanel.none : _OverlayPanel.more),
                    ),
                  ],
                ),
              ),

              // Scrollable Page Canvas
              Expanded(
                child: SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(0, 0, 0, 96 + kb),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      if (page.cover != CoverPattern.none)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: PageCoverBanner(pattern: page.cover, accentColor: accent, height: 112),
                        ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            // Emoji + Style pill + Pin badge
                            Row(
                              children: <Widget>[
                                GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () {
                                    actions.buzz(Haptics.tapSmall);
                                    setState(() => _panel = _panel == _OverlayPanel.emoji ? _OverlayPanel.none : _OverlayPanel.emoji);
                                  },
                                  child: Container(
                                    width: 50,
                                    height: 50,
                                    decoration: BoxDecoration(
                                      color: CalyxTokens.mixTransparent(accent, 14),
                                      borderRadius: BorderRadius.circular(t.rMd),
                                      border: Border.all(color: CalyxTokens.mixTransparent(accent, 30)),
                                    ),
                                    alignment: Alignment.center,
                                    child: Text(page.emoji, style: const TextStyle(fontSize: 26)),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () => setState(() => _panel = _OverlayPanel.style),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: t.surface2,
                                      borderRadius: BorderRadius.circular(t.rPill),
                                    ),
                                    child: Text(
                                      page.style.label,
                                      style: tx.body(11.5, weight: FontWeight.w700, color: t.muted),
                                    ),
                                  ),
                                ),
                                if (page.pinned) ...<Widget>[
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: t.accentSoft,
                                      borderRadius: BorderRadius.circular(t.rPill),
                                    ),
                                    child: Text(
                                      'Pinned',
                                      style: tx.body(11.5, weight: FontWeight.w700, color: t.accent),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 12),

                            // Borderless Title Input
                            Stack(
                              children: <Widget>[
                                if (_titleCtl.text.isEmpty)
                                  IgnorePointer(
                                    child: Text(
                                      'Untitled page',
                                      style: _titleStyle(t, tx, page.style).copyWith(color: t.muted.withValues(alpha: 0.55)),
                                    ),
                                  ),
                                EditableText(
                                  controller: _titleCtl,
                                  focusNode: _titleFocus,
                                  style: _titleStyle(t, tx, page.style),
                                  cursorColor: accent,
                                  cursorWidth: 2,
                                  backgroundCursorColor: t.muted,
                                  maxLines: null,
                                  keyboardType: TextInputType.text,
                                  textInputAction: TextInputAction.next,
                                  textCapitalization: TextCapitalization.sentences,
                                  onChanged: (v) => _mutateDraft((d) => d.copyWith(title: v)),
                                  onSubmitted: (_) => _blockNodes[page.blocks.first.id]?.requestFocus(),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),

                            // Tags strip + Linked Calyx item
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: <Widget>[
                                for (final tag in page.tags)
                                  GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onLongPress: () => _mutateDraft(
                                      (d) => d.copyWith(tags: d.tags.where((x) => x != tag).toList()),
                                      immediate: true,
                                    ),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: CalyxTokens.mixTransparent(accent, 14),
                                        borderRadius: BorderRadius.circular(t.rPill),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: <Widget>[
                                          Text('#$tag', style: tx.body(11.5, weight: FontWeight.w700, color: accent)),
                                          const SizedBox(width: 4),
                                          GestureDetector(
                                            onTap: () => _mutateDraft(
                                              (d) => d.copyWith(tags: d.tags.where((x) => x != tag).toList()),
                                              immediate: true,
                                            ),
                                            child: CalyxIcon('x', size: 11, color: accent),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                if (_addingTag)
                                  Container(
                                    width: 110,
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: t.surface,
                                      borderRadius: BorderRadius.circular(t.rPill),
                                      border: Border.all(color: accent),
                                    ),
                                    child: EditableText(
                                      controller: _tagCtl,
                                      focusNode: _tagFocus,
                                      autofocus: true,
                                      style: tx.body(12, weight: FontWeight.w600, color: t.text),
                                      cursorColor: accent,
                                      backgroundCursorColor: t.muted,
                                      textInputAction: TextInputAction.done,
                                      onSubmitted: (raw) {
                                        final clean = raw.trim().replaceAll('#', '').toLowerCase();
                                        if (clean.isNotEmpty && !page.tags.contains(clean)) {
                                          _mutateDraft((d) => d.copyWith(tags: <String>[...d.tags, clean]), immediate: true);
                                        }
                                        _tagCtl.clear();
                                        setState(() => _addingTag = false);
                                      },
                                    ),
                                  )
                                else
                                  GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onTap: () => setState(() => _addingTag = true),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: t.surface2,
                                        borderRadius: BorderRadius.circular(t.rPill),
                                      ),
                                      child: Text('+ tag', style: tx.body(11.5, weight: FontWeight.w600, color: t.muted)),
                                    ),
                                  ),
                                if (linkedHeaderItem != null)
                                  GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onTap: () => actions.openItem(linkedHeaderItem!.id),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: t.surface,
                                        borderRadius: BorderRadius.circular(t.rPill),
                                        border: Border.all(color: t.line),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: <Widget>[
                                          CalyxIcon(linkedHeaderItem.type == ItemType.task ? 'tasks' : 'cal', size: 12, color: accent),
                                          const SizedBox(width: 5),
                                          Text(
                                            linkedHeaderItem.title,
                                            style: tx.body(11.5, weight: FontWeight.w600, color: t.text),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                              ],
                            ),

                            if (page.todoTotal > 0) ...<Widget>[
                              const SizedBox(height: 12),
                              Row(
                                children: <Widget>[
                                  Expanded(
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(t.rPill),
                                      child: Container(
                                        height: 5,
                                        color: t.surface2,
                                        alignment: Alignment.centerLeft,
                                        child: FractionallySizedBox(
                                          widthFactor: (page.todoDone / page.todoTotal).clamp(0.0, 1.0),
                                          child: Container(color: accent),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Text(
                                    '${page.todoDone}/${page.todoTotal} done',
                                    style: tx.body(11.5, weight: FontWeight.w700, color: accent),
                                  ),
                                ],
                              ),
                            ],

                            const SizedBox(height: 16),

                            // Rich Blocks List
                            for (var i = 0; i < page.blocks.length; i++)
                              _buildBlockRow(context, page, page.blocks[i], i, numbers[i], accent, items),

                            const SizedBox(height: 12),
                            // Quick Add Block Strip right at canvas end
                            SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                children: <Widget>[
                                  for (final bt in <PageBlockType>[
                                    PageBlockType.paragraph,
                                    PageBlockType.todo,
                                    PageBlockType.h2,
                                    PageBlockType.bullet,
                                    PageBlockType.callout,
                                    PageBlockType.toggle,
                                    PageBlockType.quote,
                                    PageBlockType.code,
                                    PageBlockType.divider,
                                  ])
                                    Padding(
                                      padding: const EdgeInsets.only(right: 6),
                                      child: CalyxChip(
                                        label: '+ ${bt.shortLabel}',
                                        selected: false,
                                        onTap: () => _insertBlockAfter(page.blocks.length - 1, bt),
                                      ),
                                    ),
                                  CalyxChip(
                                    label: '+ Link item',
                                    selected: false,
                                    onTap: () => setState(() => _panel = _OverlayPanel.linkItem),
                                  ),
                                ],
                              ),
                            ),

                            const SizedBox(height: 22),
                            Text(
                              '$words words · $readMin min read',
                              style: tx.body(11.5, weight: FontWeight.w500, color: t.muted),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Floating Bottom Block Toolbar (always accessible on mobile!)
              Container(
                padding: EdgeInsets.fromLTRB(12, 8, 12, 8 + kb),
                decoration: BoxDecoration(
                  color: t.surface,
                  border: Border(top: BorderSide(color: t.hair)),
                ),
                child: Row(
                  children: <Widget>[
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => setState(() => _panel = _panel == _OverlayPanel.slash ? _OverlayPanel.none : _OverlayPanel.slash),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: t.accentSoft,
                          borderRadius: BorderRadius.circular(t.rPill),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            CalyxIcon('plus', size: 14, color: t.accent),
                            const SizedBox(width: 4),
                            Text('/ Block', style: tx.body(12, weight: FontWeight.w700, color: t.accent)),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: <Widget>[
                            for (final bt in <PageBlockType>[
                              PageBlockType.paragraph,
                              PageBlockType.h1,
                              PageBlockType.h2,
                              PageBlockType.todo,
                              PageBlockType.bullet,
                              PageBlockType.numbered,
                              PageBlockType.callout,
                              PageBlockType.toggle,
                              PageBlockType.quote,
                              PageBlockType.code,
                            ])
                              Padding(
                                padding: const EdgeInsets.only(right: 5),
                                child: GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () => _convertBlockType(activeIdx, bt),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                                    decoration: BoxDecoration(
                                      color: activeBlock.type == bt ? CalyxTokens.mixTransparent(accent, 18) : t.surface2,
                                      borderRadius: BorderRadius.circular(t.rMd),
                                    ),
                                    child: Text(
                                      bt.shortLabel,
                                      style: tx.body(
                                        12,
                                        weight: FontWeight.w700,
                                        color: activeBlock.type == bt ? accent : t.muted,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    if (activeIdx > 0)
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => _moveBlock(activeIdx, activeIdx - 1),
                        child: Padding(
                          padding: const EdgeInsets.all(6),
                          child: Text('↑', style: tx.body(14, weight: FontWeight.w700, color: t.muted)),
                        ),
                      ),
                    if (activeIdx < page.blocks.length - 1)
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => _moveBlock(activeIdx, activeIdx + 1),
                        child: Padding(
                          padding: const EdgeInsets.all(6),
                          child: Text('↓', style: tx.body(14, weight: FontWeight.w700, color: t.muted)),
                        ),
                      ),
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => _removeBlock(activeIdx),
                      child: Padding(
                        padding: const EdgeInsets.all(6),
                        child: CalyxIcon('trash', size: 15, color: t.muted),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          if (_panel != _OverlayPanel.none) _buildOverlay(context, page, folders, items, accent),
        ],
      ),
    );
  }

  Widget _buildBlockRow(
    BuildContext context,
    NotePage page,
    PageBlock b,
    int index,
    int listNum,
    Color accent,
    List<Item> allItems,
  ) {
    final t = context.t;
    final tx = context.tx;
    final ctl = _blockCtls[b.id]!;
    final node = _blockNodes[b.id]!;
    final bodyStyle = _bodyStyle(t, tx, page.style);
    final isFocused = _activeBlockIndex == index;

    Widget editorField({
      required TextStyle style,
      required String hint,
      bool submitCreatesNext = false,
      bool multiline = true,
      int minLines = 1,
    }) {
      return Stack(
        children: <Widget>[
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: ctl,
            builder: (context, val, _) => val.text.isEmpty
                ? IgnorePointer(
                    child: Text(
                      hint,
                      style: style.copyWith(color: t.muted.withValues(alpha: 0.52)),
                    ),
                  )
                : const SizedBox.shrink(),
          ),
          EditableText(
            controller: ctl,
            focusNode: node,
            style: style,
            cursorColor: accent,
            cursorWidth: 2,
            backgroundCursorColor: t.muted,
            maxLines: multiline ? null : 1,
            keyboardType: submitCreatesNext ? TextInputType.text : TextInputType.multiline,
            textInputAction: submitCreatesNext ? TextInputAction.next : TextInputAction.newline,
            textCapitalization: TextCapitalization.sentences,
            onChanged: (v) {
              _updateBlock(index, (cur) => cur.copyWith(text: v));
              if (v == '/') {
                setState(() {
                  _activeBlockIndex = index;
                  _panel = _OverlayPanel.slash;
                });
              }
            },
            onSubmitted: submitCreatesNext
                ? (v) {
                    if (v.trim().isEmpty &&
                        (b.type == PageBlockType.bullet ||
                            b.type == PageBlockType.numbered ||
                            b.type == PageBlockType.todo)) {
                      _convertBlockType(index, PageBlockType.paragraph);
                    } else {
                      final nextType = (b.type == PageBlockType.bullet ||
                              b.type == PageBlockType.numbered ||
                              b.type == PageBlockType.todo)
                          ? b.type
                          : PageBlockType.paragraph;
                      _insertBlockAfter(index, nextType);
                    }
                  }
                : null,
          ),
        ],
      );
    }

    Widget content;
    switch (b.type) {
      case PageBlockType.h1:
        content = Padding(
          padding: const EdgeInsets.only(top: 10, bottom: 4),
          child: editorField(
            style: _titleStyle(t, tx, page.style).copyWith(fontSize: 22),
            hint: 'Heading 1',
            submitCreatesNext: true,
          ),
        );
      case PageBlockType.h2:
        content = Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 3),
          child: editorField(
            style: _titleStyle(t, tx, page.style).copyWith(fontSize: 18.5),
            hint: 'Heading 2',
            submitCreatesNext: true,
          ),
        );
      case PageBlockType.h3:
        content = Padding(
          padding: const EdgeInsets.only(top: 6, bottom: 2),
          child: editorField(
            style: tx.ssec.copyWith(fontSize: 14, color: accent, letterSpacing: 0.3),
            hint: 'Section label',
            submitCreatesNext: true,
          ),
        );
      case PageBlockType.bullet:
        content = Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.only(top: 9, right: 10, left: 4),
              child: Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
              ),
            ),
            Expanded(
              child: editorField(style: bodyStyle, hint: 'List item…', submitCreatesNext: true),
            ),
          ],
        );
      case PageBlockType.numbered:
        content = Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.only(top: 1, right: 8, left: 2),
              child: Text(
                '$listNum.',
                style: bodyStyle.copyWith(fontWeight: FontWeight.w700, color: accent),
              ),
            ),
            Expanded(
              child: editorField(style: bodyStyle, hint: 'Step $listNum…', submitCreatesNext: true),
            ),
          ],
        );
      case PageBlockType.todo:
        content = Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.only(top: 1, right: 10),
              child: CheckBox(
                checked: b.checked,
                size: 22,
                onTap: () {
                  ref.read(appActionsProvider).buzz(Haptics.tapSmall);
                  _updateBlock(index, (cur) => cur.copyWith(checked: !cur.checked), immediate: true);
                },
              ),
            ),
            Expanded(
              child: editorField(
                style: bodyStyle.copyWith(
                  color: b.checked ? t.muted : t.text,
                  decoration: b.checked ? TextDecoration.lineThrough : null,
                ),
                hint: 'To-do step…',
                submitCreatesNext: true,
              ),
            ),
          ],
        );
      case PageBlockType.toggle:
        final dCtl = _detailCtls[b.id] ??= TextEditingController(text: b.detail);
        final dNode = _detailNodes[b.id] ??= FocusNode();
        content = Container(
          decoration: BoxDecoration(
            color: t.surface,
            borderRadius: BorderRadius.circular(t.rMd),
            border: Border.all(color: t.hair),
          ),
          padding: const EdgeInsets.fromLTRB(10, 10, 12, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: <Widget>[
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _updateBlock(index, (cur) => cur.copyWith(expanded: !cur.expanded), immediate: true),
                    child: Padding(
                      padding: const EdgeInsets.only(right: 8, top: 2, bottom: 2),
                      child: AnimatedRotation(
                        duration: const Duration(milliseconds: 160),
                        turns: b.expanded ? 0.25 : 0,
                        child: CalyxIcon('chevR', size: 15, color: accent),
                      ),
                    ),
                  ),
                  Expanded(
                    child: editorField(
                      style: bodyStyle.copyWith(fontWeight: FontWeight.w700),
                      hint: 'Toggle heading…',
                      submitCreatesNext: false,
                    ),
                  ),
                ],
              ),
              if (b.expanded) ...<Widget>[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.only(left: 23),
                  child: Stack(
                    children: <Widget>[
                      ValueListenableBuilder<TextEditingValue>(
                        valueListenable: dCtl,
                        builder: (context, val, _) => val.text.isEmpty
                            ? IgnorePointer(
                                child: Text(
                                  'Hidden details inside toggle…',
                                  style: bodyStyle.copyWith(fontSize: 14, color: t.muted.withValues(alpha: 0.6)),
                                ),
                              )
                            : const SizedBox.shrink(),
                      ),
                      EditableText(
                        controller: dCtl,
                        focusNode: dNode,
                        style: bodyStyle.copyWith(fontSize: 14, color: t.muted),
                        cursorColor: accent,
                        backgroundCursorColor: t.muted,
                        maxLines: null,
                        keyboardType: TextInputType.multiline,
                        onChanged: (v) => _updateBlock(index, (cur) => cur.copyWith(detail: v)),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        );
      case PageBlockType.callout:
        final cColor = t.ck(b.k);
        content = Container(
          decoration: BoxDecoration(
            color: CalyxTokens.mixTransparent(cColor, 14),
            borderRadius: BorderRadius.circular(t.rMd),
            border: Border.all(color: CalyxTokens.mixTransparent(cColor, 32)),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  final nextIdx = (kCalloutIcons.indexOf(b.icon) + 1) % kCalloutIcons.length;
                  _updateBlock(index, (cur) => cur.copyWith(icon: kCalloutIcons[nextIdx]), immediate: true);
                },
                child: Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: Text(b.icon, style: const TextStyle(fontSize: 18)),
                ),
              ),
              Expanded(
                child: editorField(
                  style: bodyStyle.copyWith(fontWeight: FontWeight.w600),
                  hint: 'Callout highlight…',
                ),
              ),
            ],
          ),
        );
      case PageBlockType.quote:
        content = Container(
          decoration: BoxDecoration(
            border: Border(left: BorderSide(color: accent, width: 3)),
          ),
          padding: const EdgeInsets.fromLTRB(12, 4, 8, 4),
          child: editorField(
            style: bodyStyle.copyWith(
              fontFamily: 'Georgia',
              fontStyle: FontStyle.italic,
              color: t.text,
            ),
            hint: 'Quote or insight…',
          ),
        );
      case PageBlockType.code:
        content = Container(
          decoration: BoxDecoration(
            color: t.surface2,
            borderRadius: BorderRadius.circular(t.rMd),
            border: Border.all(color: t.line),
          ),
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Text('CODE', style: tx.body(10, weight: FontWeight.w700, color: t.muted)),
                  const Spacer(),
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () async {
                      await Clipboard.setData(ClipboardData(text: ctl.text));
                      ref.read(appActionsProvider).toast('Snippet copied');
                    },
                    child: Text('Copy', style: tx.body(11.5, weight: FontWeight.w700, color: accent)),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              editorField(
                style: tx.body(13, color: t.text, height: 1.5).copyWith(fontFamily: 'monospace'),
                hint: '// write snippet or command…',
              ),
            ],
          ),
        );
      case PageBlockType.divider:
        content = GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => setState(() => _activeBlockIndex = index),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Container(
              height: isFocused ? 2 : 1,
              color: isFocused ? accent : t.line,
            ),
          ),
        );
      case PageBlockType.link:
        Item? target;
        for (final it in allItems) {
          if (it.id == b.linkedItemId) {
            target = it;
            break;
          }
        }
        content = GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            setState(() => _activeBlockIndex = index);
            if (target != null) ref.read(appActionsProvider).openItem(target.id);
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: t.surface,
              borderRadius: BorderRadius.circular(t.rMd),
              border: Border.all(color: isFocused ? accent : t.line),
            ),
            child: Row(
              children: <Widget>[
                CalyxIcon(target?.type == ItemType.task ? 'tasks' : 'cal', size: 16, color: accent),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    target?.title ?? (b.text.isNotEmpty ? b.text : 'Linked item removed'),
                    style: tx.body(14, weight: FontWeight.w600, color: target == null ? t.muted : t.text),
                  ),
                ),
                CalyxIcon('chevR', size: 14, color: t.muted),
              ],
            ),
          ),
        );
      case PageBlockType.paragraph:
        content = editorField(style: bodyStyle, hint: 'Type something, or “/” for blocks…');
    }

    return Padding(
      key: ValueKey<String>('blk-${b.id}'),
      padding: const EdgeInsets.only(bottom: 8),
      child: content,
    );
  }

  Widget _buildOverlay(
    BuildContext context,
    NotePage page,
    List<PageFolder> folders,
    List<Item> items,
    Color accent,
  ) {
    final t = context.t;
    final tx = context.tx;
    final actions = ref.read(appActionsProvider);
    final activeIdx = (_activeBlockIndex != null && _activeBlockIndex! < page.blocks.length)
        ? _activeBlockIndex!
        : (page.blocks.length - 1);

    Widget panelBody;
    switch (_panel) {
      case _OverlayPanel.none:
        return const SizedBox.shrink();

      case _OverlayPanel.style:
        panelBody = Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text('Page style', style: tx.ssec),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (final s in PageStyle.values)
                  CalyxChip(
                    label: s.label,
                    selected: page.style == s,
                    onTap: () => _mutateDraft((d) => d.copyWith(style: s), immediate: true),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            Text('Cover artwork', style: tx.ssec),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (final c in CoverPattern.values)
                  CalyxChip(
                    label: c.label,
                    selected: page.cover == c,
                    onTap: () => _mutateDraft((d) => d.copyWith(cover: c), immediate: true),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            Text('Accent hue', style: tx.ssec),
            const SizedBox(height: 8),
            Row(
              children: <Widget>[
                for (var kk = 1; kk <= 5; kk++)
                  GestureDetector(
                    onTap: () => _mutateDraft((d) => d.copyWith(k: kk), immediate: true),
                    child: Container(
                      width: 32,
                      height: 32,
                      margin: const EdgeInsets.only(right: 10),
                      decoration: BoxDecoration(
                        color: t.ck(kk),
                        shape: BoxShape.circle,
                        border: page.k == kk ? Border.all(color: t.text, width: 2.5) : null,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        );

      case _OverlayPanel.emoji:
        panelBody = Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text('Choose page icon', style: tx.ssec),
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: <Widget>[
                for (final em in kCuratedPageEmojis)
                  GestureDetector(
                    onTap: () {
                      _mutateDraft((d) => d.copyWith(emoji: em), immediate: true);
                      setState(() => _panel = _OverlayPanel.none);
                    },
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: page.emoji == em ? t.accentSoft : t.surface2,
                        borderRadius: BorderRadius.circular(t.rMd),
                      ),
                      alignment: Alignment.center,
                      child: Text(em, style: const TextStyle(fontSize: 22)),
                    ),
                  ),
              ],
            ),
          ],
        );

      case _OverlayPanel.folder:
        panelBody = Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(child: Text('Move to folder', style: tx.ssec)),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    setState(() => _panel = _OverlayPanel.none);
                    actions.openFolderEdit();
                  },
                  child: Text('+ New folder', style: tx.body(12.5, weight: FontWeight.w700, color: accent)),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                CalyxChip(
                  label: '📄 Unfiled',
                  selected: page.folderId == null,
                  onTap: () {
                    _mutateDraft((d) => d.copyWith(clearFolder: true), immediate: true);
                    setState(() => _panel = _OverlayPanel.none);
                  },
                ),
                for (final f in folders)
                  CalyxChip(
                    label: '${f.emoji} ${f.name}',
                    selected: page.folderId == f.id,
                    onTap: () {
                      _mutateDraft((d) => d.copyWith(folderId: f.id), immediate: true);
                      setState(() => _panel = _OverlayPanel.none);
                    },
                  ),
              ],
            ),
          ],
        );

      case _OverlayPanel.slash:
        panelBody = ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 340),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text('Turn block into', style: tx.ssec),
                const SizedBox(height: 8),
                for (final bt in PageBlockType.values)
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      if (bt == PageBlockType.link) {
                        setState(() => _panel = _OverlayPanel.linkItem);
                      } else {
                        _convertBlockType(activeIdx, bt, stripLeadingSlash: true);
                      }
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        children: <Widget>[
                          Container(
                            width: 44,
                            height: 28,
                            decoration: BoxDecoration(
                              color: t.surface2,
                              borderRadius: BorderRadius.circular(t.rSm),
                            ),
                            alignment: Alignment.center,
                            child: Text(bt.shortLabel, style: tx.body(11.5, weight: FontWeight.w700, color: accent)),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(bt.label, style: tx.body(14, weight: FontWeight.w700, color: t.text)),
                                Text(bt.slashHint, style: tx.body(12, color: t.muted)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );

      case _OverlayPanel.linkItem:
        final recentItems = items.where((x) => !x.done).take(16).toList();
        panelBody = ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 320),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text('Embed a Calyx task or event', style: tx.ssec),
                const SizedBox(height: 8),
                if (recentItems.isEmpty)
                  Text('No open tasks or events yet.', style: tx.srowSmall)
                else
                  for (final it in recentItems)
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        setState(() => _panel = _OverlayPanel.none);
                        _insertBlockAfter(activeIdx, PageBlockType.link, linkedItemId: it.id, text: it.title);
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Row(
                          children: <Widget>[
                            CalyxIcon(it.type == ItemType.task ? 'tasks' : 'cal', size: 16, color: accent),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(it.title, style: tx.body(14, weight: FontWeight.w600, color: t.text)),
                            ),
                          ],
                        ),
                      ),
                    ),
              ],
            ),
          ),
        );

      case _OverlayPanel.more:
        panelBody = Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Srow(
              title: page.pinned ? 'Unpin page' : 'Pin page to top',
              trailing: const SrowChevron(),
              onTap: () {
                _mutateDraft((d) => d.copyWith(pinned: !d.pinned), immediate: true);
                setState(() => _panel = _OverlayPanel.none);
              },
            ),
            Srow(
              title: 'Copy as Markdown',
              sub: 'Ready to paste anywhere',
              trailing: const SrowChevron(),
              onTap: () async {
                await Clipboard.setData(ClipboardData(text: page.toMarkdown()));
                if (mounted) setState(() => _panel = _OverlayPanel.none);
                actions.toast('Copied Markdown');
              },
            ),
            Srow(
              title: 'Export .md note',
              trailing: const SrowChevron(),
              onTap: () async {
                setState(() => _panel = _OverlayPanel.none);
                final slug = (page.title.isEmpty ? 'calyx-note' : page.title)
                    .toLowerCase()
                    .replaceAll(RegExp(r'[^a-z0-9]+'), '-');
                await ref.read(dataTransferProvider).files.share('$slug.md', page.toMarkdown(), 'text/markdown');
              },
            ),
            Srow(
              title: 'Duplicate page',
              trailing: const SrowChevron(),
              onTap: () async {
                await _flushSave();
                if (mounted) setState(() => _panel = _OverlayPanel.none);
                await actions.duplicatePage(page.id);
              },
            ),
            Srow(
              title: 'Delete page',
              trailing: CalyxIcon('trash', size: 16, color: t.hi),
              onTap: () {
                setState(() => _panel = _OverlayPanel.none);
                actions.deletePage(page.id);
              },
            ),
          ],
        );
    }

    return Stack(
      children: <Widget>[
        Positioned.fill(
          child: GestureDetector(
            onTap: () => setState(() => _panel = _OverlayPanel.none),
            child: ColoredBox(color: t.backdrop),
          ),
        ),
        Positioned(
          left: 14,
          right: 14,
          bottom: 16 + MediaQuery.viewInsetsOf(context).bottom,
          child: SurfaceCard(
            padding: const EdgeInsets.all(16),
            child: panelBody,
          ),
        ),
      ],
    );
  }
}
