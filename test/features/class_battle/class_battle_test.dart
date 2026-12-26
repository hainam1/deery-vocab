import 'package:capy_vocab/features/class_battle/class_battle.dart';
import 'package:capy_vocab/features/class_battle/class_battle_card.dart';
import 'package:capy_vocab/features/class_battle/class_battle_screen.dart';
import 'package:capy_vocab/features/pet_shop/presentation/providers/shop_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const _look = {'pet': 'pet_capy', 'background': 'bg_meadow'};

Map<String, dynamic> _team(
  String name, {
  int? rank,
  int score = 0,
  bool champion = false,
}) =>
    {
      'id': name,
      'name': name,
      'school': 'THPT Lê Lợi',
      'score': score,
      'rank': rank,
      'members': 4,
      'champion': champion,
    };

Map<String, dynamic> _person(String id,
        {bool me = false, bool owner = false}) =>
    {
      'id': id,
      'name': 'Bạn $id',
      'avatar_url': null,
      'is_me': me,
      'is_owner': owner,
      'words': 12,
    };

ClassBattle _battle({
  bool inClass = true,
  int people = 3,
  bool champion = false,
  bool owner = true,
  String? code = 'ABC23456',
  List<Map<String, dynamic>> classes = const [],
  String? waitingFor,
}) =>
    ClassBattle.fromJson({
      'days_left': 3,
      'mine': inClass
          ? {
              ..._team('10A1',
                  rank: people >= 3 ? 2 : null, score: 120, champion: champion),
              'group_id': 'g1',
              'code': code ?? '',
              'is_owner': owner,
              'people': [
                _person('me', me: true, owner: owner),
                for (var i = 1; i < people; i++) _person('$i'),
              ],
            }
          : null,
      'classes': classes,
      'waiting_for': waitingFor,
      'board': [
        _team('11B', rank: 1, score: 200),
        if (inClass && people >= 3) _team('10A1', rank: 2, score: 120),
      ],
      'last_week': [_team('12C', rank: 1, score: 300)],
    });

class _FakeGateway implements ClassBattleGateway {
  _FakeGateway(this.state);

  ClassBattle state;
  final calls = <String>[];

  Future<ClassBattle> _answer(String call, ClassBattle next) async {
    calls.add(call);
    return state = next;
  }

  @override
  Future<ClassBattle> load() async => state;
  @override
  Future<ClassTeam> preview(String code) async {
    calls.add('preview $code');
    return ClassTeam.fromJson(_team('10A1'));
  }

  @override
  Future<ClassBattle> join(String code) =>
      _answer('join $code', _battle(inClass: false, waitingFor: '10A1'));
  @override
  Future<ClassBattle> create(String name, String school) =>
      _answer('create $name/$school', _battle(people: 1));
  @override
  Future<ClassBattle> enter(String groupId, {String? school}) =>
      _answer('enter $groupId/$school', _battle());
  @override
  Future<ClassBattle> leave() => _answer('leave', _battle(inClass: false));
  @override
  Future<ClassBattle> withdraw(String groupId) =>
      _answer('withdraw $groupId', _battle(inClass: false));
  @override
  Future<void> report(String classId) async => calls.add('report $classId');
}

Finder _key(String key) => find.byKey(Key(key));

Future<_FakeGateway> _open(
  WidgetTester tester,
  ClassBattle battle, {
  Size size = const Size(390, 3200),
  String? code,
}) async {
  final gateway = _FakeGateway(battle);
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      classBattleGatewayProvider.overrideWithValue(gateway),
      shopOwnerProvider.overrideWithValue('me'),
      petLoadoutProvider.overrideWithValue(_look),
    ],
    child: MaterialApp(home: ClassBattleScreen(code: code)),
  ));
  await tester.pumpAndSettle();
  return gateway;
}

