import 'dart:convert';
import 'dart:typed_data';

import 'package:capy_vocab/features/ai_scan/data/services/scan_image_compressor.dart';
import 'package:capy_vocab/features/ai_scan/data/services/scan_image_picker.dart';
import 'package:capy_vocab/features/ai_scan/presentation/providers/scan_provider.dart';
import 'package:capy_vocab/features/daily_hunt/daily_hunt.dart';
import 'package:capy_vocab/features/daily_hunt/daily_hunt_screen.dart';
import 'package:capy_vocab/features/pet_shop/presentation/providers/shop_provider.dart';
import 'package:capy_vocab/shared/widgets/sticker_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

final _png = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==');

Map<String, dynamic> _post(
  String id,
  String name, {
  Map<String, int> reactions = const {},
  String? mine,
}) =>
    {
      'id': id,
      'name': name,
      'avatar_url': null,
      'object_path': '$id/photo.webp',
      'word': 'red cup',
      'meaning': 'cái cốc đỏ',
      'reactions': reactions,
      'my_reaction': mine,
    };

HuntDay _hunt({
  bool today = true,
  Map<String, dynamic>? mine,
  List<Object> posts = const [],
  int friends = 2,
}) =>
    HuntDay.fromJson({
      'is_today': today,
      'prompt': 'thứ gì đó màu đỏ',
      'prompt_en': 'something red',
      'mine': mine,
      'friends_posted': friends,
      'posts': posts,
      'old_files': <String>[],
    });

class _FakeGateway implements DailyHuntGateway {
  _FakeGateway(this.today);

  HuntDay today;
  final calls = <String>[];

  @override
  Future<HuntDay> load({required bool yesterday}) async =>
      yesterday ? _hunt(today: false) : today;

  @override
  Future<HuntDay> post(Uint8List photo, String word, String? meaning) async {
    calls.add('post $word $meaning');
    return today = _hunt(
      mine: _post('me', 'Linh'),
      posts: [
        _post('minh', 'Minh', reactions: {'love': 2})
      ],
    );
  }

  @override
  Future<HuntDay> withdraw(HuntPost post) async {
    calls.add('withdraw ${post.id}');
    return today = _hunt();
  }

  @override
  Future<HuntPost> react(String postId, HuntSticker? sticker) async {
    calls.add('react $postId ${sticker?.name}');
    return HuntPost.fromJson(_post(postId, 'Minh',
        reactions: {if (sticker != null) sticker.name: 1},
        mine: sticker?.name));
  }

  @override
  Future<void> report(String postId) async {
    calls.add('report $postId');
    today = _hunt(mine: _post('me', 'Linh'));
  }

  @override
  Future<Uint8List> photo(String objectPath) async => _png;
}

class _Camera implements ScanImagePicker {
  @override
  Future<PickedScanImage?> pick(ScanImageSource source) async =>
      PickedScanImage(bytes: _png, name: 'photo.png');
}

class _Same implements ScanImageCompressor {
  @override
  Future<Uint8List> compress(Uint8List sourceBytes) async => sourceBytes;
}

Finder _key(String key) => find.byKey(Key(key));

Future<_FakeGateway> _open(
  WidgetTester tester,
  HuntDay day, {
  Size size = const Size(390, 2600),
}) async {
  final gateway = _FakeGateway(day);
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      dailyHuntGatewayProvider.overrideWithValue(gateway),
      shopOwnerProvider.overrideWithValue('me'),
      scanImagePickerProvider.overrideWithValue(_Camera()),
      scanImageCompressorProvider.overrideWithValue(_Same()),
    ],
    child: const MaterialApp(home: DailyHuntScreen()),
  ));
  await tester.pumpAndSettle();
  return gateway;
}

void main() {
  testWidgets('friends stay locked until the own photo is posted',
      (tester) async {
    final gateway = await _open(tester, _hunt());
    expect(find.textContaining('2 bạn đã đăng'), findsOneWidget);
    expect(_key('hunt-post-minh'), findsNothing);

    await tester.tap(_key('hunt-camera'));
    await tester.pumpAndSettle();
    expect(gateway.calls, isEmpty, reason: 'taking a photo posts nothing');
    expect(tester.widget<StickerButton>(_key('hunt-post')).onPressed, isNull);

    await tester.enterText(_key('hunt-word'), ' red cup ');
    await tester.pump();
    await tester.tap(_key('hunt-post'));
    await tester.pumpAndSettle();
    expect(gateway.calls, ['post red cup null']);
    expect(_key('hunt-post-minh'), findsOneWidget);
    await tester.pump(const Duration(seconds: 10));
  });

  testWidgets('a photo can be put down without posting', (tester) async {
    final gateway = await _open(tester, _hunt());
    await tester.tap(_key('hunt-camera'));
    await tester.pumpAndSettle();
    await tester.tap(_key('hunt-discard'));
    await tester.pumpAndSettle();
    expect(gateway.calls, isEmpty);
    expect(_key('hunt-camera'), findsOneWidget);
  });

  testWidgets('a sticker is put on and taken off', (tester) async {
    final gateway = await _open(tester,
        _hunt(mine: _post('me', 'Linh'), posts: [_post('minh', 'Minh')]));
    await tester.tap(_key('hunt-sticker-minh-wow'));
    await tester.pumpAndSettle();
    expect(find.text('😮 1'), findsOneWidget);
    await tester.tap(_key('hunt-sticker-minh-wow'));
    await tester.pumpAndSettle();
    expect(gateway.calls, ['react minh wow', 'react minh null']);
  });

  testWidgets('removing and reporting ask first', (tester) async {
    final gateway = await _open(tester,
        _hunt(mine: _post('me', 'Linh'), posts: [_post('minh', 'Minh')]));
    await tester.tap(_key('hunt-report-minh'));
    await tester.pumpAndSettle();
    await tester.tap(_key('confirm-cancel'));
    await tester.pumpAndSettle();
    expect(gateway.calls, isEmpty);
    await tester.tap(_key('hunt-report-minh'));
    await tester.pumpAndSettle();
    await tester.tap(_key('confirm-ok'));
    await tester.pumpAndSettle();
    expect(_key('hunt-post-minh'), findsNothing);
    await tester.tap(_key('hunt-withdraw-me'));
    await tester.pumpAndSettle();
    await tester.tap(_key('confirm-ok'));
    await tester.pumpAndSettle();
    expect(gateway.calls, ['report minh', 'withdraw me']);
    expect(_key('hunt-camera'), findsOneWidget);
  });

  testWidgets('yesterday cannot be posted any more', (tester) async {
    await _open(tester, _hunt());
    await tester.tap(_key('hunt-yesterday'));
    await tester.pumpAndSettle();
    expect(_key('hunt-camera'), findsNothing);
    expect(find.textContaining('Hôm qua bạn chưa đăng'), findsOneWidget);
  });

  testWidgets('fits narrow and wide screens', (tester) async {
    for (final width in [320.0, 390.0, 1440.0]) {
      await tester.pumpWidget(const SizedBox());
      await _open(
        tester,
        _hunt(mine: _post('me', 'Linh', reactions: {'love': 12}), posts: [
          _post('minh', 'Minh Nguyễn Trần Tên Rất Là Dài',
              reactions: {'love': 12, 'laugh': 30, 'wow': 4, 'cool': 100})
        ]),
        size: Size(width, 2600),
      );
      expect(tester.takeException(), isNull, reason: '$width');
    }
  });
}
