import 'dart:convert';

import '../../core/ids.dart';

/// Predefined typographic & aesthetic page styles.
enum PageStyle {
  clean,
  editorial,
  mono,
  journal;

  static PageStyle parse(Object? raw) => switch (raw) {
        'editorial' => PageStyle.editorial,
        'mono' => PageStyle.mono,
        'journal' => PageStyle.journal,
        _ => PageStyle.clean,
      };

  String get label => switch (this) {
        PageStyle.clean => 'Minimal',
        PageStyle.editorial => 'Editorial',
        PageStyle.mono => 'Mono',
        PageStyle.journal => 'Journal',
      };

  String get subtitle => switch (this) {
        PageStyle.clean => 'Clean geometric sans',
        PageStyle.editorial => 'Classic serif prose',
        PageStyle.mono => 'Crisp technical mono',
        PageStyle.journal => 'Warm paper cadence',
      };
}

/// Procedural cover artwork painted at the top of a page.
enum CoverPattern {
  none,
  gradient,
  dots,
  grid,
  waves;

  static CoverPattern parse(Object? raw) => switch (raw) {
        'gradient' => CoverPattern.gradient,
        'dots' => CoverPattern.dots,
        'grid' => CoverPattern.grid,
        'waves' => CoverPattern.waves,
        _ => CoverPattern.none,
      };

  String get label => switch (this) {
        CoverPattern.none => 'None',
        CoverPattern.gradient => 'Aura',
        CoverPattern.dots => 'Dots',
        CoverPattern.grid => 'Grid',
        CoverPattern.waves => 'Waves',
      };
}

/// Rich Notion-style block types supported by [PageEditor].
enum PageBlockType {
  paragraph,
  h1,
  h2,
  h3,
  bullet,
  numbered,
  todo,
  toggle,
  callout,
  quote,
  code,
  divider,
  link;

  static PageBlockType parse(Object? raw) => switch (raw) {
        'h1' => PageBlockType.h1,
        'h2' => PageBlockType.h2,
        'h3' => PageBlockType.h3,
        'bullet' => PageBlockType.bullet,
        'numbered' => PageBlockType.numbered,
        'todo' => PageBlockType.todo,
        'toggle' => PageBlockType.toggle,
        'callout' => PageBlockType.callout,
        'quote' => PageBlockType.quote,
        'code' => PageBlockType.code,
        'divider' => PageBlockType.divider,
        'link' => PageBlockType.link,
        _ => PageBlockType.paragraph,
      };

  String get label => switch (this) {
        PageBlockType.paragraph => 'Text',
        PageBlockType.h1 => 'Heading 1',
        PageBlockType.h2 => 'Heading 2',
        PageBlockType.h3 => 'Heading 3',
        PageBlockType.bullet => 'Bullet list',
        PageBlockType.numbered => 'Numbered',
        PageBlockType.todo => 'To-do',
        PageBlockType.toggle => 'Toggle',
        PageBlockType.callout => 'Callout',
        PageBlockType.quote => 'Quote',
        PageBlockType.code => 'Code',
        PageBlockType.divider => 'Divider',
        PageBlockType.link => 'Link item',
      };

  String get shortLabel => switch (this) {
        PageBlockType.paragraph => 'Text',
        PageBlockType.h1 => 'H1',
        PageBlockType.h2 => 'H2',
        PageBlockType.h3 => 'H3',
        PageBlockType.bullet => 'List',
        PageBlockType.numbered => '1.2',
        PageBlockType.todo => 'To-do',
        PageBlockType.toggle => 'Toggle',
        PageBlockType.callout => 'Note',
        PageBlockType.quote => 'Quote',
        PageBlockType.code => 'Code',
        PageBlockType.divider => 'Line',
        PageBlockType.link => 'Link',
      };

