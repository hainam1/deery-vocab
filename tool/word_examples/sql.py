"""Writes the chosen sentences as a migration.

    python -I sql.py <work folder> <migration file>
"""
import json
import sys


def quote(text):
    return "'" + text.replace("'", "''") + "'"


def insert(out, head, rows):
    for at in range(0, len(rows), 1000):
        out.write(f'INSERT INTO {head} VALUES\n' + ',\n'.join(rows[at:at + 1000]) + ';\n')


def main():
    work, target = sys.argv[1:]
    chosen = json.load(open(f'{work}/chosen.json', encoding='utf-8'))
    sentences = {}
    for row in chosen:
        sentences[row['id']] = (row['language'], row['author'], row['text'])
        for language in ('en', 'vi'):
            if row[language]:
                number, text, author = row[language]
                sentences[number] = (language, author, text)
    authors = {name: n for n, name in enumerate(sorted({s[1] for s in sentences.values()}), 1)}
    chosen.sort(key=lambda r: (r['language'], r['concept'], r['id']))
    with open(target, 'w', encoding='utf-8', newline='\n') as out:
        out.write('-- Example sentences for private.arena_terms, made by tool/word_examples.\n'
                  '-- Tatoeba.org, weekly export of 2026-12-19, CC BY 2.0 FR. Do not edit by hand.\n\n')
        insert(out, 'private.example_authors (id, name)',
               [f'({n},{quote(name)})' for name, n in authors.items()])
        insert(out, 'private.example_sentences (id, language, author_id, text)',
               [f"({number},'{language}',{authors[author]},{quote(text)})"
                for number, (language, author, text) in sorted(sentences.items(), key=lambda s: (s[1][0], s[0]))])
        insert(out, 'private.word_examples (language, concept_id, sentence_id, word_start, word_length, en_id, vi_id)',
               [f"('{r['language']}',{r['concept']},{r['id']},{r['start'] + 1},{r['end'] - r['start']},"
                f"{r['en'][0] if r['en'] else 'NULL'},{r['vi'][0] if r['vi'] else 'NULL'})" for r in chosen])
    print(len(authors), 'authors,', len(sentences), 'sentences,', len(chosen), 'examples')


main()
