import '../../pet_shop/domain/shop_models.dart';

/// A picture for the profile, earned with a quest and never sold.
class QuestAvatar {
  const QuestAvatar({
    required this.id,
    required this.name,
    required this.description,
    required this.rarity,
  });

  /// Returns null for a rarity this app version does not know.
  static QuestAvatar? tryParse(Object? json) {
    if (json is! Map) return null;
    final rarity = ShopRarity.values.where((v) => v.name == json['rarity']);
    if (rarity.isEmpty) return null;
    return QuestAvatar(
      id: '${json['id']}',
      name: '${json['name']}',
      description: '${json['description'] ?? ''}',
      rarity: rarity.first,
    );
  }

  final String id;
  final String name;
  final String description;
  final ShopRarity rarity;
}

enum QuestBoardKind { daily, weekly, journey, achievement, collection }

class Quest {
  const Quest({
    required this.id,
    required this.board,
    required this.chapter,
    required this.metric,
    required this.title,
    required this.detail,
    required this.goal,
    required this.progress,
    required this.coins,
    required this.period,
    required this.unlocked,
    required this.claimed,
    this.reward,
    this.avatar,
    this.difficulty = 1,
    this.items = const [],
  });

  /// Returns null for a board this app version does not know.
  static Quest? tryParse(Map<String, dynamic> json) {
    final board =
        QuestBoardKind.values.where((kind) => kind.name == json['board']);
    if (board.isEmpty) return null;
    final goal = shopInt(json['goal'], 'goal');
    return Quest(
      id: '${json['id']}',
      board: board.first,
      chapter:
          json['chapter'] == null ? 0 : shopInt(json['chapter'], 'chapter'),
      metric: '${json['metric']}',
      title: '${json['title']}',
      detail: '${json['detail']}',
      goal: goal,
      progress: shopInt(json['progress'], 'progress').clamp(0, goal),
      coins: shopInt(json['coins'], 'coins'),
      period: '${json['period']}',
      unlocked: json['unlocked'] == true,
      claimed: json['claimed'] == true,
      reward: _item(json['reward']),
      avatar: QuestAvatar.tryParse(json['avatar']),
      // Missing on a server from before the longer journey.
      difficulty: json['difficulty'] == null
          ? 1
          : shopInt(json['difficulty'], 'difficulty').clamp(1, 4),
      items: List.unmodifiable([
        if (json['items'] case final List pieces)
          for (final piece in pieces)
            if (_item(piece) case final item?) item,
      ]),
    );
  }

  static ShopItem? _item(Object? json) =>
      json is Map ? ShopItem.tryParse(Map<String, dynamic>.from(json)) : null;

  final String id;
  final QuestBoardKind board;
  final int chapter;
  final String metric;
  final String title;
  final String detail;
  final int goal;
  final int progress;
  final int coins;

  /// Echoed back on a claim, so a reward never lands in the next day.
  final String period;
  final bool unlocked;
  final bool claimed;
  final ShopItem? reward;
  final QuestAvatar? avatar;

  /// From 1 (easy) to 4 (very hard).
  final int difficulty;

  /// The pieces of a collection.
  final List<ShopItem> items;

  /// Filled by claiming the other quests of its group.
  bool get isChest => metric == 'claimed';

  /// Brings friends in; shown above everything else until claimed.
  bool get isInvite => metric == 'friends' || metric == 'messages';
  bool get ready => unlocked && !claimed && progress >= goal;

  /// Where this quest is played; a chest has no place of its own.
  String? get route => switch (metric) {
        'claimed' => null,
        'scans' || 'scan_words' => '/scan',
        'friends' || 'messages' => '/friends',
        'items_owned' || 'pets_owned' || 'set_owned' => '/pet-shop',
        _ when metric.startsWith('arena_') => '/solo-arena',
        _ => '/home',
      };
}

class QuestBoard {
  const QuestBoard({
    required this.ownerId,
    required this.quests,
    required this.dayEndsAt,
    required this.weekEndsAt,
    this.coinRate = 100,
  });

  factory QuestBoard.fromJson(Object? json, {required String ownerId}) {
    if (json is! Map || json['user_id'] != ownerId || json['quests'] is! List) {
      throw const FormatException('Invalid quest response');
    }
    return QuestBoard(
      ownerId: ownerId,
      dayEndsAt: DateTime.parse('${json['day_ends_at']}'),
      weekEndsAt: DateTime.parse('${json['week_ends_at']}'),
      coinRate: json['extra'] is Map
          ? shopInt((json['extra'] as Map)['rate'], 'rate')
          : 100,
      quests: List.unmodifiable([
        for (final row in json['quests'] as List)
          if (Quest.tryParse(Map<String, dynamic>.from(row as Map))
              case final quest?)
            quest,
      ]),
    );
  }

  final String ownerId;
  final List<Quest> quests;
  final DateTime dayEndsAt;
  final DateTime weekEndsAt;

  /// Percent of the coins that daily and weekly quests pay for now. It drops
  /// after many extra coins in one week; the amounts shown already include it.
  final int coinRate;

  Iterable<Quest> on(QuestBoardKind board) =>
      quests.where((quest) => quest.board == board);

  Quest? chestOf(QuestBoardKind board) =>
      on(board).where((quest) => quest.isChest).firstOrNull;

  int ready([QuestBoardKind? board]) => quests
      .where((quest) => quest.ready && (board == null || quest.board == board))
      .length;

  /// The invite quests still to be claimed, in the order of the server.
  Iterable<Quest> get invites =>
      quests.where((quest) => quest.isInvite && !quest.claimed);

  /// The chapter being played: the first one whose gift is still waiting.
  int get currentChapter {
    final gifts =
        on(QuestBoardKind.journey).where((quest) => quest.isChest).toList();
    if (gifts.isEmpty) return 0;
    return gifts
        .firstWhere((gift) => !gift.claimed, orElse: () => gifts.last)
        .chapter;
  }
}
