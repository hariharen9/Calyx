/// Verbatim port of the mock's `ICONS` object. `rect` and `circle`
/// primitives are converted into equivalent path data so every icon paints
/// through one `CustomPainter`.
///
/// Circle as path: two arcs of one radius at y = cy.
/// Rounded rect as path: four arcs of `rx` at the corners.
library;

String circlePath(double cx, double cy, double r) {
  final x0 = cx - r;
  return 'M$x0 $cy'
      'a$r $r 0 1 0 ${2 * r} 0'
      'a$r $r 0 1 0 ${-2 * r} 0z';
}

String roundedRectPath(double x, double y, double w, double h, double r) {
  return 'M${x + r} $y'
      'h${w - 2 * r}'
      'a$r $r 0 0 1 $r $r'
      'v${h - 2 * r}'
      'a$r $r 0 0 1 ${-r} $r'
      'h${-(w - 2 * r)}'
      'a$r $r 0 0 1 ${-r} ${-r}'
      'v${-(h - 2 * r)}'
      'a$r $r 0 0 1 $r ${-r}z';
}

final String _cal = '${roundedRectPath(3, 5, 18, 16, 3)}M3 10h18M8 3v4M16 3v4';
final String _tasks =
    '${roundedRectPath(3, 3, 18, 18, 5)}m8 12.2 2.8 2.8L16 9.5';
final String _search = '${circlePath(11, 11, 7)}m20 20-4-4';
final String _settings =
    'M4 7h9M17 7h3M4 17h3M11 17h9'
    '${circlePath(15, 7, 2.2)}'
    '${circlePath(9, 17, 2.2)}';
final String _scissors =
    '${circlePath(6, 6, 3)}'
    '${circlePath(6, 18, 3)}'
    'm8.4 8 11.1 9M8.4 16l11.1-9';
final String _car =
    'M4 15v-3.2L6.2 6.5h11.6L20 11.8V15'
    '${roundedRectPath(3, 15, 18, 4.5, 1.5)}'
    'M7 17.2h.01M17 17.2h.01';
/// `<rect x=3 y=8.5 width=18 height=7 rx=3.5 transform="rotate(-35 12 12)"/>`
/// plus the divider `m9.5 9.5 5 5`, transformed by hand into path data.
final String _pill =
    'M9.27 4.68'
    'a3.5 3.5 0 0 1 4.95 0'
    'l3.1 3.1'
    'a3.5 3.5 0 0 1-4.95 4.95'
    'l-3.1-3.1'
    'a3.5 3.5 0 0 1 0-4.95z'
    'M6.92 6.58l5 5';
final String _gift =
    '${roundedRectPath(3.5, 9, 17, 11.5, 2)}'
    'M12 9v11.5M3.5 14h17'
    'M12 9c-1.5-4-5.5-3.5-5-1.5.5 1.5 3 1.5 5 1.5z'
    'M12 9c1.5-4 5.5-3.5 5-1.5-.5 1.5-3 1.5-5 1.5z';
final String _clock = '${circlePath(12, 12, 9)}M12 7v5l3 2';
final String _globe =
    '${circlePath(12, 12, 9)}'
    'M3 12h18M12 3c3 3 3 15 0 18M12 3c-3 3-3 15 0 18';
final String _pin =
    'M12 21s6.5-5.8 6.5-11a6.5 6.5 0 0 0-13 0C5.5 15.2 12 21 12 21z'
    '${circlePath(12, 10, 2.3)}';
final String _sun =
    '${circlePath(12, 12, 4)}'
    'M12 3v2M12 19v2M3 12h2M19 12h2'
    'M5.6 5.6 7 7M17 17l1.4 1.4M18.4 5.6 17 7M7 17l-1.4 1.4';

