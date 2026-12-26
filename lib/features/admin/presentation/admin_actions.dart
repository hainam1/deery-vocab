import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/widgets/top_notification.dart';
import '../data/admin_data.dart';

/// Runs one change, says how it went and reads the open pages again.
Future<bool> runAdminAction(
  BuildContext context,
  String name,
  Map<String, Object?> params, {
  required String done,
}) async {
  final container = ProviderScope.containerOf(context, listen: false);
  String message;
  var worked = false;
  try {
    await container.read(adminCallProvider)(name, params);
    worked = true;
    message = done;
    container.invalidate(adminDataProvider);
  } catch (error) {
    message = adminErrorMessage(error);
  }
  if (context.mounted) {
    showTopNotification(context, SnackBar(content: Text(message)));
  }
  return worked;
}
