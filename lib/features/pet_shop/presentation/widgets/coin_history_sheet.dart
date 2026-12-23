import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/services/server_error_message.dart';
import '../../../../shared/widgets/ink_card.dart';
import '../providers/shop_provider.dart';
import '../../../../core/i18n/tr.dart';

Future<void> showCoinHistory(BuildContext context) => showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: AppColors.cream,
      constraints: const BoxConstraints(maxWidth: 640),
      builder: (_) => const _CoinHistorySheet(),
    );

class _CoinHistorySheet extends ConsumerWidget {
  const _CoinHistorySheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(coinHistoryProvider);
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * .7,
      child: Column(
        children: [
          Text(
            tr('Lịch sử xu'),
            style: const TextStyle(
              color: AppColors.ink,
              fontSize: 20,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: history.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, _) => InkMessage(
                icon: Icons.cloud_off_rounded,
                title: tr('Chưa tải được lịch sử xu'),
                detail: serverErrorMessage(error),
                action: TextButton(
                  onPressed: () => ref.invalidate(coinHistoryProvider),
                  child: Text(tr('Thử lại')),
                ),
              ),
              data: (events) => events.isEmpty
                  ? InkMessage(
                      icon: Icons.savings_outlined,
                      title: tr('Chưa có giao dịch nào'),
                      detail: tr('Hoàn thành bài học để nhận xu đầu tiên.'),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                      itemCount: events.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (_, index) {
                        final event = events[index];
                        final gained = event.amount >= 0;
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            trServer(event.description),
                            style: const TextStyle(
                              color: AppColors.ink,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          subtitle: Text(_time(event.createdAt)),
                          trailing: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                '${gained ? '+' : ''}${event.amount}',
                                style: TextStyle(
                                  color: gained
                                      ? const Color(0xFF2F7A00)
                                      : const Color(0xFFB42318),
                                  fontSize: 17,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              Text(
                                tr('Còn {0}', [event.balanceAfter]),
                                style: const TextStyle(
                                  color: AppColors.mutedInk,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ),
        ],
      ),
    );
  }

  String _time(DateTime value) {
    String two(int number) => number.toString().padLeft(2, '0');
    return '${two(value.day)}/${two(value.month)}/${value.year} · '
        '${two(value.hour)}:${two(value.minute)}';
  }
}
