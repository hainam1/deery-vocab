import 'package:capy_vocab/features/library/application/library_device_storage_cleaner.dart';
import 'package:capy_vocab/features/library/domain/library_domain.dart';
import 'package:capy_vocab/features/library/presentation/providers/library_device_storage_provider.dart';
import 'package:capy_vocab/features/library/presentation/providers/library_provider.dart';
import 'package:capy_vocab/features/settings/presentation/widgets/photo_storage_tile.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  var cleanings = 0;
  setUp(() => cleanings = 0);

  Future<void> pump(WidgetTester tester, {required bool syncEnabled}) =>
      tester.pumpWidget(ProviderScope(
        overrides: [
          libraryStorageSummaryProvider.overrideWith(
            (ref) => Stream.value(const LibraryStorageSummary(
              activeCount: 5,
              trashCount: 0,
              localMediaBytes: 90 * 1024,
              localMediaCount: 3,
              cloudOnlyMediaCount: 2,
              missingMediaCount: 0,
            )),
          ),
          cleanDevicePhotosProvider.overrideWithValue(() async {
            cleanings++;
            return const LibraryDeviceStorageCleanup(
              removedPhotos: 2,
              freedBytes: 60 * 1024,
              keptPhotos: 1,
            );
          }),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: PhotoStorageTile(
              leading: const Icon(Icons.sd_storage_outlined),
              syncEnabled: syncEnabled,
            ),
          ),
        ),
      ));

  testWidgets('cleans only after confirmation and reports the result',
      (tester) async {
    await pump(tester, syncEnabled: true);
    await tester.pump();
    expect(
        find.text('3 ảnh, 90.0 KB. 2 ảnh khác tải khi mở xem'), findsOneWidget);

    await tester.tap(find.byKey(const Key('photo-storage-tile')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('photo-storage-cancel-button')));
    await tester.pumpAndSettle();
    expect(cleanings, 0);

    await tester.tap(find.byKey(const Key('photo-storage-tile')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('photo-storage-confirm-button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(cleanings, 1);
    expect(
      find.text('Đã giải phóng 60.0 KB từ 2 ảnh. Giữ lại 1 ảnh chưa đồng bộ.'),
      findsOneWidget,
    );
    await tester.pumpAndSettle(const Duration(seconds: 1));
  });

  testWidgets('without sync it only shows the space used', (tester) async {
    await pump(tester, syncEnabled: false);
    await tester.pump();
    await tester.tap(find.byKey(const Key('photo-storage-tile')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('photo-storage-confirm-button')), findsNothing);
  });
}
