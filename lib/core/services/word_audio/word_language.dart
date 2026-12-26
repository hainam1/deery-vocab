const _latinWords = {
  'en': 'the a an is are on in of and with my this it to',
  'fr': 'le la les un une des est sur dans et avec du je ce sont',
  'de': 'der die das ein eine ist auf im und mit ich den dem sind',
  'es': 'el la los las un una es está en y con de mi son del',
  'it': 'il lo la i gli le un una è sul sulla nel nella e con di mio sono',
  'pt': 'o a os as um uma é está em no na e com de meu são do da',
  'id': 'yang di ini itu ada dan dengan saya ke dari adalah sebuah',
};

/// The language of a photo's words. Old photos do not remember it, and the
/// person may be learning another one by now, so the writing decides first,
/// then the little words around the nouns, then [learning].
String wordLanguage(Iterable<String> texts, {String? learning}) {
  final text = texts.join(' ').toLowerCase();
  bool has(String range) => RegExp('[$range]', unicode: true).hasMatch(text);
  if (has(r'\u3040-\u30ff')) return 'ja';
  if (has(r'\uac00-\ud7af')) return 'ko';
  if (has(r'\u4e00-\u9fff')) return learning == 'ja' ? 'ja' : 'zh';
  if (has(r'\u0400-\u04ff')) return 'ru';
  if (has(r'\u0e00-\u0e7f')) return 'th';
  if (has('ăđơưạảấầẩẫậắằẳẵặẹẻẽếềểễệỉịọỏốồổỗộớờởỡợụủứừửữựỳỵỷỹ')) return 'vi';

  final words = text.split(RegExp(r'[^\p{L}]+', unicode: true));
  var best = _latinWords.containsKey(learning) ? learning! : 'en';
  var most = 0;
  for (final language in {best, ..._latinWords.keys}) {
    final known = _latinWords[language]!.split(' ').toSet();
    final found = words.where(known.contains).length;
    if (found > most) (best, most) = (language, found);
  }
  return best;
}