void main() {
  testWidgets('manual entry requires a complete six or eight character code',
      (tester) async {
    final gateway = await _open(tester, _battle(inClass: false));
    await tester.enterText(_key('class-code'), 'ABC2345');
    await tester.pumpAndSettle();
    await tester.tap(_key('class-join'));
    await tester.pumpAndSettle();
    expect(gateway.calls, isEmpty);

    await tester.enterText(_key('class-code'), 'ABC23456');
    await tester.pumpAndSettle();
    await tester.tap(_key('class-join'));
    await tester.pumpAndSettle();
    expect(gateway.calls, ['preview ABC23456']);
  });

  testWidgets('a link only fills in the code; joining asks first',
      (tester) async {
    final gateway =
        await _open(tester, _battle(inClass: false), code: 'ABC234');
    expect(gateway.calls, isEmpty);
    await tester.tap(_key('class-join'));
    await tester.pumpAndSettle();
    expect(find.text('Vào lớp 10A1?'), findsOneWidget);
    await tester.tap(_key('confirm-cancel'));
    await tester.pumpAndSettle();
    expect(gateway.calls, ['preview ABC234']);
    await tester.tap(_key('class-join'));
    await tester.pumpAndSettle();
    await tester.tap(_key('confirm-ok'));
    await tester.pumpAndSettle();
    expect(gateway.calls.last, 'join ABC234');
    expect(_key('class-mine'), findsNothing);
    expect(find.text('Đang chờ chủ lớp 10A1 duyệt.'), findsOneWidget);
  });

  testWidgets('the link of another class works for somebody already racing',
      (tester) async {
    final gateway = await _open(tester, _battle(), code: 'XYZ23456');
    expect(_key('class-mine'), findsOneWidget);
    await tester.tap(_key('class-join'));
    await tester.pumpAndSettle();
    expect(gateway.calls, ['preview XYZ23456']);

    await tester.pumpWidget(const SizedBox());
    await _open(tester, _battle(), code: 'ABC23456');
    expect(_key('class-join'), findsNothing, reason: 'that is this class');
  });

  testWidgets('a new class is told how many people are missing',
      (tester) async {
    final gateway = await _open(tester, _battle(inClass: false));
    await tester.enterText(_key('class-name'), '10A1');
    await tester.enterText(_key('class-school'), ' THPT Lê Lợi ');
    await tester.pump();
    await tester.tap(_key('class-create'));
    await tester.pumpAndSettle();
    expect(gateway.calls, ['create 10A1/THPT Lê Lợi']);
    expect(
        find.text('Cần thêm 2 bạn nữa để lớp được xếp hạng.'), findsOneWidget);
  });

  testWidgets('a study class enters the race with the name of its school',
      (tester) async {
    Map<String, dynamic> room(String id,
            {bool owner = false, bool competing = false}) =>
        {
          'group_id': id,
          'name': 'Lớp $id',
          'is_owner': owner,
          'competing': competing,
          'school': null,
        };
    final gateway = await _open(
        tester,
        _battle(inClass: false, classes: [
          room('a', owner: true),
          room('b', competing: true),
          room('c'),
        ]));
    expect(_key('class-enter-c'), findsNothing,
        reason: 'only the owner decides');
    await tester.tap(_key('class-enter-a'));
    await tester.pumpAndSettle();
    expect(gateway.calls, isEmpty);
    await tester.enterText(_key('class-enter-school'), ' THPT Lê Lợi ');
    await tester.pump();
    await tester.tap(_key('class-enter-confirm'));
    await tester.pumpAndSettle();
    expect(gateway.calls, ['enter a/THPT Lê Lợi']);
    expect(_key('class-mine'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    final member = await _open(
        tester, _battle(classes: [room('g1'), room('b', competing: true)]));
    expect(_key('class-enter-g1'), findsNothing, reason: 'already racing');
    await tester.tap(_key('class-enter-b'));
    await tester.pumpAndSettle();
    expect(member.calls, ['enter b/null']);
  });

  testWidgets('only the owner manages the class or takes it out',
      (tester) async {
    final gateway = await _open(tester, _battle(code: null));
    expect(find.text('Lớp chưa có mã mời.'), findsOneWidget);
    expect(_key('class-invite'), findsNothing);
    expect(_key('class-manage'), findsOneWidget);
    await tester.tap(_key('class-withdraw'));
    await tester.pumpAndSettle();
    expect(gateway.calls, isEmpty);
    await tester.tap(_key('confirm-ok'));
    await tester.pumpAndSettle();
    expect(gateway.calls, ['withdraw g1']);

    await tester.pumpWidget(const SizedBox());
    await _open(tester, _battle(owner: false));
    expect(_key('class-manage'), findsNothing);
    expect(_key('class-withdraw'), findsNothing);
    expect(_key('class-invite'), findsOneWidget);
  });

  testWidgets('leaving asks first', (tester) async {
    final gateway = await _open(tester, _battle());
    await tester.tap(_key('class-leave'));
    await tester.pumpAndSettle();
    expect(gateway.calls, isEmpty);
    await tester.tap(_key('confirm-ok'));
    await tester.pumpAndSettle();
    expect(gateway.calls, ['leave']);
    expect(_key('class-code'), findsOneWidget);
  });

  testWidgets('the champion has a golden frame', (tester) async {
    await _open(tester, _battle());
    expect(_key('class-gold-frame'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await _open(tester, _battle(champion: true));
    expect(_key('class-gold-frame'), findsOneWidget);
  });

  testWidgets('fits narrow and wide screens', (tester) async {
    for (final width in [320.0, 390.0, 1440.0]) {
      for (final battle in [
        _battle(inClass: false),
        _battle(champion: true, people: 5),
      ]) {
        await tester.pumpWidget(const SizedBox());
        await _open(tester, battle, size: Size(width, 3200));
        if (battle.mine != null) {
          await tester.tap(_key('class-invite'));
          await tester.pumpAndSettle();
        }
        expect(tester.takeException(), isNull, reason: '$width');
      }
    }
  });

  testWidgets('the story picture takes the longest names', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Center(
        child: SizedBox(
          width: 360,
          height: 640,
          child: ClassBattleCard(
            loadout: _look,
            team: ClassTeam.fromJson({
              ..._team('Lớp Chuyên Anh Khóa 2027', rank: 12),
              'school': 'THPT Chuyên Khoa Học Xã Hội Và Nhân Văn',
              'code': 'ABC234',
            }),
          ),
        ),
      ),
    ));
    expect(tester.takeException(), isNull);
  });
}
