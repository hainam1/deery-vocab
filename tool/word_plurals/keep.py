"""Keeps the plural forms of the word bank's nouns from a Wiktionary extract.

    curl -sf <kaikki noun file> | python -X utf8 -I keep.py <nouns.json> <language> > <language>.jsonl
"""
import json
import re
import sys

source, code = sys.argv[1:]
words = set()
for _, language, label, _, _ in json.load(open(source, encoding='utf-8')):
    if language == code:
        bare = re.sub(r' \(.*\)$', '', label)
        words |= {bare, re.sub(r"^(?:\w+ |l'|un')", '', bare)}
name = re.compile(rb'"word": "((?:[^"\\]|\\.)*)", "lang":')
for line in sys.stdin.buffer:
    # Reading the whole line is slow, so words outside the bank are left early.
    found = name.search(line)
    if found and json.loads(b'"' + found.group(1) + b'"') not in words:
        continue
    entry = json.loads(line)
    if entry.get('pos') != 'noun' or entry['word'] not in words:
        continue
    print(json.dumps({
        'word': entry['word'],
        'head': [head.get('expansion', '') for head in entry.get('head_templates', [])],
        'senses': [[(sense.get('glosses') or [''])[-1][:80], sense.get('tags', [])]
                   for sense in entry.get('senses', [])],
    }, ensure_ascii=False))
