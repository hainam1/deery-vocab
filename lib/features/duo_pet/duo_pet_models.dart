import '../pet_shop/domain/shop_models.dart' show ShopRarity;

/// The five looks of a shared pet, by days both friends studied.
enum DuoStage {
  egg('Trứng', 0),
  baby('Sơ sinh', 3),
  kid('Nhí', 7),
  teen('Choai choai', 14),
  grown('Trưởng thành', 30);

  const DuoStage(this.label, this.days);

  final String label;
  final int days;

  static DuoStage at(int days) =>
      values.lastWhere((stage) => days >= stage.days);

  DuoStage? get next => this == grown ? null : values[index + 1];
}

Map<String, dynamic> _object(Object? value) {
  if (value is Map) return Map<String, dynamic>.from(value);
  throw const FormatException('Invalid duo pet data');
}

class DuoMember {
  const DuoMember({
    required this.id,
    required this.name,
    required this.avatarUrl,
    required this.studiedToday,
  });

  factory DuoMember.fromJson(Object? value) {
    final json = _object(value);
    return DuoMember(
      id: json['id'] as String,
      name: json['name'] as String,
      avatarUrl: json['avatar_url'] as String?,
      studiedToday: json['studied_today'] as bool,
    );
  }

  final String id;
  final String name;
  final String? avatarUrl;
  final bool studiedToday;
}

/// What is known about the gold of a hatched pet. [chance] is in percent and
/// [laidToday] is null until both studied.
typedef DuoGold = ({int coins, int chance, int waiting, bool? laidToday});

typedef DuoReward = ({int days, int coins, bool claimed});

class DuoPet {
  const DuoPet({
    required this.id,
    required this.petId,
    required this.rarity,
    required this.species,
    required this.odds,
    required this.hitByMe,
    required this.hitByPartner,
    required this.gold,
    required this.name,
    required this.invitedByMe,
    required this.me,
    required this.partner,
    required this.days,
    required this.sulking,
    required this.rewards,
  });

  factory DuoPet.fromJson(Object? value) {
    final json = _object(value);
    return DuoPet(
      id: json['id'] as String,
      petId: json['pet_id'] as String?,
      rarity: switch (json['rarity']) {
        final String rarity => ShopRarity.values.byName(rarity),
        _ => null,
      },
      species: json['species'] as String?,
      odds: {
        for (final odds in json['odds'] as List)
          ShopRarity.values.byName(_object(odds)['rarity'] as String):
              _object(odds)['percent'] as int,
      },
      hitByMe: json['hit_by_me'] as bool,
      hitByPartner: json['hit_by_partner'] as bool,
      gold: json['gold'] == null
          ? null
          : (
              coins: _object(json['gold'])['coins'] as int,
              chance: _object(json['gold'])['chance'] as int,
              waiting: _object(json['gold'])['waiting'] as int,
              laidToday: _object(json['gold'])['laid_today'] as bool?,
            ),
      name: json['name'] as String,
      invitedByMe: json['invited_by_me'] as bool,
      me: DuoMember.fromJson(json['me']),
      partner: DuoMember.fromJson(json['partner']),
      days: json['days'] as int,
      sulking: json['sulking'] as bool,
      rewards: [
        for (final reward in json['rewards'] as List)
          (
            days: _object(reward)['days'] as int,
            coins: _object(reward)['coins'] as int,
            claimed: _object(reward)['claimed'] as bool,
          ),
      ],
    );
  }

  final String id;

  /// Null while it is still an egg, like [rarity], [species] and [gold].
  final String? petId;
  final ShopRarity? rarity;
  final String? species;
  final DuoGold? gold;

  /// Percent chance of each rarity inside an egg.
  final Map<ShopRarity, int> odds;
  final bool hitByMe;
  final bool hitByPartner;
  final String name;
  final bool invitedByMe;
  final DuoMember me;
  final DuoMember partner;

  /// Days on which both finished a lesson.
  final int days;
  final bool sulking;
  final List<DuoReward> rewards;

  DuoStage get stage => petId == null ? DuoStage.egg : DuoStage.at(days);

  /// Old enough to open, waiting for both to hit it.
  bool get eggReady => petId == null && days >= DuoStage.baby.days;
}

class DuoState {
  const DuoState({required this.duo, required this.invites});

  factory DuoState.fromJson(Object? value) {
    final json = _object(value);
    return DuoState(
      duo: json['duo'] == null ? null : DuoPet.fromJson(json['duo']),
      invites: [
        for (final invite in json['invites'] as List) DuoPet.fromJson(invite),
      ],
    );
  }

  final DuoPet? duo;
  final List<DuoPet> invites;
}