  String get slashHint => switch (this) {
        PageBlockType.paragraph => 'Plain body prose',
        PageBlockType.h1 => 'Large section title',
        PageBlockType.h2 => 'Medium subheading',
        PageBlockType.h3 => 'Small label heading',
        PageBlockType.bullet => 'Simple bulleted list',
        PageBlockType.numbered => 'Auto-numbered step',
        PageBlockType.todo => 'Checkable task step',
        PageBlockType.toggle => 'Collapsible drawer',
        PageBlockType.callout => 'Highlighted box',
        PageBlockType.quote => 'Pull quote block',
        PageBlockType.code => 'Monospace snippet',
        PageBlockType.divider => 'Horizontal separator',
        PageBlockType.link => 'Embed Calyx item',
      };

  bool get hasEditableText => this != PageBlockType.divider && this != PageBlockType.link;
}

class PageBlock {
  const PageBlock({
    required this.id,
    this.type = PageBlockType.paragraph,
    this.text = '',
    this.detail = '',
    this.checked = false,
    this.expanded = true,
    this.icon = '💡',
    this.k = 1,
    this.linkedItemId,
  });

  final String id;
  final PageBlockType type;
  final String text;
  final String detail;
  final bool checked;
  final bool expanded;
  final String icon;
  final int k;
  final String? linkedItemId;

  PageBlock copyWith({
    String? id,
    PageBlockType? type,
    String? text,
    String? detail,
    bool? checked,
    bool? expanded,
    String? icon,
    int? k,
    String? linkedItemId,
  }) =>
      PageBlock(
        id: id ?? this.id,
        type: type ?? this.type,
        text: text ?? this.text,
        detail: detail ?? this.detail,
        checked: checked ?? this.checked,
        expanded: expanded ?? this.expanded,
        icon: icon ?? this.icon,
        k: k ?? this.k,
        linkedItemId: linkedItemId ?? this.linkedItemId,
      );

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'type': type.name,
        'text': text,
        if (detail.isNotEmpty) 'detail': detail,
        if (checked) 'checked': true,
        if (!expanded) 'expanded': false,
        if (icon != '💡') 'icon': icon,
        if (k != 1) 'k': k,
        if (linkedItemId != null) 'linkedItemId': linkedItemId,
      };

  factory PageBlock.fromJson(Map<String, Object?> j) => PageBlock(
        id: (j['id'] as String?) ?? newId(),
        type: PageBlockType.parse(j['type']),
        text: (j['text'] as String?) ?? '',
        detail: (j['detail'] as String?) ?? '',
        checked: j['checked'] == true,
        expanded: j['expanded'] != false,
        icon: (j['icon'] as String?) ?? '💡',
        k: ((j['k'] as num?)?.toInt() ?? 1).clamp(1, 5),
        linkedItemId: j['linkedItemId'] as String?,
      );

  static List<PageBlock> decodeList(String raw) {
    try {
      final d = jsonDecode(raw);
      if (d is! List) return const <PageBlock>[];
      return d
          .whereType<Map<Object?, Object?>>()
          .map((m) => PageBlock.fromJson(Map<String, Object?>.from(m)))
          .toList();
    } on FormatException {
      return const <PageBlock>[];
    }
  }

  static String encodeList(List<PageBlock> blocks) => jsonEncode(blocks.map((b) => b.toJson()).toList());
}

class PageFolder {
  const PageFolder({
    required this.id,
    required this.name,
    this.emoji = '📁',
    this.k = 1,
    this.sortOrder = 0,
    this.createdAt = 0,
    this.updatedAt = 0,
  });

  final String id;
  final String name;
  final String emoji;
  final int k;
  final int sortOrder;
  final int createdAt;
  final int updatedAt;

  PageFolder copyWith({
    String? id,
    String? name,
    String? emoji,
    int? k,
    int? sortOrder,
    int? createdAt,
    int? updatedAt,
  }) =>
      PageFolder(
        id: id ?? this.id,
        name: name ?? this.name,
        emoji: emoji ?? this.emoji,
        k: k ?? this.k,
        sortOrder: sortOrder ?? this.sortOrder,
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'name': name,
        'emoji': emoji,
        'k': k,
        'sortOrder': sortOrder,
      };

  factory PageFolder.fromJson(Map<String, Object?> j) => PageFolder(
        id: (j['id'] as String?) ?? newId(),
        name: (j['name'] as String?) ?? 'Folder',
        emoji: (j['emoji'] as String?) ?? '📁',
        k: ((j['k'] as num?)?.toInt() ?? 1).clamp(1, 5),
        sortOrder: (j['sortOrder'] as num?)?.toInt() ?? 0,
      );
}

