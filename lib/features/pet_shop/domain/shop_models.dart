enum ShopCategory {
  pet('Thú cưng'),
  accessory('Phụ kiện'),
  companion('Bạn nhỏ'),
  background('Bối cảnh'),
  map('Bản đồ'),
  effect('Hiệu ứng'),
  skill('Kỹ năng');

  const ShopCategory(this.label);
  final String label;
}

enum ShopRarity {
  common('Phổ thông'),
  rare('Hiếm'),
  epic('Sử thi'),
  legendary('Huyền thoại');

  const ShopRarity(this.label);
  final String label;
}

class ShopItem {
  const ShopItem({
    required this.id,
    required this.name,
    required this.description,
    required this.price,
    required this.rarity,
    required this.category,
    required this.slot,
    required this.effect,
    required this.quantity,
    required this.maxQuantity,
    int? listPrice,
    this.isReward = false,
  }) : listPrice = listPrice ?? price;

  /// Returns null for a category or rarity this app version does not know, so a
  /// newer server catalog never breaks an older client.
  static ShopItem? tryParse(Map<String, dynamic> json) {
    final category =
        ShopCategory.values.where((v) => v.name == json['category']);
    final rarity = ShopRarity.values.where((v) => v.name == json['rarity']);
    if (category.isEmpty || rarity.isEmpty) return null;
    return ShopItem(
      id: _text(json['id'], 'id'),
      name: _text(json['name'], 'name'),
      description: '${json['description'] ?? ''}',
      price: shopInt(json['price'], 'price'),
      rarity: rarity.first,
      category: category.first,
      slot: json['slot'] as String?,
      effect: json['effect'] as String?,
      quantity: shopInt(json['quantity'], 'quantity'),
      maxQuantity: shopInt(json['max_quantity'], 'max_quantity'),
      listPrice: json['list_price'] == null
          ? null
          : shopInt(json['list_price'], 'list_price'),
      isReward: json['is_reward'] == true,
    );
  }

  final String id;
  final String name;
  final String description;

  /// What one costs right now, deals included.
  final int price;
  final int listPrice;

  /// Earned, never on sale: from a quest, or from [isClassPrize].
  final bool isReward;

  bool get isClassPrize => id == 'bg_champion';
  final ShopRarity rarity;
  final ShopCategory category;
  final String? slot;
  final String? effect;
  final int quantity;
  final int maxQuantity;

  bool get owned => quantity > 0;
  bool get canBuyMore => quantity < maxQuantity;
  bool get isConsumable => category == ShopCategory.skill;

  bool get onSale => price < listPrice;

  /// A full-bleed picture rather than something to wear.
  bool get isScenery =>
      category == ShopCategory.background || category == ShopCategory.map;

  /// The pet and scenery slots are never empty; anything else can be taken off.
  bool get removable =>
      slot != null && category != ShopCategory.pet && !isScenery;
}

class ShopState {
  const ShopState({
    required this.ownerId,
    required this.balance,
    required this.items,
    required this.loadout,
    this.dealsEndAt,
  });

  factory ShopState.fromJson(Object? json, {required String ownerId}) {
    if (json is! Map || json['user_id'] != ownerId || json['items'] is! List) {
      throw const FormatException('Invalid shop response');
    }
    return ShopState(
      ownerId: ownerId,
      balance: shopInt(json['balance'], 'balance'),
      loadout: loadoutFromJson(json['loadout']),
      dealsEndAt: DateTime.tryParse('${json['deals_end_at']}')?.toLocal(),
      items: List.unmodifiable([
        for (final row in json['items'] as List)
          if (ShopItem.tryParse(Map<String, dynamic>.from(row as Map))
              case final item?)
            item,
      ]),
    );
  }

  final String ownerId;
  final int balance;
  final List<ShopItem> items;

  /// Slot name to equipped item id.
  final Map<String, String> loadout;

  /// When today's deals change; null on a server without deals.
  final DateTime? dealsEndAt;

  bool isEquipped(ShopItem item) =>
      item.slot != null && loadout[item.slot] == item.id;

  Iterable<ShopItem> inCategory(ShopCategory category) =>
      items.where((item) => item.category == category);

  /// One shelf per tier, from the most common up; cheapest first on each, with
  /// journey gifts last because they cannot be bought.
  List<(ShopRarity, List<ShopItem>)> tiersOf(ShopCategory category,
      {String? slot}) {
    final found = inCategory(category)
        .where((item) => slot == null || item.slot == slot)
        .toList();
    return [
      for (final rarity in ShopRarity.values)
        if (found.where((item) => item.rarity == rarity).toList()
            case final shelf when shelf.isNotEmpty)
          (
            rarity,
            shelf
              ..sort((a, b) {
                if (a.isReward != b.isReward) return a.isReward ? 1 : -1;
                final byPrice = a.listPrice.compareTo(b.listPrice);
                return byPrice != 0 ? byPrice : a.id.compareTo(b.id);
              }),
          ),
    ];
  }
}

const defaultLoadout = {
  'pet': 'pet_capy',
  'background': 'bg_meadow',
  'map': 'map_forest',
};

Map<String, String> loadoutFromJson(Object? json) => Map.unmodifiable({
      ...defaultLoadout,
      if (json is Map)
        for (final entry in json.entries)
          if (entry.value is String) '${entry.key}': entry.value as String,
    });

class CoinEvent {
  const CoinEvent({
    required this.id,
    required this.amount,
    required this.balanceAfter,
    required this.description,
    required this.createdAt,
  });

  factory CoinEvent.fromJson(Map<String, dynamic> json) => CoinEvent(
        id: _text(json['id'], 'id'),
        amount: (json['amount'] as num).toInt(),
        balanceAfter: shopInt(json['balance_after'], 'balance_after'),
        description: _text(json['description'], 'description'),
        createdAt: DateTime.parse('${json['created_at']}').toLocal(),
      );

  final String id;
  final int amount;
  final int balanceAfter;
  final String description;
  final DateTime createdAt;
}

int shopInt(Object? value, String field) {
  if (value is num && value >= 0 && value == value.toInt()) {
    return value.toInt();
  }
  throw FormatException('$field must be a non-negative integer');
}

String _text(Object? value, String field) {
  if (value is String && value.trim().isNotEmpty) return value;
  throw FormatException('$field must be text');
}
