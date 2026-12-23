import '../../pet_shop/domain/shop_models.dart' show loadoutFromJson, shopInt;
import '../../../core/i18n/tr.dart';

const arenaMaxBet = 200;
const arenaBetStep = 10;
const arenaTurnSeconds = 15;
const arenaMaxSkills = 2;

/// Icons and order of the quick bar; prices and stock come from the server.
const arenaSkillNames = {
  'fifty': '50:50',
  'time': '+10 giây',
  'shield': 'Khiên',
  'double': 'Nhân đôi',
};

enum ArenaStatus {
  waiting('waiting'),
  inProgress('in_progress'),
  completed('completed'),
  cancelled('cancelled');

  const ArenaStatus(this.wire);
  final String wire;
}

enum ArenaOutcome { win, loss, draw }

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
  }) : _opponentName = opponentName;

  factory ArenaMatch.fromJson(Object? json) {
    if (json is! Map) throw const FormatException('Invalid arena match');
    final opponent = json['opponent'];
    final outcome = json['outcome'];
    return ArenaMatch(
      id: json['id'] as String,
      isPractice: json['mode'] == 'practice',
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
    );
  }

  final String id;
  final bool isPractice;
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

class ArenaReview {
  const ArenaReview({
    required this.prompt,
    required this.answer,
    required this.choice,
    required this.isCorrect,
    required this.points,
  });

  factory ArenaReview.fromJson(Object? json) {
    final row = json as Map;
    return ArenaReview(
      prompt: row['prompt'] as String,
      answer: row['answer'] as String,
      choice: row['choice'] as String?,
      isCorrect: row['is_correct'] == true,
      points: shopInt(row['points'] ?? 0, 'points'),
    );
  }

  final String prompt;
  final String answer;
  final String? choice;
  final bool isCorrect;
  final int points;
}

class ArenaTurn {
  const ArenaTurn({
    required this.position,
    required this.total,
    required this.toVietnamese,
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
    if (options.length != 4) {
      throw const FormatException('Arena question needs four options');
    }
    return ArenaTurn(
      position: shopInt(json['position'], 'position'),
      total: shopInt(json['total'], 'total'),
      toVietnamese: json['direction'] == 'en_vi',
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

  final int position;
  final int total;
  final bool toVietnamese;
  final String prompt;
  final List<String> options;
  final Set<int> removed;
  final bool shieldReady;
  final bool doubled;
  final Duration remaining;
  final int score;
  final Set<String> usedSkills;
  final Map<String, int> skills;

  bool canUse(String skill) =>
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
      correctIndex: shopInt(json['correct_index'], 'correct_index'),
      points: shopInt(json['points'], 'points'),
      score: shopInt(json['score'], 'score'),
      finished: json['finished'] == true,
    );
  }

  final ArenaTurn? retryTurn;
  final bool isCorrect;
  final int? choice;
  final int? correctIndex;
  final int points;
  final int score;
  final bool finished;
}