class NotePage {
  const NotePage({
    required this.id,
    required this.title,
    this.emoji = '📝',
    this.folderId,
    this.style = PageStyle.clean,
    this.cover = CoverPattern.none,
    this.k = 1,
    this.pinned = false,
    this.tags = const <String>[],
    this.blocks = const <PageBlock>[],
    this.linkedItemId,
    this.createdAt = 0,
    this.updatedAt = 0,
  });

  final String id;
  final String title;
  final String emoji;
  final String? folderId;
  final PageStyle style;
  final CoverPattern cover;
  final int k;
  final bool pinned;
  final List<String> tags;
  final List<PageBlock> blocks;
  final String? linkedItemId;
  final int createdAt;
  final int updatedAt;

  NotePage copyWith({
    String? id,
    String? title,
    String? emoji,
    String? folderId,
    bool clearFolder = false,
    PageStyle? style,
    CoverPattern? cover,
    int? k,
    bool? pinned,
    List<String>? tags,
    List<PageBlock>? blocks,
    String? linkedItemId,
    bool clearLinkedItem = false,
    int? createdAt,
    int? updatedAt,
  }) =>
      NotePage(
        id: id ?? this.id,
        title: title ?? this.title,
        emoji: emoji ?? this.emoji,
        folderId: clearFolder ? null : (folderId ?? this.folderId),
        style: style ?? this.style,
        cover: cover ?? this.cover,
        k: k ?? this.k,
        pinned: pinned ?? this.pinned,
        tags: tags ?? this.tags,
        blocks: blocks ?? this.blocks,
        linkedItemId: clearLinkedItem ? null : (linkedItemId ?? this.linkedItemId),
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );

  int get todoTotal => blocks.where((b) => b.type == PageBlockType.todo).length;
  int get todoDone => blocks.where((b) => b.type == PageBlockType.todo && b.checked).length;

  int get wordCount {
    var count = 0;
    for (final s in <String>[title, ...blocks.map((b) => '${b.text} ${b.detail}')]) {
      final trimmed = s.trim();
      if (trimmed.isEmpty) continue;
      count += trimmed.split(RegExp(r'\s+')).length;
    }
    return count;
  }

  String get plainSnippet {
    for (final b in blocks) {
      final t = b.text.trim();
      if (t.isNotEmpty) return t;
    }
    return 'Empty page';
  }

  /// Renders cleanly to Markdown for copy/share/export.
  String toMarkdown() {
    final buf = StringBuffer('# ${emoji.isNotEmpty ? '$emoji ' : ''}${title.isEmpty ? 'Untitled' : title}\n\n');
    var numIdx = 0;
    for (final b in blocks) {
      if (b.type != PageBlockType.numbered) numIdx = 0;
      switch (b.type) {
        case PageBlockType.paragraph:
          if (b.text.isNotEmpty) buf.writeln('${b.text}\n');
        case PageBlockType.h1:
          buf.writeln('# ${b.text}\n');
        case PageBlockType.h2:
          buf.writeln('## ${b.text}\n');
        case PageBlockType.h3:
          buf.writeln('### ${b.text}\n');
        case PageBlockType.bullet:
          buf.writeln('- ${b.text}');
        case PageBlockType.numbered:
          numIdx++;
          buf.writeln('$numIdx. ${b.text}');
        case PageBlockType.todo:
          buf.writeln('- [${b.checked ? 'x' : ' '}] ${b.text}');
        case PageBlockType.toggle:
          buf.writeln('> **${b.text}**');
          if (b.detail.isNotEmpty) buf.writeln('> ${b.detail}');
          buf.writeln();
        case PageBlockType.callout:
          buf.writeln('> ${b.icon} ${b.text}\n');
        case PageBlockType.quote:
          buf.writeln('> ${b.text}\n');
        case PageBlockType.code:
          buf.writeln('```\n${b.text}\n```\n');
        case PageBlockType.divider:
          buf.writeln('---\n');
        case PageBlockType.link:
          if (b.text.isNotEmpty) buf.writeln('- [[${b.text}]]');
      }
    }
    return buf.toString().trim();
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'title': title,
        'emoji': emoji,
        'folderId': folderId,
        'style': style.name,
        'cover': cover.name,
        'k': k,
        'pinned': pinned,
        'tags': tags,
        'blocks': blocks.map((b) => b.toJson()).toList(),
        if (linkedItemId != null) 'linkedItemId': linkedItemId,
      };

