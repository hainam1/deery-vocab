import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/services/supabase_service.dart';
import '../pet_shop/presentation/providers/shop_provider.dart';

/// Classmates needed before a class is ranked.
const classMinimumMembers = 3;

Map<String, dynamic> _object(Object? value) {
  if (value is Map) return Map<String, dynamic>.from(value);
  throw const FormatException('Invalid class data');
}

class Classmate {
  const Classmate({
    required this.id,
    required this.name,
    required this.avatarUrl,
    required this.isMe,
    required this.isOwner,
    required this.words,
  });

  factory Classmate.fromJson(Object? value) {
    final json = _object(value);
    return Classmate(
      id: json['id'] as String,
      name: json['name'] as String,
      avatarUrl: json['avatar_url'] as String?,
      isMe: json['is_me'] as bool,
      isOwner: json['is_owner'] as bool,
      words: json['words'] as int,
    );
  }

  final String id;
  final String name;
  final String? avatarUrl;
  final bool isMe;
  final bool isOwner;

  /// Counted words of this week, thirty a day at most.
  final int words;
}

class ClassTeam {
  const ClassTeam({
    required this.id,
    required this.name,
    required this.school,
    required this.score,
    required this.rank,
    required this.members,
    required this.champion,
    this.groupId,
    this.code,
    this.isOwner = false,
    this.people = const [],
  });

  factory ClassTeam.fromJson(Object? value) {
    final json = _object(value);
    return ClassTeam(
      id: json['id'] as String,
      name: json['name'] as String,
      school: json['school'] as String,
      score: json['score'] as int,
      rank: json['rank'] as int?,
      members: json['members'] as int? ?? 0,
      champion: json['champion'] as bool,
      groupId: json['group_id'] as String?,
      code: switch (json['code']) {
        final String c when c != '' => c,
        _ => null
      },
      isOwner: json['is_owner'] as bool? ?? false,
      people: [
        for (final person in json['people'] as List? ?? const [])
          Classmate.fromJson(person),
      ],
    );
  }

  final String id;
  final String name;
  final String school;
  final int score;

  /// Null while there are too few members or nobody has studied yet.
  final int? rank;
  final int members;

  /// Won last week, so it carries the golden frame this week.
  final bool champion;

  /// Known only to members.
  /// The study class behind it; only told for the class of the player.
  final String? groupId;

  /// The invite code of the study class, unless it has none right now.
  final String? code;
  final bool isOwner;
  final List<Classmate> people;
}

/// A study class of the player, which may or may not take part.
class RaceableClass {
  const RaceableClass({
    required this.groupId,
    required this.name,
    required this.isOwner,
    required this.competing,
    this.school,
  });

  factory RaceableClass.fromJson(Object? value) {
    final json = _object(value);
    return RaceableClass(
      groupId: json['group_id'] as String,
      name: json['name'] as String,
      isOwner: json['is_owner'] as bool,
      competing: json['competing'] as bool,
      school: json['school'] as String?,
    );
  }

  final String groupId;
  final String name;
  final bool isOwner;
  final bool competing;
  final String? school;
}

class ClassBattle {
  const ClassBattle({
    required this.daysLeft,
    required this.mine,
    this.classes = const [],
    this.waitingFor,
    required this.board,
    required this.lastWeek,
  });

  factory ClassBattle.fromJson(Object? value) {
    final json = _object(value);
    List<ClassTeam> teams(String key) => [
          for (final team in json[key] as List) ClassTeam.fromJson(team),
        ];
    return ClassBattle(
      daysLeft: json['days_left'] as int,
      mine: json['mine'] == null ? null : ClassTeam.fromJson(json['mine']),
      classes: [
        for (final item in json['classes'] as List? ?? const [])
          RaceableClass.fromJson(item),
      ],
      waitingFor: json['waiting_for'] as String?,
      board: teams('board'),
      lastWeek: teams('last_week'),
    );
  }

  final int daysLeft;
  final ClassTeam? mine;
  final List<RaceableClass> classes;

  /// The class whose owner has not answered yet.
  final String? waitingFor;
  final List<ClassTeam> board;
  final List<ClassTeam> lastWeek;
}

abstract interface class ClassBattleGateway {
  Future<ClassBattle> load();
  Future<ClassTeam> preview(String code);
  Future<ClassBattle> join(String code);
  Future<ClassBattle> create(String name, String school);

  /// Races for a study class. Its owner names the [school] to let it take part.
  Future<ClassBattle> enter(String groupId, {String? school});
  Future<ClassBattle> leave();

  /// Takes the whole class out of the race.
  Future<ClassBattle> withdraw(String groupId);
  Future<void> report(String classId);
}

class SupabaseClassBattleGateway implements ClassBattleGateway {
  SupabaseClassBattleGateway({SupabaseClient? client})
      : _client = client ?? SupabaseService.client;

  final SupabaseClient _client;

  Future<ClassBattle> _call(String name,
          [Map<String, dynamic>? params]) async =>
      ClassBattle.fromJson(await _client.rpc(name, params: params));

  @override
  Future<ClassBattle> load() => _call('get_class_battle');

  @override
  Future<ClassTeam> preview(String code) async => ClassTeam.fromJson(
        await _client.rpc('preview_class_team', params: {'p_code': code}),
      );

  @override
  Future<ClassBattle> join(String code) =>
      _call('join_class_team', {'p_code': code});

  @override
  Future<ClassBattle> create(String name, String school) =>
      _call('create_class_team', {'p_name': name, 'p_school': school});

  @override
  Future<ClassBattle> enter(String groupId, {String? school}) =>
      _call('enter_class_battle', {'p_group_id': groupId, 'p_school': school});

  @override
  Future<ClassBattle> leave() => _call('leave_class_team', {'p_user_id': null});

  @override
  Future<ClassBattle> withdraw(String groupId) =>
      _call('withdraw_class_battle', {'p_group_id': groupId});

  @override
  Future<void> report(String classId) =>
      _client.rpc('report_class_team', params: {'p_class_id': classId});
}

final classBattleGatewayProvider =
    Provider<ClassBattleGateway>((_) => SupabaseClassBattleGateway());

final classBattleProvider =
    AsyncNotifierProvider.autoDispose<ClassBattleController, ClassBattle>(
        ClassBattleController.new);

class ClassBattleController extends AutoDisposeAsyncNotifier<ClassBattle> {
  ClassBattleGateway get _gateway => ref.read(classBattleGatewayProvider);

  @override
  Future<ClassBattle> build() async {
    if (ref.watch(shopOwnerProvider) == null) {
      throw StateError('Authentication required');
    }
    final battle = await ref.watch(classBattleGatewayProvider).load();
    // Looking may just have paid a prize of last week.
    if (battle.mine?.champion ?? false) {
      unawaited(ref.read(shopProvider.notifier).refresh());
    }
    return battle;
  }

  Future<void> _apply(Future<ClassBattle> change) async =>
      state = AsyncData(await change);

  Future<ClassTeam> preview(String code) => _gateway.preview(code);

  Future<void> join(String code) => _apply(_gateway.join(code));

  Future<void> create(String name, String school) =>
      _apply(_gateway.create(name, school));

  Future<void> leave() => _apply(_gateway.leave());

  Future<void> enter(RaceableClass item, {String? school}) =>
      _apply(_gateway.enter(item.groupId, school: school));

  Future<void> withdraw(ClassTeam team) =>
      _apply(_gateway.withdraw(team.groupId!));

  Future<void> report(ClassTeam team) => _gateway.report(team.id);
}
