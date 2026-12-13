part of 'voice_engine.dart';

/// The bundled Calyx voice lexicon.
///
/// This is deliberately a plain const data layer rather than a downloaded
/// model: the speech-to-text model lives in the OS (Android's on-device
/// recognizer) or in the optional Whisper bundle, while this lexicon is the
/// deterministic semantic layer that turns a transcript into a Calyx item. It
/// ships with the APK, works offline and is covered by unit tests.
class VoiceLexicon {
  const VoiceLexicon._();

  /// Filler words stripped before understanding.
  static const Set<String> fillers = <String>{
    'um',
    'umm',
    'uh',
    'uhh',
    'erm',
    'er',
    'ah',
    'hmm',
    'hmmm',
    'eh',
  };

  static const List<String> wakeWords = <String>[
    'hey calyx',
    'hi calyx',
    'okay calyx',
    'ok calyx',
    'hey calex',
    'okay calex',
    'ok calex',
    'calyx',
    'calex',
  ];

  /// Leading request verbs that should not become part of a title.
  static const Set<String> requestVerbs = <String>{
    'add',
    'add a',
    'add an',
    'create',
    'create a',
    'make',
    'new',
    'schedule',
    'note',
    'please',
    'can you',
    'could you',
    'would you',
    'will you',
    'help me',
    'i need to',
    'i need',
    'i have to',
    'i got to',
    'i gotta',
    'gotta',
    'need to',
    'have to',
    'i must',
    'i should',
    'i want to',
    'i want',
    'let me',
    'put on my calendar',
    'add to my calendar',
    'put in my calendar',
    'set up',
    'book',
    'remind',
    'remind me',
    'remind me to',
    'remind me about',
    'reminder',
    'reminder to',
    'alert me',
    'alert me to',
    'notify me',
    'notify me to',
    'ping me',
    'ping me to',
    'do not forget to',
    'make sure to',
    'make sure i',
    'task',
    'todo',
    'to do',
    'to-do',
    'event',
    'log',
    'track',
    'record',
  };

  /// Nouns that strongly suggest a calendar event rather than a task.
  static const Set<String> eventNouns = <String>{
    'meeting',
    'sync',
    'standup',
    'stand-up',
    'appointment',
    'appt',
    'interview',
    'flight',
    'train',
    'bus',
    'dinner',
    'lunch',
    'breakfast',
    'brunch',
    'coffee',
    'drinks',
    'party',
    'concert',
    'gig',
    'wedding',
    'class',
    'lecture',
    'workshop',
    'conference',
    'checkup',
    'check-up',
    'dentist',
    'doctor',
    'therapy',
    'session',
    'demo',
    'performance',
    'rehearsal',
    'movie',
    'cinema',
    'match',
    'massage',
    'physio',
    'physiotherapy',
    'surgery',
    'viewing',
    'reunion',
    'ceremony',
    'graduation',
    'anniversary',
    'vacation',
    'trip',
    'check in',
    'check-in',
    'date night',
    'date with',
    'dinner with',
    'lunch with',
    'coffee with',
    'breakfast with',
    'meet with',
    'meeting with',
    'call with',
    'catch up',
    'catch-up',
  };

  /// First words that make a phrase an event even without an event noun
  /// ("dinner at 8", "yoga tomorrow 7 am").
  static const Set<String> eventStarts = <String>{
    'dentist',
    'doctor',
    'yoga',
    'pilates',
    'massage',
    'physio',
    'dinner',
    'lunch',
    'breakfast',
    'brunch',
    'coffee',
    'drinks',
    'meeting',
    'standup',
    'stand-up',
    'interview',
    'flight',
    'train',
    'checkup',
    'check-up',
    'therapy',
    'class',
    'lecture',
    'workshop',
    'conference',
    'party',
    'concert',
    'wedding',
    'rehearsal',
  };

  /// Verbs that strongly suggest an actionable task.
  static const Set<String> taskVerbs = <String>{
    'buy',
    'pay',
    'call',
    'phone',
    'email',
    'text',
    'message',
    'send',
    'submit',
    'finish',
    'stop',
    'clean',
    'fix',
    'repair',
    'pick up',
    'pick',
    'collect',
    'drop off',
    'drop',
    'take out',
    'throw out',
    'water',
    'order',
    'renew',
    'return',
    'replace',
    'change',
    'wash',
    'do',
    'review',
    'read',
    'write',
    'prepare',
    'prep',
    'plan',
    'book',
    'cancel',
    'reschedule',
    'confirm',
    'check',
    'verify',
    'follow up',
    'follow-up',
    'unsubscribe',
    'download',
    'upload',
    'update',
    'print',
    'scan',
    'sign',
    'file',
    'organize',
    'declutter',
    'pack',
    'unpack',
    'move',
    'feed',
    'walk',
    'refill',
    'restock',
    'bring',
    'get',
    'grab',
    'find',
    'research',
    'compare',
    'reply',
    'respond',
    'apply',
    'register',
    'schedule',
    'test',
    'install',
    'study',
    'practice',
    'empty',
    'load',
    'fold',
    'iron',
    'post',
    'ship',
    'mail',
    'transfer',
    'pay off',
    'top up',
    'recharge',
    'dump',
    'shred',
  };

