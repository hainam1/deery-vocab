import '../../pet_shop/domain/shop_models.dart' show loadoutFromJson, shopInt;
import '../../../core/i18n/tr.dart';

const arenaMaxBet = 200;
const arenaBetStep = 10;
const arenaMaxSkills = 2;

/// What a wrong answer costs in [ArenaGame.truefalse]; the server decides.
const arenaWrongPenalty = 100;

/// Icons and order of the quick bar; prices and stock come from the server.
const arenaSkillNames = {
  'fifty': '50:50',
  'time': '+10 giây',
  'shield': 'Khiên',
  'double': 'Nhân đôi',
};

/// Languages of the word bank, private.arena_terms on the server. Fewer than
/// the app teaches: Thai and Indonesian are left out.
const arenaLanguages = {
  'en',
  'vi',
  'zh',
  'ja',
  'ko',
  'fr',
  'de',
  'es',
  'it',
  'pt',
  'ru',
};

/// Keep in step with private.arena_game_ready on the server.
const arenaSpellingLanguages = {
  'en',
  'fr',
  'de',
  'es',
  'it',
  'pt',
  'ru',
};

/// Every game runs on the same server rules, stakes and skills.
enum ArenaGame {
  quiz('Đố nghĩa', 'Chọn nghĩa đúng của từ.'),
  chain('Nối từ', 'Chọn từ bắt đầu bằng chữ cuối của từ trước.'),
  pairs('Ghép cặp', 'Ghép bốn từ với nghĩa của chúng.', 25),
  scramble('Xếp chữ', 'Xếp các chữ cái thành từ.', 25),
  missing('Chữ còn thiếu', 'Tìm chữ cái bị thiếu trong từ.'),
  listen('Nghe chọn từ', 'Nghe đọc rồi chọn nghĩa đúng.'),
  truefalse(
      'Đúng hay Sai', 'Từ và nghĩa có khớp nhau không? Trả lời thật nhanh!', 8);

  const ArenaGame(this.label, this.description, [this.seconds = 15]);

  /// The games a new match can be started with. [chain] is retired: matches
  /// that already use it can still be finished and read.
  static const playable = [
    quiz,
    truefalse,
    pairs,
    scramble,
    missing,
    listen,
  ];

  final String label;
  final String description;

  /// Time for one question; the server decides.
  final int seconds;

  /// Whether the game can be played in the language with this code. The other
  /// games compare single letters; the server refuses them as well.
  bool availableIn(String language) =>
      arenaSpellingLanguages.contains(language) ||
      arenaLanguages.contains(language) &&
          (this == quiz ||
              this == truefalse ||
              this == pairs ||
              this == listen);

  /// Answered with a text instead of one of four options.
  bool get usesText => this == pairs || this == scramble;

  /// With two options left out of two, 50:50 would be the answer itself.
  bool offers(String skill) => this != truefalse || skill != 'fifty';

  /// Matches from before there was a choice of games are quizzes.
  static ArenaGame fromJson(Object? json) => json == null
      ? quiz
      : values.asNameMap()[json] ??
          (throw const FormatException('Unknown arena game'));
}

/// How hard the words are. The first four follow the CEFR levels A1 to B2.
enum ArenaLevel {
  easy('Dễ', 'Từ thông dụng nhất, trình độ A1.'),
  medium('Trung bình', 'Từ hay gặp hằng ngày, trình độ A2.'),
  hard('Khó', 'Từ rộng hơn, trình độ B1.'),
  extreme('Cực khó', 'Từ ít gặp, trình độ B2.'),
  mix('Trộn', 'Khó dần: câu 1–3 dễ, 4–6 trung bình, 7–8 khó, 9–10 cực khó.');

  const ArenaLevel(this.label, this.description);
  final String label;
  final String description;

  /// Matches from before there was a choice of levels.
  static ArenaLevel fromJson(Object? json) =>
      values.asNameMap()[json] ?? ArenaLevel.easy;

  static ArenaLevel forProficiency(String? code) => switch (code) {
        'intermediate' => medium,
        'advanced' => hard,
        _ => easy,
      };
}

/// What both players of a match answer in.
class ArenaSetup {
  const ArenaSetup({this.language = 'en', this.level = ArenaLevel.easy});
  final String language;
  final ArenaLevel level;

  ArenaSetup copyWith({String? language, ArenaLevel? level}) => ArenaSetup(
        language: language ?? this.language,
        level: level ?? this.level,
      );

  /// The same choice, in a language the game works in.
  ArenaSetup forGame(ArenaGame game) =>
      game.availableIn(language) ? this : copyWith(language: 'en');
}

enum ArenaStatus {
  waiting('waiting'),
  inProgress('in_progress'),
  completed('completed'),
  cancelled('cancelled');

  const ArenaStatus(this.wire);
  final String wire;
}

