"""Finds the dictionary words in the Tatoeba sentences of one language.

    python -I find.py <work folder> <language>

Reads <work>/terms.json and <work>/tsv, writes <work>/out/<language>.pickle.
See docs/flashcards.md for the whole recipe.
"""
import collections
import json
import pickle
import sys
import unicodedata

import regex

CODES = {
    'vi': 'vie', 'en': 'eng', 'zh': 'cmn', 'ja': 'jpn', 'ko': 'kor', 'fr': 'fra',
    'de': 'deu', 'es': 'spa', 'it': 'ita', 'pt': 'por', 'ru': 'rus',
}
ARTICLES = {
    'fr': "le la les l un une des", 'de': 'der die das', 'es': 'el la los las',
    'it': "il lo la i gli le l", 'pt': 'o a os as',
}
# What the app never shows to a learner, whatever the word is about.
BAD_TAGS = regex.compile(
    r'vulgar|sex|slur|insult|offens|porn|obscen|swear|profan|racis|derog|drug|suicid|violen|'
    r'archaic|obsolete|old-fashioned|religio|bible|quran|politic|check|change|delete|@|error|'
    r'wrong|unnatural|poem|lyrics|quote|quotation|by |tongue', regex.I)
MAX_LENGTH = {'zh': 24, 'ja': 32, 'ko': 40}
WORD = regex.compile(r"[\p{L}\p{M}]+(?:-[\p{L}\p{M}]+)*")
ENDS = regex.compile(r'[.!?。！？]$')
INSIDE = regex.compile(r'[.!?。！？…"“”„«»‹›「」『』()\[\]{}|/*:;<>=_#%&+\d\n\t–—]')


def read(path):
    with open(path, encoding='utf-8', newline='\n') as lines:
        for line in lines:
            yield line.rstrip('\r\n').split('\t')


def simple(text, language):
    text = unicodedata.normalize('NFC', text).lower()
    return text.replace('ё', 'е') if language == 'ru' else text


class Spaced:
    """Languages that write spaces: whole words, also in another form."""

    def __init__(self, language, terms):
        self.language = language
        if language != 'vi':
            import simplemma
            self.lemmatize = simplemma.lemmatize
        self.lemmas = {}
        self.index = collections.defaultdict(list)
        articles = set(ARTICLES.get(language, '').split())
        for concept, label, pos in terms:
            for part in label.split(', '):
                words = WORD.findall(part)
                if len(words) > 1 and words[0].lower() in articles:
                    words = words[1:]
                exact = tuple(simple(w, language) for w in words)
                noun = language == 'de' and pos == 'noun'
                forms = tuple(self.forms(w) for w in words)
                for first in forms[0]:
                    self.index[first].append((concept, exact, forms, noun, pos))

    def forms(self, word):
        found = self.lemmas.get(word)
        if found is None:
            plain = simple(word, self.language)
            found = {plain}
            if self.language != 'vi':
                found.add(simple(self.lemmatize(word, lang=self.language), self.language))
                if word != plain:
                    found.add(simple(self.lemmatize(word.lower(), lang=self.language), self.language))
            self.lemmas[word] = found
        return found

    def find(self, text):
        words = [(m.group(), m.start(), m.end()) for m in WORD.finditer(text)]
        forms = [self.forms(w[0]) for w in words]
        hits = {}
        for at, own in enumerate(forms):
            for form in own:
                for concept, exact, wanted, noun, pos in self.index.get(form, ()):
                    size = len(wanted)
                    if at + size > len(words):
                        continue
                    if any(not (forms[at + n] & wanted[n]) for n in range(1, size)):
                        continue
                    if self.language == 'de':
                        capital = words[at][0][0].isupper()
                        if noun and not capital or not noun and capital and at > 0:
                            continue
                    same = tuple(simple(words[at + n][0], self.language) for n in range(size)) == exact
                    old = hits.get(concept)
                    if old is None or same and not old[2]:
                        hits[concept] = (words[at][1], words[at + size - 1][2], same)
        return [simple(w[0], self.language) for w in words], hits