  /// Imperative verbs a task title may start with (includes "let me", "plan").
  static const Set<String> actionVerbs = <String>{
    'buy',
    'pay',
    'call',
    'phone',
    'email',
    'text',
    'message',
    'send',
    'submit',
    'finish',
    'stop',
    'start',
    'clean',
    'fix',
    'repair',
    'pick',
    'collect',
    'drop',
    'water',
    'order',
    'renew',
    'return',
    'replace',
    'change',
    'wash',
    'do',
    'review',
    'read',
    'write',
    'prepare',
    'prep',
    'plan',
    'cancel',
    'reschedule',
    'confirm',
    'check',
    'verify',
    'unsubscribe',
    'download',
    'upload',
    'update',
    'print',
    'scan',
    'sign',
    'file',
    'organize',
    'declutter',
    'pack',
    'unpack',
    'move',
    'feed',
    'walk',
    'refill',
    'restock',
    'bring',
    'get',
    'grab',
    'find',
    'research',
    'compare',
    'reply',
    'respond',
    'apply',
    'register',
    'book',
    'test',
    'install',
    'study',
    'practice',
    'empty',
    'load',
    'fold',
    'iron',
    'post',
    'ship',
    'mail',
    'transfer',
    'dump',
    'shred',
    'let',
    'make',
    'add',
    'create',
  };

  /// Verbs/phrases that signal "this already happened, log it".
  static const Set<String> logVerbs = <String>{
    'logged',
    'logging',
    'tracked',
    'recorded',
    'i got',
    'got',
    'i had',
    'had',
    'i did',
    'did',
    'i finished',
    'finished',
    'i completed',
    'i went',
    'went',
    'i took',
    'took',
    'i changed',
    'changed',
    'i watered',
    'watered',
    'i washed',
    'washed',
    'i cleaned',
    'cleaned',
    'i filled',
    'filled',
    'i spent',
    'spent',
    'i paid',
    'paid',
    'just had',
    'just got',
    'just did',
    'just finished',
    'just logged',
    'i bought',
    'bought',
    'i ate',
    'ate',
    'i drank',
    'drank',
    'i exercised',
    'exercised',
    'i ran',
    'ran',
    'i walked',
    'walked',
    'i visited',
    'visited',
    'i slept',
    'slept',
  };

  static const Set<String> alarmCues = <String>{
    'alarm',
    'wake me',
    'wake me up',
    'wake up',
    'loud alarm',
    'loud reminder',
    'ring me',
    'make it loud',
  };

  static const Set<String> reminderCues = <String>{
    'remind',
    'reminder',
    'remember to',
    'don\'t forget',
    'do not forget',
  };

  static const Set<String> birthdayCues = <String>{
    'birthday',
    'bday',
    'b-day',
  };

  static const Set<String> countdownCues = <String>{
    'countdown',
    'count down',
    'days until',
    'days till',
    'days left until',
    'days left till',
    'how many days until',
    'how long until',
  };

  static const Set<String> deleteCues = <String>{
    'delete',
    'remove',
    'get rid of',
    'throw away',
    'erase',
    'archive',
    'rip up',
  };

  static const Set<String> cancelCues = <String>{
    'cancel the',
    'cancel my',
    'cancel that',
    'cancel it',
  };

  static const Set<String> navigationCues = <String>{
    'open',
    'show',
    'go to',
    'goto',
    'take me to',
    'navigate to',
    'switch to',
    'jump to',
    'what is on',
    'whats on',
    'what is my',
    'whats my',
    'show me',
    'view',
    'see',
  };

  /// Person/thing words that are never part of a log name.
  static const Set<String> logStopWords = <String>{
    'i',
    'im',
    'i am',
    'i just',
    'just',
    'today',
    'yesterday',
    'tomorrow',
    'that',
    'this',
    'the',
    'a',
    'an',
    'my',
    'our',
    'for',
    'on',
    'at',
    'in',
    'to',
    'of',
    'and',
    'with',
    'please',
    'thanks',
    'thank you',
    'log',
    'logged',
    'track',
    'tracked',
    'record',
    'recorded',
    'did',
    'got',
    'had',
    'took',
    'went',
    'was',
    'were',
    'have',
    'has',
    'been',
    'another',
    'one',
  };

