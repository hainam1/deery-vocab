import 'dart:async';

import 'package:capy_vocab/core/services/gemini_vision_service.dart';
import 'package:capy_vocab/features/ai_scan/data/datasources/scan_result_local_datasource.dart';
import 'package:capy_vocab/features/ai_scan/presentation/providers/scan_provider.dart';
import 'package:capy_vocab/features/ai_scan/presentation/providers/scan_quota_provider.dart';
import 'package:capy_vocab/features/ai_scan/presentation/widgets/scan_quota_label.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeScan extends StateNotifier<AsyncValue<ScanResultRecord?>>
    implements ScanNotifier {
  _FakeScan() : super(const AsyncData(null));

  Future<void> fail() async {
    state = const AsyncLoading();
    await Future<void>.delayed(Duration.zero);
    state = const AsyncError(GeminiQuotaException('x'), StackTrace.empty);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('only a complete answer is a quota', () {
    expect(ScanQuota.tryParse({'limit': 10, 'remaining': 12})?.remaining, 10);
    expect(ScanQuota.tryParse({'limit': 0, 'remaining': 0}), isNull);
    expect(ScanQuota.tryParse({'limit': 10}), isNull);
    expect(ScanQuota.tryParse(null), isNull);
  });

  testWidgets('shows the turns left and asks again after each scan',
      (tester) async {
    final scan = _FakeScan();
    var remaining = 1;
    await tester.pumpWidget(ProviderScope(
      overrides: [
        scanProvider.overrideWith((ref) => scan),
        loadScanQuotaProvider.overrideWithValue(
            () async => {'limit': 10, 'remaining': remaining}),
      ],
      child: const MaterialApp(home: Scaffold(body: ScanQuotaLabel())),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Còn 1/10 lượt quét hôm nay'), findsOneWidget);

    remaining = 0;
    unawaited(scan.fail());
    await tester.pumpAndSettle();
    expect(
        find.text('Bạn đã dùng hết 10 lượt quét hôm nay. Mai quét tiếp nhé!'),
        findsOneWidget);
  });

  testWidgets('says nothing when the server cannot tell', (tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: [
        scanProvider.overrideWith((ref) => _FakeScan()),
        loadScanQuotaProvider
            .overrideWithValue(() async => throw StateError('offline')),
      ],
      child: const MaterialApp(home: Scaffold(body: ScanQuotaLabel())),
    ));
    await tester.pumpAndSettle();
    expect(find.byType(Text), findsNothing);
  });
}
