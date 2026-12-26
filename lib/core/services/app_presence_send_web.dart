import 'dart:convert';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

import 'supabase_service.dart';

/// `keepalive` lets the browser finish the message after the tab is closed.
Future<void> sendPresence(
  Map<String, Object?> params,
  String accessToken,
) async {
  final answer = await web.window
      .fetch(
        '${SupabaseService.client.rest.url}/rpc/report_presence'.toJS,
        web.RequestInit(
          method: 'POST',
          keepalive: true,
          headers: {
            ...SupabaseService.apiHeaders(accessToken),
            'Content-Type': 'application/json',
          }.jsify()! as web.HeadersInit,
          body: jsonEncode(params).toJS,
        ),
      )
      .toDart;
  if (!answer.ok) throw StateError('HTTP ${answer.status}');
}
