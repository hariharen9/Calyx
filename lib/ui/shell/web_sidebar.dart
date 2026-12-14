import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'focus_pill.dart';
import 'shell_exports.dart';

/// Left navigation sidebar shown on wide web viewports (`kIsWeb && width >= 760`).
/// Mobile and narrow viewports keep the floating bottom `Dock`.
class WebSidebar extends ConsumerWidget {
  const WebSidebar({
    super.key,
    required this.activeTab,
    required this.activePage,
    required this.onSelectTab,
    required this.onOpenPage,
    required this.onClosePage,
    required this.onNew,
    required this.onCommand,
  });

  final Tab activeTab;
  final PageKind? activePage;
  final ValueChanged<Tab> onSelectTab;
  final ValueChanged<PageKind> onOpenPage;
  final VoidCallback onClosePage;
  final VoidCallback onNew;
  final VoidCallback onCommand;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.t;
    final tx = context.tx;
    final actions = ref.read(appActionsProvider);
    final now = ref.watch(clockProvider).now();
    final today = ymd(now);

    return Container(
      width: 244,
      decoration: BoxDecoration(
        color: t.surface,
        border: Border(right: BorderSide(color: t.line, width: 1)),
      ),
      padding: const EdgeInsets.fromLTRB(14, 18, 14, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Row(
              children: <Widget>[
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.asset('assets/images/main-icon-leaf.webp', width: 28, height: 28),
                ),
                const SizedBox(width: 10),
                Text('Calyx', style: tx.h1.copyWith(fontSize: 22)),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: <Widget>[
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onNew,
                  child: Container(
                    height: 40,
                    decoration: BoxDecoration(
                      color: t.accent,
                      borderRadius: BorderRadius.circular(t.rMd),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        CalyxIcon('plus', size: 16, color: t.onAccent),
                        const SizedBox(width: 6),
                        Text('New', style: tx.btn.copyWith(color: t.onAccent, fontSize: 13.5)),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onCommand,
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: t.accentSoft,
                    borderRadius: BorderRadius.circular(t.rMd),
                    border: t.bw > 0 ? Border.all(color: t.line, width: t.bw) : null,
                  ),
                  alignment: Alignment.center,
                  child: CalyxIcon('spark', size: 18, color: t.accent),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          const _SectionLabel('Workspace'),
          const SizedBox(height: 6),
          _NavItem(
            icon: 'home',
            label: 'Home',
            selected: activePage == null && activeTab == Tab.home,
            onTap: () {
              if (activePage != null) onClosePage();
              onSelectTab(Tab.home);
            },
          ),
          _NavItem(
            icon: 'cal',
            label: 'Calendar',
            selected: activePage == null && activeTab == Tab.cal,
            onTap: () {
              if (activePage != null) onClosePage();
              onSelectTab(Tab.cal);
            },
          ),
          _NavItem(
            icon: 'check',
            label: 'Tasks',
            selected: activePage == null && activeTab == Tab.tasks,
            onTap: () {
              if (activePage != null) onClosePage();
              onSelectTab(Tab.tasks);
            },
          ),
          _NavItem(
            icon: 'track',
            label: 'Track',
            selected: activePage == null && activeTab == Tab.track,
            onTap: () {
              if (activePage != null) onClosePage();
              onSelectTab(Tab.track);
            },
          ),
          _NavItem(
            icon: 'note',
            label: 'Pages',
            selected: activePage == null && activeTab == Tab.pages,
            onTap: () {
              if (activePage != null) onClosePage();
              onSelectTab(Tab.pages);
            },
          ),
          const SizedBox(height: 16),
          const _SectionLabel('Rhythm & Tools'),
          const SizedBox(height: 6),
          _NavItem(
            icon: 'spark',
            label: 'Insights',
            selected: activePage == PageKind.insights,
            onTap: () => onOpenPage(PageKind.insights),
          ),
          _NavItem(
            icon: 'clock',
            label: 'Focus timer',
            selected: false,
            onTap: () => actions.openFocus(),
          ),
          _NavItem(
            icon: 'repeat',
            label: 'Routines',
            selected: false,
            onTap: () => actions.openRoutines(date: today),
          ),
          _NavItem(
            icon: now.hour < 15 ? 'sun' : 'moon',
            label: now.hour < 15 ? 'Morning briefing' : 'Evening rollover',
            selected: false,
            onTap: now.hour < 15 ? actions.openBriefing : actions.openRollover,
          ),
          const Spacer(),
          const Padding(
            padding: EdgeInsets.only(bottom: 10),
            child: FocusPill(),
          ),
          _NavItem(
            icon: 'sliders',
            label: 'Settings',
            selected: activePage == PageKind.settings,
            onTap: () => onOpenPage(PageKind.settings),
          ),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Text(
        text.toUpperCase(),
        style: context.tx.ssec.copyWith(
          fontSize: 10.5,
          letterSpacing: 0.8,
          fontWeight: FontWeight.w600,
          color: context.t.muted,
        ),
      ),
    );
  }
}

class _NavItem extends StatefulWidget {
  const _NavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_NavItem> createState() => _NavItemState();
}

class _NavItemState extends State<_NavItem> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final tx = context.tx;
    final bg = widget.selected
        ? t.accentSoft
        : (_hovered ? t.pillBg.withValues(alpha: 0.65) : const Color(0x00000000));
    final fg = widget.selected ? t.accent : t.text;

    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: MouseRegion(
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(t.rMd),
            ),
            child: Row(
              children: <Widget>[
                CalyxIcon(widget.icon, size: 18, color: widget.selected ? t.accent : t.muted),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    widget.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: tx.body(
                      13.5,
                      weight: widget.selected ? FontWeight.w600 : FontWeight.w500,
                      color: fg,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
