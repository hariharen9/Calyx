/// The bundled Calyx voice lexicon.
///
/// This is deliberately a plain const map rather than a downloaded model: the
/// speech-to-text model lives in the OS (Android's on-device recognizer when
/// available), while this lexicon is the deterministic semantic layer that
/// turns a transcript into a Calyx item. It ships with the APK, works offline
/// and is covered by unit tests.
library;

class VoiceLexicon {
  const VoiceLexicon._();

  /// Filler and wake words stripped before understanding.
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
    'like',
    'okay',
    'ok',
    'please',
    'thanks',
  };

  static const List<String> wakeWords = <String>[
    'hey calyx',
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
    'create',
    'make',
    'new',
    'schedule',
    'note',
    'remember',
    'please',
    'can you',
    'could you',
    'would you',
    'will you',
    'help me',
    'i need to',
    'i have to',
    'i got to',
    'i gotta',
    'gotta',
    'need to',
    'have to',
    'do not forget to',
    'make sure i',
    'make sure to',
    'i want to',
    'i should',
    'i must',
    'let me',
    'put on my calendar',
    'add to my calendar',
    'set up',
    'book',
    'remind me to',
    'remind me',
    'reminder to',
    'reminder',
    'alert me to',
    'alert me',
    'notify me to',
    'notify me',
    'ping me to',
    'ping me',
    'task',
    'todo',
    'to do',
    'to-do',
    'event',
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
    'drink',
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
    'visit',
    'call with',
    'meet with',
    'meeting with',
    'catch up',
    'catch-up',
    'date with',
    'date night',
    'hair appointment',
    'massage',
    'physio',
    'physiotherapy',
    'surgery',
    'viewing',
    'showing',
    'rehearsal',
    'practice',
    'ceremony',
    'graduation',
    'birthday',
    'anniversary',
    'holiday',
    'vacation',
    'trip',
    'flight to',
    'check in',
    'check-in',
  };

  /// Verbs that strongly suggest an actionable task.
  static const Set<String> taskVerbs = <String>{
    'buy',
    'pay',
    'call',
    'email',
    'text',
    'message',
    'send',
    'submit',
    'finish',
    'complete',
    'stop',
    'start',
    'clean',
    'fix',
    'repair',
    'pick up',
    'drop off',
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
    'collect',
    'pickup',
    'drop',
    'feed',
    'walk',
    'medicate',
    'take',
    'refill',
    'restock',
    'buy more',
  };

  /// Verbs/phrases that signal "this already happened, log it".
  static const Set<String> logVerbs = <String>{
    'log',
    'logged',
    'track',
    'tracked',
    'record',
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
    'completed',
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
  };

  static const Set<String> alarmCues = <String>{
    'alarm',
    'wake me',
    'wake me up',
    'wake up',
    'wake',
    'loud alarm',
    'loud reminder',
    'ring me',
    'make it loud',
  };

  static const Set<String> reminderCues = <String>{
    'remind',
    'reminder',
    'remind me',
    'alert me',
    'notify me',
    'ping me',
    'don\'t forget',
    'do not forget',
    'remember to',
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
  };

  static const Set<String> completeCues = <String>{
    'mark done',
    'mark as done',
    'mark complete',
    'mark as complete',
    'mark finished',
    'mark as finished',
    'complete',
    'completed',
    'finish',
    'finished',
    'i finished',
    'i completed',
    'i did',
    'done with',
    'check off',
    'tick off',
    'cross off',
    'tick',
    'check',
    'set done',
    'set as done',
  };

  static const Set<String> reopenCues = <String>{
    'reopen',
    'uncheck',
    'uncomplete',
    'mark not done',
    'mark as not done',
    'mark unfinished',
    'not done',
    'undo done',
    'set not done',
    'set as not done',
  };

  static const Set<String> deleteCues = <String>{
    'delete',
    'remove',
    'cancel',
    'get rid of',
    'throw away',
    'erase',
  };

  static const Set<String> navigationCues = <String>{
    'open',
    'show',
    'go to',
    'take me to',
    'navigate to',
    'what is on',
    'whats on',
    'what is my',
    'whats my',
    'show me',
  };

  /// Person/thing words that make "call X at 5" a reminder.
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
    if (s.contains('hair') || s.contains('barber') || s.contains('trim') || s.contains('shave')) {
      return 'scissors';
    }
    if (s.contains('car') || s.contains('wash') || s.contains('oil') || s.contains('tire') || s.contains('tyre')) {
      return 'car';
    }
    if (s.contains('gym') || s.contains('workout') || s.contains('exercise') || s.contains('run') || s.contains('lift')) {
      return 'dumbbell';
    }
    if (s.contains('water') || s.contains('plant') || s.contains('garden') || s.contains('fish')) {
      return 'leaf';
    }
    if (s.contains('fuel') || s.contains('petrol') || s.contains('gas') || s.contains('diesel')) {
      return 'fuel';
    }
    if (s.contains('pill') || s.contains('med') || s.contains('vitamin') || s.contains('medicine')) {
      return 'pill';
    }
    if (s.contains('read') || s.contains('book') || s.contains('study') || s.contains('journal')) {
      return 'book';
    }
    if (s.contains('water filter') || s.contains('filter') || s.contains('clean')) {
      return 'drop';
    }
    return 'track';
  }

  /// Maps a whole utterance to an app destination for "open ..." commands.
  static String? navigationTarget(String text) {
    final s = text.toLowerCase();
    if (s.contains('morning briefing') || s == 'briefing' || s.contains('morning')) return 'briefing';
    if (s.contains('evening rollover') || s == 'rollover' || s.contains('wrap up')) return 'rollover';
    if (s.contains('insight') || s.contains('rhythm') || s.contains('stats') || s.contains('analytics')) return 'insights';
    if (s.contains('routine') || s.contains('checklist pack') || s.contains('day block')) return 'routines';
    if (s.contains('focus') || s.contains('pomodoro') || s.contains('deep work')) return 'focus';
    if (s.contains('settings') || s.contains('preferences') || s.contains('theme')) return 'settings';
    if (s.contains('pages') || s.contains('notes') || s.contains('notebook')) return 'pages';
    if (s.contains('tasks') || s.contains('todo') || s.contains('to do') || s.contains('things to do')) return 'tasks';
    if (s.contains('track') || s.contains('days since') || s.contains('days until')) return 'track';
    if (s.contains('calendar') || s.contains('schedule') || s.contains('agenda') || s.contains('today') || s.contains('tomorrow')) {
      return 'calendar';
    }
    if (s.contains('home')) return 'home';
    return null;
  }
}
