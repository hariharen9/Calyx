import '../data/models/item.dart';

/// `taskGroups()`
class TaskGroups {
  const TaskGroups({
    required this.open,
    required this.today,
    required this.upcoming,
    required this.anytime,
    required this.done,
  });

  final List<Item> open;
  final List<Item> today; // due today or overdue
  final List<Item> upcoming;
  final List<Item> anytime;
  final List<Item> done;
}

const Map<String, int> _priRank = <String, int>{'high': 0, 'med': 1, 'low': 2};

TaskGroups taskGroups(List<Item> items, String today, {List<String> customOrder = const <String>[]}) {
  final tasks = items.where((i) => i.type == ItemType.task).toList();
  final open = tasks.where((i) => !i.done).toList();
  final orderMap = <String, int>{
    for (var i = 0; i < customOrder.length; i++) customOrder[i]: i,
  };

  int byPri(Item a, Item b) {
    final c = (a.date ?? '9').compareTo(b.date ?? '9');
    if (c != 0) return c;
    final oa = orderMap[a.id];
    final ob = orderMap[b.id];
    if (oa != null && ob != null) return oa.compareTo(ob);
    return (_priRank[a.pri ?? 'med'] ?? 1) - (_priRank[b.pri ?? 'med'] ?? 1);
  }

  return TaskGroups(
    open: open,
    today: open.where((i) => i.date != null && i.date!.compareTo(today) <= 0).toList()..sort(byPri),
    upcoming: open.where((i) => i.date != null && i.date!.compareTo(today) > 0).toList()..sort(byPri),
    anytime: open.where((i) => i.date == null).toList()..sort(byPri),
    done: tasks.where((i) => i.done).toList()
      ..sort((a, b) => (b.date ?? '').compareTo(a.date ?? '')),
  );
}
