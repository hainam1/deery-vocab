"""Chooses one plural for each noun of the word bank and writes the migration.

    python -X utf8 -I choose.py <work folder> <migration file>

A noun is left out when its dictionary entries disagree and the meaning does
not settle it, when it has no plural, or when it is a plural already.
"""
import collections
import json
import re
import sys

work, target = sys.argv[1:]
LANGUAGES = ('de', 'en', 'es', 'fr', 'it', 'pt', 'ru')
ARTICLES = {
    'de': {'der': 'm', 'die': 'f', 'das': 'n'},
    'es': {'el': '', 'la': 'f'},
    'fr': {'le': 'm', 'la': 'f'},
    'it': {'il': 'm', 'lo': 'm', 'la': 'f'},
    'pt': {'o': 'm', 'a': 'f'},
}
# Right for every noun of the language; the others would need the gender.
SHOWN = {'de': 'die ', 'fr': 'les '}
# Printed in the dictionary but not in use, or about another meaning: Milchen,
# broccolis, Eigentümer (owners), and the points of the compass.
UNUSED = {('de', 'Milch'), ('de', 'Eigentum'), ('en', 'zebra')}
UNCOUNTED = {'milk', 'broccoli', 'yoga', 'corn', 'sand', 'dust', 'rice', 'garlic', 'north', 'south', 'east', 'west',
             'northeast', 'northwest', 'southeast', 'southwest'}
# Counted, although their German noun is not: der Lärm, das Seufzen.
COUNTED = {'noise', 'television', 'youth', 'breath', 'shelter', 'sigh', 'sneeze', 'straw', 'superstition', 'whisper',
           'carnival', 'snore', 'tin'}
PLURAL = {'ru': r'nominative plural ([^,)]+)'}
FORM = re.compile(r"[^\W\d_]+(?:[ '’-][^\W\d_]+)*")


def split_label(language, label):
    bare = re.sub(r' \(.*\)$', '', label).replace('’', "'")
    if language in ('fr', 'it') and re.match(r"(l|un)'", bare):
        return '', bare.split("'", 1)[1]
    article, _, rest = bare.partition(' ')
    if rest and article in ARTICLES.get(language, {}):
        return ARTICLES[language][article], rest
    return '', bare


entries = collections.defaultdict(list)
for language in LANGUAGES:
    for line in open(f'{work}/{language}.jsonl', encoding='utf-8'):
        entry = json.loads(line)
        head = entry['head'][0] if entry['head'] else ''
        # Not the entries that only say "plural of"; "agent noun of" is one too,
        # but its own head names a plural.
        if 'plural' in head or any('form-of' not in s[1] for s in entry['senses']):
            entries[language, entry['word']].append((head, entry['senses']))

nouns = json.load(open(f'{work}/nouns.json', encoding='utf-8'))
english = {n[0]: split_label('en', n[2])[1] for n in nouns if n[1] == 'en'}
german = {n[0]: split_label('de', n[2])[1] for n in nouns if n[1] == 'de'}


def uncounted(concept):
    """Whether the meaning has no plural in use, like music and oxygen.

    English entries call most such nouns "countable and uncountable", so the
    German one, which says "no plural", decides too.
    """
    word = english.get(concept, '')
    if word in UNCOUNTED:
        return True
    heads = [head for head, _ in entries['en', word]]
    if heads and all(re.search(r'\((usually |chiefly |mostly )?uncountable', head) for head in heads):
        return True
    heads = [head for head, _ in entries['de', german.get(concept, '')] if head]
    return word not in COUNTED and bool(heads) and all('no plural' in head for head in heads)


def plural_of(language, concept, label):
    gender, word = split_label(language, label)
    # Dictionaries also print plurals nobody uses, such as die Musiken.
    if uncounted(concept):
        return None
    found = []
    for head, senses in entries[language, word]:
        if gender and not re.match(rf'{re.escape(word)} (?:\w+ or )*{gender}\b', head):
            continue
        match = re.search(PLURAL.get(language, r'[(,;] ?plural (?!only)([^,)]+)'), head)
        forms = []
        if match and 'plural only' not in head:
            text = match.group(1).replace('\u0301', '').replace('’', "'")
            forms = [re.sub(r' (?:m|f|n)(?: pl)?$', '', form).strip() for form in text.split(' or ')]
        elif language in ('fr', 'it') and 'invariable' in head:
            forms = [word]
        meant = any(re.search(rf'\b{re.escape(english.get(concept, "-"))}\b', gloss) for gloss, _ in senses)
        found.append((meant, forms))
    # An entry about this meaning counts before the others of the same spelling,
    # and the dictionary puts the usual one first: house before house music.
    meant = [forms for about, forms in found if about]
    found = meant[:1] or [forms for _, forms in found]
    if not found or not found[0] or len({forms[0] for forms in found if forms}) > 1:
        return None
    forms = found[0]
    if (language, word) in UNUSED:
        return None
    if not FORM.fullmatch(forms[0]) or len(forms[0]) > 60:
        return None
    return SHOWN.get(language, '') + forms[0]


rows, total = [], collections.Counter()
for concept, language, label, _, _ in sorted(nouns, key=lambda n: (n[1], n[0])):
    if language not in LANGUAGES:
        continue
    total[language] += 1
    plural = plural_of(language, concept, label)
    if plural:
        rows.append((language, concept, plural, label))
json.dump(rows, open(f'{work}/chosen.json', 'w', encoding='utf-8'), ensure_ascii=False)
kept = collections.Counter(row[0] for row in rows)
for language in LANGUAGES:
    print(language, kept[language], 'of', total[language])

with open(target, 'w', encoding='utf-8', newline='\n') as out:
    out.write('-- Plurals for the nouns of private.arena_terms, made by tool/word_plurals.\n'
              '-- From Wiktionary through kaikki.org, CC BY-SA 4.0. Do not edit by hand.\n')
    for language in LANGUAGES:
        chosen = [row for row in rows if row[0] == language]
        out.write(f"\nUPDATE private.arena_terms AS term SET plural = made.plural FROM (VALUES\n")
        out.write(',\n'.join("({},'{}')".format(c, p.replace("'", "''")) for _, c, p, _ in chosen))
        out.write(f"\n) AS made(concept_id, plural)\nWHERE term.language = '{language}' AND term.concept_id = made.concept_id;\n")
