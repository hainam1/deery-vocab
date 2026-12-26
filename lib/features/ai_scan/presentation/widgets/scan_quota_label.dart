import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/i18n/tr.dart';
import '../providers/scan_quota_provider.dart';

/// "7/10 scans left today", one quiet line under the title of the scan sheet.
class ScanQuotaLabel extends ConsumerWidget {
  const ScanQuotaLabel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final quota = ref.watch(scanQuotaProvider).valueOrNull;
    if (quota == null) return const SizedBox.shrink();
    final isEmpty = quota.remaining == 0;
    return Text(
      isEmpty
          ? tr('Bạn đã dùng hết {0} lượt quét hôm nay. Mai quét tiếp nhé!',
              [quota.limit])
          : tr('Còn {0}/{1} lượt quét hôm nay', [quota.remaining, quota.limit]),
      textAlign: TextAlign.center,
      style: TextStyle(
        fontFamily: 'Nunito',
        fontSize: 13,
        height: 1.35,
        fontWeight: FontWeight.w700,
        color: isEmpty ? AppColors.redText : AppColors.mutedInk,
      ),
    );
  }
}
