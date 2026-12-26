"""Writes the words of words.txt and aliases.txt as a migration.

    python -X utf8 -I sql.py terms <work folder>                   for find.py and choose.py
    python -X utf8 -I sql.py write <work folder> <migration file>

The number of a word is its place in words.txt, so new rows go to the end.
refused.txt holds the numbers of sentences that were read and not taken.
"""
import json
import pathlib
import sys

HERE = pathlib.Path(__file__).parent
# Language -> the column of the word, and of its plural.
COLUMNS = {'en': (0, 1), 'vi': (2, None), 'zh': (3, None), 'ja': (4, None), 'ko': (5, None), 'fr': (6, 7),
           'de': (8, 9), 'es': (10, 11), 'it': (12, 13), 'pt': (14, 15), 'ru': (16, 17)}
FIRST = 5001


def lines(name):
    text = (HERE / name).read_text(encoding='utf-8')
    return [line for line in text.splitlines() if line and not line.startswith('#')]


def quote(text):
    return "'" + text.replace("'", "''") + "'" if text not in (None, '-') else 'NULL'


def terms():
    for number, line in enumerate(lines('words.txt'), FIRST):
        row = line.split('|')
        assert len(row) == 18, line
        for language, (word, plural) in COLUMNS.items():
            if row[word] != '-':
                yield number, language, row[word], row[plural] if plural else None


def main():
    what, work = sys.argv[1:3]
    words = list(terms())
    if what == 'terms':
        rows = [[number, language, label, 'noun', 1] for number, language, label, _ in words]
        pathlib.Path(work, 'terms.json').write_text(json.dumps(rows, ensure_ascii=False), encoding='utf-8')
        return
    refused = {int(line.split()[0]) for line in lines('refused.txt')}
    chosen = [r for r in json.loads(pathlib.Path(work, 'chosen.json').read_text(encoding='utf-8'))
              if r['id'] not in refused]
    for row in chosen:
        for language in ('en', 'vi'):
            if row[language] and row[language][0] in refused:
                row[language] = None
    # An English sentence may stand alone, the others need a translation.
    chosen = [r for r in chosen if r['en'] or r['vi'] or r['language'] == 'en']
    sentences = {}
    for row in chosen:
        sentences[row['id']] = (row['language'], row['author'], row['text'])
        for language in ('en', 'vi'):
            if row[language]:
                number, text, author = row[language]
                sentences[number] = (language, author, text)
    concepts = sorted({number for number, *_ in words})
    aliases = [line.split('|') for line in lines('aliases.txt')]
    chosen.sort(key=lambda r: (r['language'], r['concept'], r['id']))

    def values(rows):
        return ',\n'.join(rows)

    with open(sys.argv[3], 'w', encoding='utf-8', newline='\n') as out:
        out.write(f"""-- Everyday words that photos find, made by tool/photo_words. Do not edit by hand.
-- Sentences: Tatoeba.org, weekly export of 2026-12-19, CC BY 2.0 FR.

INSERT INTO private.arena_concepts (id, pos, level, near, in_games)
SELECT id, 'noun', 1, '{{}}', FALSE FROM generate_series({concepts[0]}, {concepts[-1]}) AS id;

INSERT INTO private.arena_terms (concept_id, language, label, plural) VALUES
{values(f"({n},'{language}',{quote(label)},{quote(plural)})" for n, language, label, plural in words)};

-- Every name must find its word: a missing one stops the migration.
INSERT INTO private.word_aliases (language, key, concept_id)
SELECT 'en', private.flashcard_key('en', other.name),
       (SELECT concept_id FROM private.arena_terms WHERE language = 'en' AND label = other.label)
FROM (VALUES
{values(f'({quote(name)},{quote(label)})' for name, label in aliases)}
) AS other(name, label);

CREATE TEMP TABLE new_sentences (id INTEGER, language TEXT, author TEXT, text TEXT);
INSERT INTO new_sentences VALUES
{values(f"({number},'{language}',{quote(author)},{quote(text)})" for number, (language, author, text) in sorted(sentences.items()))};

INSERT INTO private.example_authors (id, name)
SELECT (SELECT max(id) FROM private.example_authors) + row_number() OVER (ORDER BY author), author
FROM (SELECT DISTINCT author FROM new_sentences) AS new
WHERE NOT EXISTS (SELECT 1 FROM private.example_authors AS known WHERE known.name = new.author);

INSERT INTO private.example_sentences (id, language, author_id, text)
SELECT new.id, new.language, author.id, new.text
FROM new_sentences AS new JOIN private.example_authors AS author ON author.name = new.author
ON CONFLICT (id) DO NOTHING;

INSERT INTO private.word_examples (language, concept_id, sentence_id, word_start, word_length, en_id, vi_id) VALUES
{values(f"('{r['language']}',{r['concept']},{r['id']},{r['start'] + 1},{r['end'] - r['start']},"
        f"{r['en'][0] if r['en'] else 'NULL'},{r['vi'][0] if r['vi'] else 'NULL'})" for r in chosen)};

DROP TABLE new_sentences;
""")
    print(len(concepts), 'words,', len(words), 'terms,', len(aliases), 'other names,', len(sentences), 'sentences,',
          len(chosen), 'examples')


main()