  factory NotePage.fromJson(Map<String, Object?> j) => NotePage(
        id: (j['id'] as String?) ?? newId(),
        title: (j['title'] as String?) ?? 'Untitled',
        emoji: (j['emoji'] as String?) ?? '📝',
        folderId: j['folderId'] as String?,
        style: PageStyle.parse(j['style']),
        cover: CoverPattern.parse(j['cover']),
        k: ((j['k'] as num?)?.toInt() ?? 1).clamp(1, 5),
        pinned: j['pinned'] == true,
        tags: (j['tags'] is List) ? (j['tags'] as List).whereType<String>().toList() : const <String>[],
        blocks: (j['blocks'] is List)
            ? (j['blocks'] as List)
                .whereType<Map<Object?, Object?>>()
                .map((m) => PageBlock.fromJson(Map<String, Object?>.from(m)))
                .toList()
            : const <PageBlock>[],
        linkedItemId: j['linkedItemId'] as String?,
      );
}

class PageTemplate {
  const PageTemplate({
    required this.id,
    required this.name,
    required this.description,
    required this.emoji,
    required this.style,
    required this.cover,
    required this.k,
    required this.tags,
    required this.blocks,
  });

  final String id;
  final String name;
  final String description;
  final String emoji;
  final PageStyle style;
  final CoverPattern cover;
  final int k;
  final List<String> tags;
  final List<PageBlock> Function() blocks;

  NotePage instantiate({String? folderId, String? customTitle, String? linkedItemId}) => NotePage(
        id: newId(),
        title: customTitle ?? (id == 'blank' ? '' : name),
        emoji: emoji,
        folderId: folderId,
        style: style,
        cover: cover,
        k: k,
        tags: tags,
        linkedItemId: linkedItemId,
        blocks: blocks(),
      );
}

const List<String> kCuratedPageEmojis = <String>[
  '📝', '✨', '📓', '🎯', '💡', '🌿', '🚀', '📚', '🧠', '🎨', '⚡', '🕊️', '🔥', '📌', '🗺️', '☕',
];

const List<String> kCuratedFolderEmojis = <String>[
  '📁', '💼', '🌿', '📚', '💡', '🏠', '🎨', '⚡', '✈️', '💰',
];

const List<String> kCalloutIcons = <String>['💡', '📌', '✨', '🎯', '⚠️', '🌿'];

