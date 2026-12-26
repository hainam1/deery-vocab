import 'package:flutter/material.dart';
import 'package:unorm_dart/unorm_dart.dart' as unorm;

import 'my_words.dart' show withoutArticle;
import 'topic_words.dart';

/// The words of no topic, as a choice in the list of topics.
const otherWordTopic = 'other';

IconData wordTopicIcon(String topic) => switch (topic) {
      'kitchen' => Icons.soup_kitchen_rounded,
      'food' => Icons.ramen_dining_rounded,
      'fruit' => Icons.eco_rounded,
      'school' => Icons.edit_rounded,
      'living' => Icons.weekend_rounded,
      'bedroom' => Icons.bed_rounded,
      'bathroom' => Icons.bathtub_rounded,
      'clothes' => Icons.checkroom_rounded,
      'electronics' => Icons.devices_rounded,
      'street' => Icons.directions_car_rounded,
      'animals' => Icons.pets_rounded,
      'nature' => Icons.park_rounded,
      'sport' => Icons.sports_soccer_rounded,
      'tools' => Icons.handyman_rounded,
      'body' => Icons.accessibility_new_rounded,
      _ => Icons.category_rounded,
    };

final _lists = _readLists();

({
  Map<String, Set<String>> names,
  Map<String, Set<String>> meanings,
  Map<(String, String), Set<String>> things,
}) _readLists() {
  final names = <String, Set<String>>{};
  final meanings = <String, Set<String>>{};
  final things = <(String, String), Set<String>>{};
  for (final MapEntry(key: topic, value: words) in topicWords.entries) {
    for (final thing in words.split(',')) {
      final [name, meaning] = thing.split('=');
      final key = (_plain(name), _meaningKey(meaning));
      names.putIfAbsent(key.$1, () => {}).add(topic);
      meanings.putIfAbsent(key.$2, () => {}).add(topic);
      things.putIfAbsent(key, () => {}).add(topic);
    }
  }
  return (names: names, meanings: meanings, things: things);
}

String _plain(String text) =>
    unorm.nfc(text.trim()).toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

/// "cái ghế (gỗ)" is "ghế", as `private.photo_meaning_key` has it.
String _meaningKey(String meaning) => _plain(meaning)
    .replaceFirst(RegExp(r' \(.*\)$'), '')
    .replaceFirst(RegExp(r'^(cái|con|chiếc) '), '');

/// The topics of a word by the lists of photo homework, for photos whose scan
/// did not tell. One thing can belong to several: a sink is in the kitchen and
/// in the bathroom. The meaning decides between things of the same name.
Set<String> listedWordTopics(String word, String language, String? meaning) {
  final meaningKey = _meaningKey(meaning ?? '');
  final byMeaning = _lists.meanings[meaningKey] ?? const <String>{};
  if (language != 'en') return byMeaning;
  final name = _plain(withoutArticle(word.trim(), 'en'));
  for (final form in _singulars(name)) {
    if (_lists.things[(form, meaningKey)] case final topics?) return topics;
  }
  if (byMeaning.isNotEmpty) return byMeaning;
  // "wooden chair" is a chair.
  for (final form in [
    ..._singulars(name),
    if (name.contains(' ')) ..._singulars(name.split(' ').last),
  ]) {
    if (_lists.names[form] case final topics?) return topics;
  }
  return const {};
}

List<String> _singulars(String name) => [
      name,
      if (name.endsWith('s')) name.substring(0, name.length - 1),
      if (name.endsWith('es')) name.substring(0, name.length - 2),
      if (name.endsWith('ies')) '${name.substring(0, name.length - 3)}y',
    ];

/// Whether the album knows [topic]: a scan may come from a newer version.
bool isWordTopic(String topic) => topicWords.containsKey(topic);
