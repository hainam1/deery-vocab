import 'package:flutter/foundation.dart';

/// Address of the web version, set when building for the stores.
const _definedWebUrl = String.fromEnvironment('PUBLIC_WEB_URL');

/// A link that anyone can open in a browser, such as `/quiz`.
///
/// Null when a phone build does not know the address of the web version; the
/// caller then shares without a link instead of a broken one.
String? publicLink(String route, {String definedWebUrl = _definedWebUrl}) {
  final base = definedWebUrl.isNotEmpty
      ? definedWebUrl
      : kIsWeb
          ? Uri.base.removeFragment().replace(query: '').toString()
          : '';
  if (base.isEmpty) return null;
  // The web version keeps its pages behind the hash.
  return '${base.replaceFirst(RegExp(r'[/?#]*$'), '')}/#$route';
}