  /// Guess a log icon from its name. Falls back to `track`.
  static String logIconFor(String name) {
    final s = name.toLowerCase();
    if (s.contains('hair') || s.contains('barber') || s.contains('trim') || s.contains('shave') || s.contains('nails')) {
      return 'scissors';
    }
    if (s.contains('car') || s.contains('oil') || s.contains('tire') || s.contains('tyre') || s.contains('service')) {
      return 'car';
    }
    if (s.contains('gym') || s.contains('workout') || s.contains('exercise') || s.contains('run') || s.contains('lift') || s.contains('swim')) {
      return 'dumbbell';
    }
    if (s.contains('water') || s.contains('plant') || s.contains('garden') || s.contains('fish')) {
      return 'leaf';
    }
    if (s.contains('fuel') || s.contains('petrol') || s.contains('gas') || s.contains('diesel') || s.contains('charge')) {
      return 'fuel';
    }
    if (s.contains('pill') || s.contains('med') || s.contains('vitamin') || s.contains('medicine') || s.contains('dose')) {
      return 'pill';
    }
    if (s.contains('read') || s.contains('book') || s.contains('study') || s.contains('journal')) {
      return 'book';
    }
    if (s.contains('filter') || s.contains('clean') || s.contains('laundry')) {
      return 'drop';
    }
    return 'track';
  }

  /// Emoji for a new countdown derived from its name.
  static String emojiFor(String title) {
    final s = title.toLowerCase();
    if (s.contains('birthday') || s.contains('bday')) return '🎂';
    if (s.contains('trip') || s.contains('holiday') || s.contains('vacation') || s.contains('flight')) return '✈️';
    if (s.contains('wedding') || s.contains('anniversary')) return '💍';
    if (s.contains('christmas') || s.contains('xmas')) return '🎄';
    if (s.contains('exam') || s.contains('school') || s.contains('college') || s.contains('graduation')) return '🎓';
    if (s.contains('move') || s.contains('house')) return '🏡';
    if (s.contains('concert') || s.contains('show')) return '🎉';
    if (s.contains('launch') || s.contains('release') || s.contains('ship')) return '🚀';
    return '🎯';
  }

  /// Suggested target interval for a new tracker icon.
  static int logTargetFor(String icon) => switch (icon) {
        'scissors' => 28,
        'car' => 60,
        'dumbbell' => 3,
        'drop' => 7,
        'fuel' => 14,
        'leaf' => 7,
        'pill' => 30,
        'book' => 30,
        _ => 30,
      };

  /// Maps an utterance to an app destination for "open ..." commands.
  static String? navigationTarget(String text) {
    final s = text.toLowerCase();
    var rest = s;
    for (final cue in navigationCues.toList()..sort((a, b) => b.length.compareTo(a.length))) {
      rest = rest.replaceAll(RegExp(r'\b' + RegExp.escape(cue) + r'\b'), ' ');
    }
    rest = rest
        .replaceAll(RegExp(r'\b(?:my|the|me|screen|page|tab|view|section|please)\b'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (RegExp(r'\b(?:morning|briefing)\b').hasMatch(rest)) return 'briefing';
    if (RegExp(r'\b(?:evening|rollover|wrap up|wrapup)\b').hasMatch(rest)) return 'rollover';
    if (RegExp(r'\b(?:insights?|rhythm|stats|analytics|statistics)\b').hasMatch(rest)) return 'insights';
    if (RegExp(r'\b(?:routines?|day blocks?|checklist)\b').hasMatch(rest)) return 'routines';
    if (RegExp(r'\b(?:focus|pomodoro|deep work)\b').hasMatch(rest)) return 'focus';
    if (RegExp(r'\b(?:voice|microphone|mic)\b').hasMatch(rest)) return 'voice';
    if (RegExp(r'\b(?:settings?|preferences?|themes?)\b').hasMatch(rest)) return 'settings';
    if (RegExp(r'\b(?:pages?|notes?|notebook|documents?)\b').hasMatch(rest)) return 'pages';
    if (RegExp(r'\b(?:tasks?|todos?|to do)\b').hasMatch(rest)) return 'tasks';
    if (RegExp(r'\b(?:track|days since|days until|tracker)\b').hasMatch(rest)) return 'track';
    if (RegExp(r'\b(?:calendar|schedule|agenda|today|month|week)\b').hasMatch(rest)) return 'calendar';
    if (RegExp(r'\b(?:home|dashboard)\b').hasMatch(rest)) return 'home';
    return null;
  }

  /// Human-readable label for a navigation destination.
  static String navigationLabel(String target) => switch (target) {
        'home' => 'Home',
        'calendar' => 'Calendar',
        'tasks' => 'Tasks',
        'track' => 'Track',
        'pages' => 'Pages',
        'settings' => 'Settings',
        'insights' => 'Insights',
        'routines' => 'Routines',
        'briefing' => 'Morning briefing',
        'rollover' => 'Evening rollover',
        'focus' => 'Deep focus',
        'voice' => 'Voice',
        _ => target,
      };
}
