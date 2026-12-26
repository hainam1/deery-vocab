# My words

`/storage/words` lists every word of the person's album once, without the photos. `/word-game/<game>?lang=<code>` plays an arena game with these words. Code: `lib/features/my_words/`.

## The list

- Source: `LibraryRepository.getPhotoWords`, one query on the device over all photos that are not deleted. It works offline and stores nothing new.
- A word is one row for each language, compared without case. The owner's corrections win; a missing meaning or reading comes from an older photo with the same word. "Hund" and "der Hund" stay two rows.
- "Chủ đề" shows the words of one topic, with the number of words in each. The topics are those of photo homework, and "Từ khác" holds the rest. The topic comes from the scan; for older photos and corrected words it comes from the word lists of photo homework (`topic_words.dart`), by the meaning and, in English, by the name. A word can be in several topics: a sink is in the kitchen and in the bathroom. Practice still uses all words of the language.
- Search ignores accents and looks at the word and its meaning. A to Z ignores the article.
- A tap on a row opens the newest photo with the word.
- Ways in: Library (hidden while there are no words), and "Luyện với từ của tôi" when choosing the opponent of a game on Home.

## Practice

- Flashcards (`/flashcards?mine=<code>`) and the six arena games, in one language at a time: the chosen one, or the one being learned, or the one with the most words.
- Questions are made and graded on the device (`word_game.dart`): no coins, score, clock or opponent, and nothing is stored. Matches against others keep the word bank of the server, so nobody can bring their own easy words.
- A round has ten questions, or five for pairs. The next round starts with the words that were wrong.
- Quiz, listening and pairs need four words with different meanings, true or false needs two. Meanings that contain one another ("cốc", "cái cốc") are never offered together. Other synonyms can still meet ("cốc", "tách").
- Spelling games use words of 3 to 12 letters without their article, in the spelling languages of the arena and Indonesian. Phrases are left out.