enum ArenaOutcome { win, loss, draw }

/// What can be sent to the other player after a match. The server knows the
/// same names and takes nothing else.
enum ArenaEmote {
  laugh('😂', 'Cười'),
  love('❤️', 'Yêu quá'),
  clap('👏', 'Vỗ tay'),
  good('👍', 'Giỏi lắm'),
  fire('🔥', 'Bùng cháy'),
  wow('😮', 'Bất ngờ'),
  cry('😭', 'Khóc'),
  angry('😤', 'Phục thù');

  const ArenaEmote(this.symbol, this.label);
  final String symbol;
  final String label;
}

/// The last feeling a player sent and how many so far: the same one twice in a
/// row shows twice.
typedef ArenaFeeling = ({ArenaEmote? emote, int count});

/// The friend picked before opening the lobby.
class ArenaFriend {
  const ArenaFriend({required this.id, required this.name, this.avatarUrl});
  final String id;
  final String name;
  final String? avatarUrl;
}

class ArenaMatch {
  const ArenaMatch({
    required this.id,
    required this.isPractice,
    this.game = ArenaGame.quiz,
    this.setup = const ArenaSetup(),
    required this.status,
    required this.endReason,
    required this.isHost,
    required this.bet,
    required this.questionCount,
    required this.expiresAt,
    required this.answered,
    required this.myScore,
    required this.myFinished,
    required this.opponentFinished,
    required this.opponentScore,
    required this.outcome,
    required this.opponentId,
    required String? opponentName,
    required this.opponentAvatarUrl,
    required this.opponentLoadout,
    required this.review,
    this.canEmote = false,
    this.myFeeling = (emote: null, count: 0),
    this.opponentFeeling = (emote: null, count: 0),
  }) : _opponentName = opponentName;

  factory ArenaMatch.fromJson(Object? json) {
    if (json is! Map) throw const FormatException('Invalid arena match');
    final opponent = json['opponent'];
    final outcome = json['outcome'];
    return ArenaMatch(
      id: json['id'] as String,
      isPractice: json['mode'] == 'practice',
      game: ArenaGame.fromJson(json['game']),
      setup: ArenaSetup(
        language: json['language'] as String? ?? 'en',
        level: ArenaLevel.fromJson(json['level']),
      ),
      status: ArenaStatus.values.firstWhere(
        (value) => value.wire == json['status'],
        orElse: () => throw const FormatException('Unknown arena status'),
      ),
      endReason: json['end_reason'] as String?,
      isHost: json['is_host'] == true,
      bet: shopInt(json['bet'], 'bet'),
      questionCount: shopInt(json['question_count'], 'question_count'),
      expiresAt: DateTime.parse(json['expires_at'] as String),
      answered: shopInt(json['answered'], 'answered'),
      myScore: shopInt(json['my_score'], 'my_score'),
      myFinished: json['my_finished'] == true,
      opponentFinished: json['opponent_finished'] == true,
      opponentScore: json['opponent_score'] == null
          ? null
          : shopInt(json['opponent_score'], 'opponent_score'),
      outcome: outcome == null
          ? null
          : ArenaOutcome.values.byName(outcome as String),
      // The peer can delete their account while the match row survives.
      opponentId: opponent is Map ? opponent['id'] as String? : null,
      opponentName: opponent is Map ? opponent['name'] as String? : null,
      opponentAvatarUrl:
          opponent is Map ? opponent['avatar_url'] as String? : null,
      opponentLoadout:
          loadoutFromJson(opponent is Map ? opponent['loadout'] : null),
      review: List.unmodifiable([
        if (json['review'] is List)
          for (final row in json['review'] as List) ArenaReview.fromJson(row),
      ]),
      canEmote: json['can_emote'] == true,
      myFeeling: _feeling(json['my_emote'], json['my_emotes']),
      opponentFeeling:
          _feeling(json['opponent_emote'], json['opponent_emotes']),
    );
  }

  static ArenaFeeling _feeling(Object? emote, Object? count) => (
        emote: ArenaEmote.values.asNameMap()[emote],
        count: count is int ? count : 0,
      );

  final String id;
  final bool isPractice;
  final ArenaGame game;
  final ArenaSetup setup;
  final ArenaStatus status;
  final String? endReason;
  final bool isHost;
  final int bet;
  final int questionCount;
  final DateTime expiresAt;
  final int answered;
  final int myScore;
  final bool myFinished;
  final bool opponentFinished;
  final int? opponentScore;
  final ArenaOutcome? outcome;
  final String? opponentId;
  final String? _opponentName;
  final String? opponentAvatarUrl;
  final Map<String, String> opponentLoadout;
  final List<ArenaReview> review;
  final bool canEmote;
  final ArenaFeeling myFeeling;
  final ArenaFeeling opponentFeeling;

