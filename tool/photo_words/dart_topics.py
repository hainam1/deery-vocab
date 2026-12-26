"""Writes the words of the photo homework topics as a Dart file, for the album.

    python -X utf8 -I dart_topics.py          (writes the file)
    python -X utf8 -I dart_topics.py check    (fails when the file is old)

The topics come from the migration of photo homework, the Vietnamese meanings
from the word bank. A new migration for topics has to be added to SOURCES.
"""
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parents[2]
SQL = ROOT / 'supabase' / 'migrations'
TARGET = ROOT / 'lib' / 'features' / 'my_words' / 'topic_words.dart'
TOPICS = '20261226150000_add_photo_homework.sql'
BANK = '20261224320000_arena_vocabulary.sql'
EVERYDAY = '20261226140000_add_photo_words.sql'


def read(name):
    return (SQL / name).read_text(encoding='utf-8')


def quoted(text):
    return text.replace("''", "'")


def between(text, start, end):
    begin = text.index(start)
    return text[begin:text.index(end, begin)]


def bank():
    """English word -> Vietnamese meaning."""
    names, meanings = {}, {}
    text = read(BANK)
    pair = r"\((\d+),'((?:[^']|'')*)'"
    for number, label in re.findall(pair, between(text, "SELECT 'en', word.id", ') AS word')):
        names[int(number)] = quoted(label)
    for number, label in re.findall(pair, between(text, "SELECT 'vi', word.*", ') AS word')):
        meanings[int(number)] = quoted(label)
    text = read(EVERYDAY)
    terms = between(text, 'INSERT INTO private.arena_terms', '\n\n')
    for number, language, label in re.findall(r"^\((\d+),'(en|vi)','((?:[^']|'')*)'", terms, re.M):
        (names if language == 'en' else meanings)[int(number)] = quoted(label)
    aliases = {}
    for alias, name in re.findall(r"^\('((?:[^']|'')*)','((?:[^']|'')*)'\)",
                                  between(text, 'INSERT INTO private.word_aliases', 'AS other'), re.M):
        aliases.setdefault(quoted(name), []).append(quoted(alias))
    return {name: meanings[number] for number, name in names.items()}, aliases


def topics():
    meanings, aliases = bank()
    text = read(TOPICS)
    row = r"^\('([a-z]+)', '((?:[^']|'')*)'\)"
    found = {}
    for topic, words in re.findall(row, between(text, 'INSERT INTO private.photo_topic_words', 'AS topic('), re.M):
        for word in quoted(words).split(','):
            for name in [word, *aliases.get(word, [])]:
                found.setdefault(topic, {})[(name, meanings[word])] = None
    for topic, things in re.findall(row, between(text, 'INSERT INTO private.photo_topic_names', 'AS topic('), re.M):
        for thing in quoted(things).split(','):
            name, meaning = thing.split('=')
            found[topic][(name, meaning)] = None
    return found


def dart():
    out = ['// Made by tool/photo_words/dart_topics.py from the photo homework topics of the',
           '// server. Do not edit by hand.', '',
           '/// Topic -> "English name=Vietnamese meaning", separated by commas.',
           'const topicWords = {']
    for topic, things in topics().items():
        out.append(f"  '{topic}':")
        line = ''
        rows = [f'{name}={meaning}' for name, meaning in things]
        assert not any(',' in row or row.count('=') != 1 for row in rows), topic
        for index, row in enumerate(rows):
            piece = row + (',' if index < len(rows) - 1 else '')
            if line and len(line) + len(piece) > 68:
                out.append(f"      {literal(line)}")
                line = ''
            line += piece
        out.append(f"      {literal(line)},")
    return '\n'.join([*out, '};', ''])


def literal(text):
    return f'"{text}"' if "'" in text else f"'{text}'"


text = dart()
if sys.argv[1:] == ['check']:
    # dart format may have moved the lines.
    same = ''.join(TARGET.read_text(encoding='utf-8').split()) == ''.join(text.split())
    sys.exit(None if same else 'topic_words.dart is old')
TARGET.write_text(text, encoding='utf-8', newline='\n')
print({topic: len(things) for topic, things in topics().items()})
