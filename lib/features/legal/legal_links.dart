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
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Wrap(
          alignment: WrapAlignment.center,
          children: [
            for (final (path, label) in [
              ('/terms', tr('Điều khoản sử dụng')),
              ('/privacy', tr('Quyền riêng tư')),
              ('/payment', tr('Thanh toán và hoàn tiền')),
              ('/pro', tr('Gói Pro')),
            ])
              TextButton(
                onPressed: () => _open(path),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.ink,
                  textStyle: const TextStyle(
                    fontFamily: 'Nunito',
                    fontWeight: FontWeight.w800,
                    decoration: TextDecoration.underline,
                  ),
                ),
                child: Text(label),
              ),
          ],
        ),
        if (_copied != null)
          Text(
            tr('Đã sao chép liên kết: {0}', [_copied!]),
            textAlign: TextAlign.center,
          ),
      ],
    );
  }
}