final List<PageTemplate> kPageTemplates = <PageTemplate>[
  PageTemplate(
    id: 'blank',
    name: 'Blank page',
    description: 'Open canvas for quick thoughts',
    emoji: '📝',
    style: PageStyle.clean,
    cover: CoverPattern.none,
    k: 1,
    tags: const <String>[],
    blocks: () => <PageBlock>[PageBlock(id: newId(), type: PageBlockType.paragraph)],
  ),
  PageTemplate(
    id: 'journal',
    name: 'Daily journal',
    description: 'Intentions, gratitude & reflection',
    emoji: '🌿',
    style: PageStyle.journal,
    cover: CoverPattern.waves,
    k: 2,
    tags: const <String>['journal'],
    blocks: () => <PageBlock>[
      PageBlock(id: newId(), type: PageBlockType.callout, icon: '✨', text: 'One thing that matters most today', k: 2),
      PageBlock(id: newId(), type: PageBlockType.h2, text: 'Morning focus'),
      PageBlock(id: newId(), type: PageBlockType.todo, text: 'Deep work block before noon'),
      PageBlock(id: newId(), type: PageBlockType.todo, text: 'Move body or walk outside'),
      PageBlock(id: newId(), type: PageBlockType.divider),
      PageBlock(
        id: newId(),
        type: PageBlockType.toggle,
        text: 'Evening reflection',
        detail: 'What gave me energy today? What can wait until tomorrow?',
        expanded: true,
      ),
    ],
  ),
  PageTemplate(
    id: 'meeting',
    name: 'Meeting notes',
    description: 'Agenda, key decisions & follow-ups',
    emoji: '💼',
    style: PageStyle.clean,
    cover: CoverPattern.grid,
    k: 1,
    tags: const <String>['work'],
    blocks: () => <PageBlock>[
      PageBlock(id: newId(), type: PageBlockType.callout, icon: '📌', text: 'Attendees & context', k: 1),
      PageBlock(id: newId(), type: PageBlockType.h2, text: 'Discussion points'),
      PageBlock(id: newId(), type: PageBlockType.bullet, text: 'Topic one'),
      PageBlock(id: newId(), type: PageBlockType.bullet, text: 'Topic two'),
      PageBlock(id: newId(), type: PageBlockType.h2, text: 'Action items'),
      PageBlock(id: newId(), type: PageBlockType.todo, text: 'Share summary with the team'),
    ],
  ),
  PageTemplate(
    id: 'brief',
    name: 'Project brief',
    description: 'Editorial spec, goals & milestones',
    emoji: '🚀',
    style: PageStyle.editorial,
    cover: CoverPattern.gradient,
    k: 5,
    tags: const <String>['project'],
    blocks: () => <PageBlock>[
      PageBlock(id: newId(), type: PageBlockType.callout, icon: '🎯', text: 'Objective & success metric', k: 5),
      PageBlock(id: newId(), type: PageBlockType.quote, text: 'Keep scope sharp — ship the smallest thing that delights.'),
      PageBlock(id: newId(), type: PageBlockType.h2, text: 'Milestones'),
      PageBlock(id: newId(), type: PageBlockType.numbered, text: 'Research & sketch key flows'),
      PageBlock(id: newId(), type: PageBlockType.numbered, text: 'Build core experience'),
      PageBlock(id: newId(), type: PageBlockType.toggle, text: 'Open questions', detail: 'List edge cases and dependencies here.'),
    ],
  ),
  PageTemplate(
    id: 'reading',
    name: 'Book & reading notes',
    description: 'Quotes, key ideas & takeaways',
    emoji: '📚',
    style: PageStyle.editorial,
    cover: CoverPattern.dots,
    k: 3,
    tags: const <String>['reading'],
    blocks: () => <PageBlock>[
      PageBlock(id: newId(), type: PageBlockType.callout, icon: '💡', text: 'Core thesis in one sentence', k: 3),
      PageBlock(id: newId(), type: PageBlockType.h2, text: 'Memorable quote'),
      PageBlock(id: newId(), type: PageBlockType.quote, text: 'Paste a line worth remembering…'),
      PageBlock(id: newId(), type: PageBlockType.h2, text: 'Key takeaways'),
      PageBlock(id: newId(), type: PageBlockType.bullet, text: 'Idea 1'),
      PageBlock(id: newId(), type: PageBlockType.bullet, text: 'How I can apply this week'),
    ],
  ),
  PageTemplate(
    id: 'weekly',
    name: 'Weekly review',
    description: 'Wins, lessons & next week reset',
    emoji: '🎯',
    style: PageStyle.mono,
    cover: CoverPattern.grid,
    k: 4,
    tags: const <String>['review'],
    blocks: () => <PageBlock>[
      PageBlock(id: newId(), type: PageBlockType.h2, text: 'Top 3 wins'),
      PageBlock(id: newId(), type: PageBlockType.numbered, text: 'Completed milestone'),
      PageBlock(id: newId(), type: PageBlockType.numbered, text: 'Small daily habit kept'),
      PageBlock(id: newId(), type: PageBlockType.divider),
      PageBlock(id: newId(), type: PageBlockType.h2, text: 'Reset checklist'),
      PageBlock(id: newId(), type: PageBlockType.todo, text: 'Clear overdue tasks'),
      PageBlock(id: newId(), type: PageBlockType.todo, text: 'Pick top 3 priorities for Monday'),
    ],
  ),
];