  /// Looked up on read so a language switch also reaches loaded matches.
  String get opponentName =>
      isPractice ? tr('Capy máy') : _opponentName ?? tr('Người chơi');

  bool get isInvite => status == ArenaStatus.waiting && !isHost;
  bool get canPlay => status == ArenaStatus.inProgress && !myFinished;

  bool get isOver =>
      status == ArenaStatus.completed || status == ArenaStatus.cancelled;

  /// Net coins from the stake once the match is decided.
  int get coinResult => switch (outcome) {
        ArenaOutcome.win => bet,
        ArenaOutcome.loss => -bet,
        _ => 0,
      };
}

/// Unlike a count, points can be negative: see [arenaWrongPenalty].
int _points(Object? value) => value is int
    ? value
    : throw const FormatException('points must be an integer');

/// A noun with its plural, "der Stuhl" and "die Stühle".
typedef ArenaPlural = ({String word, String plural});

/// Empty for words without a plural, and from servers that do not send it yet.
List<ArenaPlural> _plurals(Object? json) => List.unmodifiable([
      if (json is List)
        for (final row in json.cast<Map>())
          (word: row['word'] as String, plural: row['plural'] as String),
    ]);

class ArenaReview {
  const ArenaReview({
    required this.prompt,
    required this.answer,
    required this.choice,
    required this.isCorrect,
    required this.points,
    this.shown,
    this.plurals = const [],
  });

  factory ArenaReview.fromJson(Object? json) {
    final row = json as Map;
    return ArenaReview(
      prompt: row['prompt'] as String,
      answer: row['answer'] as String,
      choice: row['choice'] as String?,
      isCorrect: row['is_correct'] == true,
      points: _points(row['points'] ?? 0),
      shown: row['shown'] as String?,
      plurals: _plurals(row['plurals']),
    );
  }

  final String prompt;
  final String answer;
  final String? choice;
  final bool isCorrect;
  final int points;

  /// The meaning that was asked about in [ArenaGame.truefalse], where [answer]
  /// is the real one and [choice] is 'true' or 'false'.
  final String? shown;
  final List<ArenaPlural> plurals;
}

class ArenaTurn {
  const ArenaTurn({
    this.game = ArenaGame.quiz,
    this.language = 'en',
    this.letter,
    this.note,
    this.hint,
    required this.position,
    required this.total,
    required this.toMeaning,
    required this.prompt,
    required this.options,
    required this.removed,
    required this.shieldReady,
    required this.doubled,
    required this.remaining,
    required this.score,
    required this.usedSkills,
    required this.skills,
  });

  factory ArenaTurn.fromJson(Object? json) {
    if (json is! Map || json['options'] is! List) {
      throw const FormatException('Invalid arena question');
    }
    final options = (json['options'] as List).cast<String>();
    final game = ArenaGame.fromJson(json['game']);
    final complete = switch (game) {
      ArenaGame.scramble => options.isNotEmpty,
      ArenaGame.truefalse => options.length == 2 && json['note'] is String,
      _ => options.length == 4,
    };
    if (!complete) {
      throw const FormatException('Arena question is incomplete');
    }
    return ArenaTurn(
      game: game,
      language: json['language'] as String? ?? 'en',
      letter: json['letter'] as String?,
      note: json['note'] as String?,
      hint: json['hint'] as String?,
      position: shopInt(json['position'], 'position'),
      total: shopInt(json['total'], 'total'),
      toMeaning: json['direction'] == 'en_vi',
      prompt: json['prompt'] as String,
      options: List.unmodifiable(options),
      removed: {...((json['removed'] as List?) ?? const []).cast<int>()},
      shieldReady: json['shield_ready'] == true,
      doubled: json['doubled'] == true,
      remaining: Duration(
        milliseconds: shopInt(json['remaining_ms'], 'remaining_ms'),
      ),
      score: shopInt(json['score'], 'score'),
      usedSkills: {
        ...((json['used_skills'] as List?) ?? const []).cast<String>(),
      },
      skills: {
        for (final entry in ((json['skills'] as Map?) ?? const {}).entries)
          entry.key as String: shopInt(entry.value, 'skills'),
      },
    );
  }

  final ArenaGame game;

  /// The language of the match.
  final String language;

  /// What the next word of a chain starts with: e after é.
  final String? letter;

  /// Under the prompt: its meaning, or the one to judge in
  /// [ArenaGame.truefalse].
  final String? note;

  /// First half of a text answer, after the 50:50 skill.
  final String? hint;
  final int position;
  final int total;

  /// Asks for the meaning of a word instead of the word for a meaning.
  final bool toMeaning;
  final String prompt;
  final List<String> options;
  final Set<int> removed;
  final bool shieldReady;
  final bool doubled;
  final Duration remaining;
  final int score;
  final Set<String> usedSkills;
  final Map<String, int> skills;

