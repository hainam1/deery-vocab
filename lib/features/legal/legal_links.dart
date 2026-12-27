import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/constants/app_colors.dart';
import '../../core/i18n/tr.dart';
import '../../core/services/web_update/web_page.dart';

/// Links to the policy pages of the web version.
class LegalLinks extends StatefulWidget {
  const LegalLinks({super.key});

  @override
  State<LegalLinks> createState() => _LegalLinksState();
}

class _LegalLinksState extends State<LegalLinks> {
  String? _copied;

  void _open(String path) {
    final url = kIsWeb
        ? Uri.base.resolve(path).toString()
        : 'https://deeryvocab.com$path';
    if (openPage(url)) return;
    Clipboard.setData(ClipboardData(text: url));
    setState(() => _copied = url);
  }

  @override
  Widget build(BuildContext context) {
    final links = [
      ('/terms', tr('Điều khoản sử dụng'), Icons.description_outlined),
      ('/privacy', tr('Quyền riêng tư'), Icons.lock_outline_rounded),
      ('/payment', tr('Thanh toán và hoàn tiền'), Icons.receipt_long_outlined),
      ('/pro', tr('Gói Pro'), Icons.workspace_premium_outlined),
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var row = 0; row < links.length; row += 2)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            // Both tiles of a row take the height of the taller one.
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: _tile(links[row])),
                  const SizedBox(width: 10),
                  Expanded(child: _tile(links[row + 1])),
                ],
              ),
            ),
          ),
        if (_copied != null)
          Text(
            tr('Đã sao chép liên kết: {0}', [_copied!]),
            textAlign: TextAlign.center,
          ),
      ],
    );
  }

  Widget _tile((String, String, IconData) link) {
    final (path, label, icon) = link;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        boxShadow: const [
          BoxShadow(color: AppColors.ink, offset: Offset(0, 3)),
        ],
      ),
      child: OutlinedButton(
        onPressed: () => _open(path),
        style: OutlinedButton.styleFrom(
          backgroundColor: AppColors.softWhite,
          foregroundColor: AppColors.ink,
          side: const BorderSide(color: AppColors.ink, width: 2),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          minimumSize: const Size(0, 52),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          textStyle: const TextStyle(
            fontFamily: 'Nunito',
            fontSize: 13.5,
            fontWeight: FontWeight.w800,
          ),
        ),
        child: Row(
          children: [
            Icon(icon, size: 20),
            const SizedBox(width: 8),
            Expanded(child: Text(label)),
          ],
        ),
      ),
    );
  }
}
