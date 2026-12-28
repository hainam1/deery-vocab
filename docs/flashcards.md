# Flashcards

Route `/flashcards`, `/flashcards?today` for the own words to practise today, `/flashcards?photo=<photoNoteId>` for the words of one photo, or `/flashcards?mine=<language>` for ten words of the [whole album](my_words.md) in one language. Code: `lib/features/flashcards/`.

Ways in: Home, the wide tile at the top of "Góc vui"; the page of a photo; practice in My words; a review task of a class.

## What it does

- Without a photo the person chooses: the words to practise today, own words (ten from the album, those that need practice first) or the dictionary (ten random words of the language they learn, by level). Thai and Indonesian have no word bank, so those learners get English there.
- Front: word, reading, loudspeaker, and the object cut out of its photo. Back: meaning, kind of word, up to two example sentences with the word marked, translation, source.
- "Chưa nhớ" brings the card back after three other cards. The round ends when every card was remembered; the summary lists the missed words and can repeat only those.
- Keyboard: space turns, left and right answer (only after turning), up reads the word again.
- A new card is read aloud by itself. The button at the top switches this off; the choice is kept on the device.
- Own words work without a network: only the example sentences are missing, with a button to try again. Dictionary cards need the network.
- No coins. Answers about own words go into the [word memory](my_words.md#word-memory), which decides when a word comes back.

The words are read with the same text and language as next to the photo and in the arena, so the same recording is used. Sentences are never sent to the speech service.

## Plurals

The back shows the plural of a noun, except in English (`showsPlural` in `lib/core/utils/word_reading.dart`); the arena follows the same rule. A scan brings its own; for older photos and dictionary cards it comes from `private.arena_terms.plural`, which the arena also shows after an answer. Source: Wiktionary through [kaikki.org](https://kaikki.org), CC BY-SA 4.0. German has `die` and French `les`, because they are right for every noun; the other languages show the bare plural. Nouns that are not counted, or whose entries disagree, have none. An own word with an article of another gender is another word: "das Schild" does not get the plural or the sentences of "der Schild".

To build them again, write `nouns.json` (`SELECT json_agg(json_build_array(t.concept_id, t.language, t.label, t.spelling, c.level)) FROM private.arena_terms t JOIN private.arena_concepts c ON c.id = t.concept_id WHERE c.pos = 'noun'`), run `tool/word_plurals/keep.py` on the noun file of each language, one after another because the site slows down parallel downloads, then `tool/word_plurals/choose.py`.

## Words for photos

`tool/photo_words/words.txt` holds everyday objects that the word bank for matches lacks (chair, ball, mouse), `aliases.txt` other English names of a word (sofa for couch). They are in `private.arena_concepts` with `in_games` false, so they appear only on cards of the person's own words, never in a match or a dictionary round. `get_word_examples` looks for another name first, then the word, then its plural. A word that already stands for something else in a language is left out there (`-`), because two meanings would leave both without a card. The translations were written for this project and compared with Wiktionary.

To add words: put rows at the end of `words.txt`, because the place in the file is the number of the word. `sql.py terms <work>` writes `terms.json` for `find.py` and `choose.py` (see below), then `sql.py write <work> <file>` writes the migration. Sentences that were read and not taken go into `refused.txt`. The script writes all rows; once the migration is on Production, a later one must hold only the new rows.

## Example sentences

The album has columns `example_en` and `example_vi`, but the scan never asks for sentences, so they are empty. The sentences come from [Tatoeba](https://tatoeba.org), weekly export of 2026-12-19, licence [CC BY 2.0 FR](https://creativecommons.org/licenses/by/2.0/fr/). The licence asks for the author: the card shows number and author of the sentence and of the translation, and names Tatoeba and the licence below them. The page of a sentence is `https://tatoeba.org/sentences/show/<number>`. Do not remove these lines, and show them wherever else the sentences are used.

Tables: `private.example_sentences`, `private.example_authors`, `private.word_examples` (`20261225180000`), filled by `20261225190000`. Clients read them only through `get_dictionary_flashcards(language, level, count)` and `get_word_examples(language, words)`.

| Language | Words | With an example | Two examples | With a Vietnamese translation | With an English translation |
|---|---:|---:|---:|---:|---:|
| English | 2,468 | 99.5% | 98.8% | 59.6% | – |
| French | 2,349 | 96.5% | 91.9% | 7.2% | 96.5% |
| Russian | 2,175 | 95.7% | 92.2% | 2.2% | 95.6% |
| German | 2,336 | 95.2% | 90.5% | 3.6% | 95.2% |
| Italian | 2,284 | 93.6% | 86.8% | 1.8% | 93.6% |
| Spanish | 2,321 | 93.4% | 87.0% | 4.0% | 93.3% |
| Portuguese | 2,323 | 93.4% | 86.1% | 0.2% | 93.4% |
| Japanese | 2,323 | 77.6% | 59.8% | 16.0% | 77.4% |
| Chinese | 2,367 | 62.4% | 44.2% | 1.4% | 62.4% |
| Vietnamese | 2,468 | 50.1% | 31.3% | – | 50.1% |
| Korean | 2,289 | 38.1% | 22.8% | 0.5% | 38.1% |

Only direct translations of Tatoeba are used, none are made up. Where a Vietnamese translation is missing, a Vietnamese speaker sees the English one; an English sentence is then shown alone.

### How a sentence is chosen

`tool/word_examples/find.py` looks for the words as whole words, also in another form (`liver`, `livers`), with a tokenizer for Chinese, Japanese and Korean. `choose.py` then keeps a sentence only when

- a direct translation holds the same meaning of the word bank, so "bank" needs "banque" or "ngân hàng" next to it;
- it is one complete sentence of 3 to 14 words without digits or quotation marks, by an author who did not call their own level low, and nobody marked it as wrong;
- its English text (or the Vietnamese one, if there is no English) has none of the blocked topics: sex, drugs, cruelty, insults, religion, party politics. Milder topics such as war or beer appear only with the word they are about.

Among those it prefers short sentences with common words, native authors, sentences many languages agree on, and those with a Vietnamese translation.

### Build it again

Needs Python 3.13 with `simplemma`, `jieba`, `janome`, `kiwipiepy`, `opencc-python-reimplemented` and `regex`. They are used for building only and are not part of the app.

1. In an empty work folder, get from `https://downloads.tatoeba.org/exports/`, for `vie eng cmn jpn kor fra deu spa ita por rus`: `per_language/<l>/<l>_sentences_detailed.tsv.bz2`, `<l>_tags`, `<l>_user_languages`, `<l>-eng_links`, `<l>-vie_links`, unpacked into `tsv/`; and `users_sentences.csv` into `data/users_sentences.csv.d/`. Make a folder `out/`.
2. Write `terms.json`: `SELECT json_agg(json_build_array(t.concept_id, t.language, t.label, c.pos, c.level)) FROM private.arena_terms t JOIN private.arena_concepts c ON c.id = t.concept_id`.
3. `python -X utf8 -I find.py <work> <language>` for each language, then `choose.py <work>`, then `sql.py <work> <migration file>`.

A newer export needs a new migration that empties the three tables first.

## Limits

- Some objects are still not in the word bank (parking meter, snowboard, baseball glove), so they have no card details.
- Some of the photo words are missing in a language where the word already stands for something else, such as French "carte" (map).
- A scanned word is matched by its spelling. If the photo shows another meaning than the word bank has, the example is about the other meaning.
- A word with two entries in the word bank (Japanese 角) is left out when it is the person's own word.
- About 590 sampled sentences were read while the rules were made; they were not checked by native speakers.