const String _home = 'M3.5 11 12 3.5 20.5 11M5.5 9.5V20h13V9.5M10 20v-5.5h4V20';
const String _track = 'M3 17.5 8.5 11l4 3.2L20 6M14.5 6H20v5.5';
const String _plus = 'M12 5v14M5 12h14';
const String _chevL = 'm15 5-7 7 7 7';
const String _chevR = 'm9 5 7 7-7 7';
const String _x = 'm6 6 12 12M18 6 6 18';
const String _check = 'm5 12.5 4.5 4.5L19 7.5';
const String _drop = 'M12 3s6.5 6.5 6.5 11.2a6.5 6.5 0 0 1-13 0C5.5 9.5 12 3 12 3z';
const String _dumbbell = 'M6.5 6.5v11M17.5 6.5v11M3.5 9.5v5M20.5 9.5v5M6.5 12h11';
const String _fuel =
    'M4.5 20.5V5.5a2 2 0 0 1 2-2h6a2 2 0 0 1 2 2v15M3 20.5h13'
    'M14.5 9H17a2 2 0 0 1 2 2v5a1.6 1.6 0 0 0 3.2 0V9L19 5.8M7 8h5';
const String _leaf =
    'M5 19.5C5 10 10.5 4.5 20 4.5c0 9.5-5 15-14.5 15z'
    'M5 19.5c3-5.5 6-8.5 10-10.5';
const String _book = 'M5 4.5h10a3 3 0 0 1 3 3v12H8a3 3 0 0 1-3-3zM5 16.5a3 3 0 0 1 3-3h10';
const String _bell = 'M6 16.5V11a6 6 0 0 1 12 0v5.5l1.8 1.8H4.2zM10 21h4';
const String _repeat =
    'm17 3 3 3-3 3M4 11V9.5A3.5 3.5 0 0 1 7.5 6H20'
    'm-13 15-3-3 3-3M20 13v1.5a3.5 3.5 0 0 1-3.5 3.5H4';
const String _trash = 'M4 7h16M10 11v6M14 11v6M6 7l1 12.5h10L18 7M9 7V4h6v3';
const String _hourglass =
    'M6 3h12M6 21h12M7 3c0 5.5 5 6.5 5 9s-5 3.5-5 9M17 3c0 5.5-5 6.5-5 9s5 3.5 5 9';
const String _spark = 'm12 3 1.9 5.1L19 10l-5.1 1.9L12 17l-1.9-5.1L5 10l5.1-1.9zM19 16v4M17 18h4';
const String _note = 'M5 4h14v12l-5 5H5zM14 21v-5h5M8.5 9h7M8.5 13h4';
const String _more = 'M5 12h.01M12 12h.01M19 12h.01';
const String _edit = 'M4 20h4L19 9a2.8 2.8 0 0 0-4-4L4 16z';
const String _flag = 'M5.5 21V4M5.5 4.5h12l-2.5 4 2.5 4h-12';
const String _arrow = 'M5 12h14M13 6l6 6-6 6';
const String _undo = 'M9 14 4 9l5-5M4 9h10a6 6 0 0 1 0 12h-3';

final Map<String, String> kIconPaths = <String, String>{
  'home': _home,
  'cal': _cal,
  'tasks': _tasks,
  'track': _track,
  'plus': _plus,
  'search': _search,
  'settings': _settings,
  'chevL': _chevL,
  'chevR': _chevR,
  'x': _x,
  'check': _check,
  'scissors': _scissors,
  'drop': _drop,
  'car': _car,
  'dumbbell': _dumbbell,
  'fuel': _fuel,
  'leaf': _leaf,
  'pill': _pill,
  'book': _book,
  'bell': _bell,
  'gift': _gift,
  'repeat': _repeat,
  'trash': _trash,
  'clock': _clock,
  'hourglass': _hourglass,
  'spark': _spark,
  'globe': _globe,
  'pin': _pin,
  'note': _note,
  'more': _more,
  'edit': _edit,
  'flag': _flag,
  'arrow': _arrow,
  'sun': _sun,
  'undo': _undo,
};

const List<String> kLogIcons = <String>[
  'scissors',
  'car',
  'dumbbell',
  'drop',
  'fuel',
  'leaf',
  'pill',
  'book',
];
