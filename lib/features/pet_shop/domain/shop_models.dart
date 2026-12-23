enum ShopCategory {
  pet('Thú cưng'),
  accessory('Phụ kiện'),
  background('Bối cảnh'),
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
  });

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
    );
  }

  final String id;
  final String name;
  final String description;
  final int price;
  final ShopRarity rarity;
  final ShopCategory category;
  final String? slot;
  final String? effect;
  final int quantity;
  final int maxQuantity;

  bool get owned => quantity > 0;
  bool get canBuyMore => quantity < maxQuantity;
  bool get isConsumable => category == ShopCategory.skill;

  /// A pet or background slot is never empty; accessories can be taken off.
  bool get removable => category == ShopCategory.accessory;
}

class ShopState {
  const ShopState({
    required this.ownerId,
    required this.balance,
    required this.items,
    required this.loadout,
  });

  factory ShopState.fromJson(Object? json, {required String ownerId}) {
    if (json is! Map || json['user_id'] != ownerId || json['items'] is! List) {
      throw const FormatException('Invalid shop response');
    }
    return ShopState(
      ownerId: ownerId,
      balance: shopInt(json['balance'], 'balance'),
      loadout: loadoutFromJson(json['loadout']),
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

  bool isEquipped(ShopItem item) =>
      item.slot != null && loadout[item.slot] == item.id;

  Iterable<ShopItem> inCategory(ShopCategory category) =>
      items.where((item) => item.category == category);
}

const defaultLoadout = {'pet': 'pet_capy', 'background': 'bg_meadow'};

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