class Pieces:
    """Languages without spaces: only at the borders a tokenizer finds."""

    def __init__(self, language, terms):
        self.language = language
        if language == 'zh':
            import jieba
            jieba.setLogLevel(60)
            for _, label, _ in terms:
                jieba.add_word(label.split(' (')[0])
            self.cut = lambda text: [(w, w) for w in jieba.cut(text)]
        else:
            from janome.tokenizer import Tokenizer
            tokenizer = Tokenizer(mmap=False)
            self.cut = lambda text: [(t.surface, t.base_form) for t in tokenizer.tokenize(text)]
        self.index = collections.defaultdict(list)
        self.longest = 1
        for concept, label, pos in terms:
            word = label.split(' (')[0]
            self.index[word].append(concept)
            self.longest = max(self.longest, len(word))

    def find(self, text):
        tokens = self.cut(text)
        starts = [0]
        for surface, _ in tokens:
            starts.append(starts[-1] + len(surface))
        hits = {}
        for at in range(len(tokens)):
            before = ''
            for to in range(at, len(tokens)):
                surface, base = tokens[to]
                for word in {before + surface, before + base}:
                    for concept in self.index.get(word, ()):
                        same = word == before + surface
                        if concept not in hits or same and not hits[concept][2]:
                            hits[concept] = (starts[at], starts[to + 1], same)
                before += surface
                if len(before) >= self.longest:
                    break
        return [base for _, base in tokens], hits


class Korean:
    """Stems and particles are separated first: 아기가 holds 아기."""

    def __init__(self, language, terms):
        from kiwipiepy import Kiwi
        self.kiwi = Kiwi()
        self.index = collections.defaultdict(list)
        for concept, label, pos in terms:
            stem = [(t.form, t.tag[:2]) for t in self.kiwi.tokenize(label) if t.tag[0] not in 'JE']
            if stem:
                self.index[stem[0][0]].append((concept, stem, label))

    def find(self, text):
        tokens = self.kiwi.tokenize(text)
        kept = [t for t in tokens if t.tag[0] not in 'JE']
        hits = {}
        for at, token in enumerate(kept):
            for concept, stem, label in self.index.get(token.form, ()):
                part = kept[at:at + len(stem)]
                if [(t.form, t.tag[:2]) for t in part] != stem:
                    continue
                # A noun inside a longer word (집 in 집주인) is another word.
                start, end = part[0].start, part[-1].start + part[-1].len
                if part[-1].tag[0] == 'N':
                    near = [t for t in tokens if t.tag[0] in 'NX' and (t.start + t.len == start or t.start == end)]
                    if near:
                        continue
                else:
                    if start and text[start - 1].isalpha():
                        continue
                    while end < len(text) and text[end].isalpha():
                        end += 1
                hits[concept] = (start, end, text[start:end] == label)
        return [t.form for t in kept if t.tag[0] in 'NVM'], hits


def main():
    work, language = sys.argv[1], sys.argv[2]
    code = CODES[language]
    terms = [(c, label, pos) for c, lang, label, pos, _ in json.load(open(f'{work}/terms.json', encoding='utf-8'))
             if lang == language]
    finder = (Korean if language == 'ko' else Pieces if language in ('zh', 'ja') else Spaced)(language, terms)

    # Only sentences with a translation the app can use.
    linked = set()
    if language == 'en':
        for other in CODES.values():
            if other != 'eng':
                linked.update(int(row[1]) for row in read(f'{work}/tsv/{other}-eng_links.tsv'))
    else:
        for other in ('eng', 'vie'):
            if other != code:
                linked.update(int(row[0]) for row in read(f'{work}/tsv/{code}-{other}_links.tsv'))
    bad = {int(row[0]) for row in read(f'{work}/tsv/{code}_tags.tsv') if len(row) > 1 and BAD_TAGS.search(row[1])}
    skill = {row[2]: row[1] for row in read(f'{work}/tsv/{code}_user_languages.tsv')}
    simplify = None
    if language == 'zh':
        from opencc import OpenCC
        simplify = OpenCC('t2s').convert

    sentences, known = {}, collections.Counter()
    for row in read(f'{work}/tsv/{code}_sentences_detailed.tsv'):
        number, text, author = int(row[0]), row[2], row[3]
        if number not in linked or len(text) > MAX_LENGTH.get(language, 90):
            continue
        text = unicodedata.normalize('NFC', text)
        if simplify and simplify(text) != text:
            continue
        words, hits = finder.find(text)
        known.update(set(words))
        # Clean ones can be shown, the others still tell what a word means here.
        clean = (number not in bad and author not in ('', '\\N') and bool(ENDS.search(text))
                 and not INSIDE.search(text[:-1]) and text == text.strip()
                 and (language in ('zh', 'ja', 'ko') or text[0].isupper())
                 and skill.get(author) not in ('0', '1', '2', '3'))
        sentences[number] = (text, author, clean, skill.get(author) == '5', words, hits)
    pickle.dump((sentences, known), open(f'{work}/out/{language}.pickle', 'wb'))
    print(language, len(terms), 'words,', len(sentences), 'sentences,',
          len({c for s in sentences.values() if s[2] for c in s[5]}), 'words seen')


main()