  /// The word to read aloud, without the reading in brackets.
  String get spoken => prompt.replaceFirst(RegExp(r' \(.*\)$'), '');

  /// The words to pair, in the order of the answer.
  List<String> get words => prompt.split('|');

  bool canUse(String skill) =>
      game.offers(skill) &&
      (skills[skill] ?? 0) > 0 &&
      usedSkills.length < arenaMaxSkills &&
      !usedSkills.contains(skill);
}

/// Either a graded verdict, or the same turn again after a shield absorbed it.
class ArenaVerdict {
  const ArenaVerdict({
    this.retryTurn,
    this.isCorrect = false,
    this.choice,
    this.correctIndex,
    this.answer,
    this.meaning,
    this.plurals = const [],
    this.timedOut = false,
    this.points = 0,
    this.score = 0,
    this.finished = false,
  });

  factory ArenaVerdict.fromJson(Object? json) {
    if (json is! Map) throw const FormatException('Invalid arena verdict');
    if (json['retry'] == true) {
      return ArenaVerdict(retryTurn: ArenaTurn.fromJson(json['turn']));
    }
    return ArenaVerdict(
      isCorrect: json['is_correct'] == true,
      choice: json['choice'] as int?,
      correctIndex: json['answer'] == null
          ? shopInt(json['correct_index'], 'correct_index')
          : null,
      answer: json['answer'] as String?,
      meaning: json['meaning'] as String?,
      plurals: _plurals(json['plurals']),
      timedOut: json['is_correct'] != true &&
          (json['timed_out'] ?? json['choice'] == null) == true,
      points: _points(json['points']),
      score: shopInt(json['score'], 'score'),
      finished: json['finished'] == true,
    );
  }

  final ArenaTurn? retryTurn;
  final bool isCorrect;
  final int? choice;
  final int? correctIndex;

  /// The right text answer, for the games that use one.
  final String? answer;

  /// The real meaning, in [ArenaGame.truefalse].
  final String? meaning;

  /// What the question was about, for nouns with a plural.
  final List<ArenaPlural> plurals;
  final bool timedOut;
  final int points;
  final int score;
  final bool finished;
}

/// Where a match between friends is, for the player who asks.
enum ArenaPhase {
  /// The invitation has no answer yet.
  waiting,

  /// Accepted, but one of the two is not in the room.
  lobby,

  /// Both are there; the first question starts in a moment.
  countdown,
  question,

  /// This player has answered, the friend has not.
  answered,

  /// Between two questions.
  reveal,
  over,
}

/// A match between friends at one moment, as the server sees it.
class ArenaLive {
  const ArenaLive({
    required this.match,
    required this.phase,
    this.position,
    this.startsIn,
    this.expiresIn,
    this.turn,
    this.opponentScore = 0,
    this.opponentAnswered = false,
    this.opponentLastCorrect,
    this.opponentHere = true,
  });

  factory ArenaLive.fromJson(Object? json) {
    if (json is! Map) throw const FormatException('Invalid live match');
    final opponent = json['opponent'] as Map? ?? const {};
    Duration? time(String key) => json[key] == null
        ? null
        : Duration(milliseconds: shopInt(json[key], key));
    final phase = ArenaPhase.values.asNameMap()[json['phase']] ??
        (throw const FormatException('Unknown arena phase'));
    return ArenaLive(
      match: ArenaMatch.fromJson(json['match']),
      phase: phase,
      position: json['position'] as int?,
      startsIn: time('starts_in_ms'),
      expiresIn: time('expires_in_ms'),
      turn: phase == ArenaPhase.question
          ? ArenaTurn.fromJson(json['turn'])
          : null,
      opponentScore: shopInt(opponent['score'] ?? 0, 'opponent.score'),
      opponentAnswered: opponent['answered'] == true,
      opponentLastCorrect: opponent['last_correct'] as bool?,
      opponentHere: opponent['here'] == true,
    );
  }

  final ArenaMatch match;
  final ArenaPhase phase;

  /// The question that is on, or that comes next.
  final int? position;
  final Duration? startsIn;
  final Duration? expiresIn;
  final ArenaTurn? turn;
  final int opponentScore;
  final bool opponentAnswered;

  /// How the friend did on the question before this one.
  final bool? opponentLastCorrect;
  final bool opponentHere;
}

/// An invitation to show in the middle of the screen.
class ArenaInvite {
  const ArenaInvite({required this.match, required this.expiresIn});

  factory ArenaInvite.fromJson(Object? json) => ArenaInvite(
        match: ArenaMatch.fromJson((json as Map)['match']),
        expiresIn: Duration(
            milliseconds: shopInt(json['expires_in_ms'], 'expires_in_ms')),
      );

  final ArenaMatch match;
  final Duration expiresIn;
}
