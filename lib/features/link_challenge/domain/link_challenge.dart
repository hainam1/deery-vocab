import '../../../core/i18n/tr.dart';
import '../../solo_arena/domain/arena_models.dart';

Map<String, dynamic> _object(Object? value) {
  if (value is Map) return Map<String, dynamic>.from(value);
  throw const FormatException('Invalid challenge data');
}

class ChallengeQuestion {
  const ChallengeQuestion({
    required this.position,
    required this.prompt,
    required this.options,
  });

  factory ChallengeQuestion.fromJson(Object? value) {
    final json = _object(value);
    return ChallengeQuestion(
      position: json['position'] as int,
      prompt: json['prompt'] as String,
      options: List<String>.from(json['options'] as List),
    );
  }

  final int position;
  final String prompt;
  final List<String> options;
}

/// One player's game on a link.
class ChallengeAttempt {
  const ChallengeAttempt({
    required this.id,
    required this.score,
    required this.correct,
    required this.answered,
    required this.finished,
    required this.guestNumber,
    required this.isGuest,
  });

  factory ChallengeAttempt.fromJson(Object? value) {
    final json = _object(value);
    return ChallengeAttempt(
      id: json['id'] as String,
      score: json['score'] as int,
      correct: json['correct'] as int,
      answered: json['answered'] as int,
      finished: json['finished'] as bool,
      guestNumber: json['guest_number'] as int,
      isGuest: json['is_guest'] as bool,
    );
  }

  final String id;
  final int score;
  final int correct;
  final int answered;
  final bool finished;
  final int guestNumber;
  final bool isGuest;
}

/// A game that has begun. The questions come without their answers.
class ChallengeGame {
  const ChallengeGame({
    required this.attempt,
    required this.remaining,
    required this.questions,
  });

  factory ChallengeGame.fromJson(Object? value) {
    final json = _object(value);
    return ChallengeGame(
      attempt: ChallengeAttempt.fromJson(json),
      remaining: Duration(
        milliseconds: ((json['seconds_left'] as num) * 1000).round(),
      ),
      questions: [
        for (final question in json['questions'] as List)
          ChallengeQuestion.fromJson(question),
      ],
    );
  }

  final ChallengeAttempt attempt;
  final Duration remaining;
  final List<ChallengeQuestion> questions;
}

class ChallengeVerdict {
  const ChallengeVerdict({
    required this.attempt,
    required this.accepted,
    this.isCorrect = false,
    this.correctIndex,
    this.points = 0,
  });

  factory ChallengeVerdict.fromJson(Object? value) {
    final json = _object(value);
    return ChallengeVerdict(
      attempt: ChallengeAttempt.fromJson(json),
      accepted: json['accepted'] as bool,
      isCorrect: json['is_correct'] as bool? ?? false,
      correctIndex: json['correct_index'] as int?,
      points: json['points'] as int? ?? 0,
    );
  }

  final ChallengeAttempt attempt;

  /// False when the minute was over before the answer arrived.
  final bool accepted;
  final bool isCorrect;
  final int? correctIndex;
  final int points;
}

class ChallengePlayer {
  const ChallengePlayer({
    required this.name,
    required this.guestNumber,
    required this.score,
    required this.isHost,
    required this.isMe,
  });

  factory ChallengePlayer.fromJson(Object? value) {
    final json = _object(value);
    return ChallengePlayer(
      name: json['name'] as String?,
      guestNumber: json['guest_number'] as int,
      score: json['score'] as int,
      isHost: json['is_host'] as bool,
      isMe: json['is_me'] as bool,
    );
  }

  /// Null for a visitor without an account.
  final String? name;
  final int guestNumber;
  final int score;
  final bool isHost;
  final bool isMe;

  String get label => name ?? guestName(guestNumber);
}

class LinkChallenge {
  const LinkChallenge({
    required this.code,
    this.setup = const ArenaSetup(),
    required this.seconds,
    required this.questionCount,
    required this.expiresAt,
    required this.expired,
    required this.isHost,
    required this.hostId,
    required this.hostName,
    required this.hostLoadout,
    required this.hostScore,
    required this.players,
    required this.top,
    required this.rank,
    required this.attempt,
    this.gift,
  });

  factory LinkChallenge.fromJson(Object? value) {
    final json = _object(value);
    return LinkChallenge(
      code: json['code'] as String,
      setup: ArenaSetup(
        language: json['language'] as String? ?? 'en',
        level: ArenaLevel.fromJson(json['level']),
      ),
      seconds: json['seconds'] as int,
      questionCount: json['questions'] as int,
      expiresAt: DateTime.parse(json['expires_at'] as String),
      expired: json['expired'] as bool,
      isHost: json['is_host'] as bool,
      hostId: json['host_id'] as String?,
      hostName: json['host_name'] as String? ?? '',
      hostLoadout: Map<String, String>.from(json['host_loadout'] as Map),
      hostScore: json['host_score'] as int?,
      players: json['players'] as int,
      top: [
        for (final player in json['top'] as List)
          ChallengePlayer.fromJson(player),
      ],
      rank: json['rank'] as int? ?? 1,
      attempt: json['attempt'] == null
          ? null
          : ChallengeAttempt.fromJson(json['attempt']),
      gift: json['gift'] as String?,
    );
  }

  final String code;

  /// Chosen by its maker.
  final ArenaSetup setup;
  final int seconds;
  final int questionCount;
  final DateTime expiresAt;
  final bool expired;
  final bool isHost;

  /// Null while the viewer has no account.
  final String? hostId;
  final String hostName;
  final Map<String, String> hostLoadout;

  /// Null until the person who made the link has played.
  final int? hostScore;
  final int players;
  final List<ChallengePlayer> top;
  final int rank;
  final ChallengeAttempt? attempt;

  /// Item id of a welcome gift that arrived with this answer.
  final String? gift;
}

/// The route of a shared challenge. Kept short, as people see it in a chat.
String challengeRoute(String code) => '/c/$code';

const _guestAnimals = [
  'Gấu Trúc',
  'Cánh Cụt',
  'Sóc Nâu',
  'Cá Heo',
  'Đà Điểu',
  'Nhím Con',
  'Lười Ơi',
  'Cú Mèo',
  'Hươu Cao Cổ',
  'Bạch Tuộc',
  'Tê Giác',
  'Vẹt Xanh',
];

/// Visitors never type a name, so nothing rude can appear on a friend's link.
String guestName(int number) =>
    tr('{0} giấu tên', [tr(_guestAnimals[number % _guestAnimals.length])]);
