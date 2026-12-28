import assert from "node:assert/strict";
import test from "node:test";

import {
  describeActivityPhrases,
  describeWordFields,
  exampleWordFields,
  LEARNING_LANGUAGES,
  type LearningLanguageCode,
  toLearnerWord,
} from "./learning_language.ts";

const shown = (code: LearningLanguageCode, detection: object) =>
  toLearnerWord(code, detection) as Record<string, unknown> | null;

test("a noun is shown with the article that tells its gender", () => {
  const cases: [LearningLanguageCode, object, string][] = [
    ["de", { article: "der", word: "Stuhl" }, "der Stuhl"],
    ["de", { article: "Das", word: "fenster" }, "das Fenster"],
    ["de", { article: "die", word: "Tasse" }, "die Tasse"],
    ["fr", { article: "une", word: "tasse" }, "une tasse"],
    ["fr", { article: "des", word: "lunettes" }, "des lunettes"],
    ["es", { article: "la", word: "taza" }, "la taza"],
    ["it", { article: "un’", word: "arancia" }, "un'arancia"],
    ["it", { article: "gli", word: "occhiali" }, "gli occhiali"],
    ["pt", { article: "o", word: "copo" }, "o copo"],
  ];
  for (const [code, detection, expected] of cases) {
    const result = shown(code, detection)!;
    assert.equal(result.word, expected);
    assert.equal("article" in result, false);
  }
});

test("an article written inside the word is not doubled or lost", () => {
  assert.equal(
    shown("de", { article: "der", word: "der Tisch" })!.word,
    "der Tisch",
  );
  assert.equal(shown("de", { word: "die Lampe" })!.word, "die Lampe");
  assert.equal(shown("de", { word: "eine Lampe" })!.word, "die Lampe");
  assert.equal(shown("fr", { word: "la chaise" })!.word, "une chaise");
  assert.equal(
    shown("it", { article: "un", word: "l'orologio" })!.word,
    "un orologio",
  );
});

test("a gender that is not certain is left out instead of guessed", () => {
  assert.equal(shown("de", { article: "ein", word: "Tisch" })!.word, "Tisch");
  assert.equal(shown("de", { article: "the", word: "Tisch" })!.word, "Tisch");
  assert.equal(shown("fr", { word: "l'assiette" })!.word, "assiette");
  assert.equal(
    shown("de", { article: "toString", word: "Tisch" })!.word,
    "Tisch",
  );
});

test("Russian has no article, so the gender follows the reading", () => {
  const result = shown("ru", {
    word: "дверь",
    gender: "f",
    phonetic: "/dvʲerʲ/",
  })!;
  assert.equal(result.word, "дверь");
  assert.equal(result.phonetic, "/dvʲerʲ/ (giống cái)");
  assert.equal("gender" in result, false);
});

test("a word in the wrong script is refused", () => {
  for (const code of ["zh", "ja", "ko", "ru", "th"] as const) {
    assert.equal(shown(code, { word: "chair", phonetic: "" }), null);
    const { word } = LEARNING_LANGUAGES[code].example;
    assert.equal(shown(code, { word })!.word, word);
  }
  assert.equal(shown("ja", { word: "Tシャツ" })!.word, "Tシャツ");
});

test("languages without articles keep the word as it came", () => {
  assert.equal(shown("en", { article: "a", word: "cup" })!.word, "cup");
  assert.equal(shown("id", { word: "a la carte" })!.word, "a la carte");
  assert.equal(toLearnerWord("de", "rác"), "rác");
  assert.equal(toLearnerWord("de", null), null);
});

test("the plural follows the reading, with an article only where it is certain", () => {
  const cases: [LearningLanguageCode, object, string][] = [
    ["de", { word: "Stuhl", plural: "Stühle" }, "/x/ · Pl. die Stühle"],
    ["de", { word: "Stuhl", plural: "die stühle" }, "/x/ · Pl. die Stühle"],
    ["fr", { word: "chaise", plural: "des chaises" }, "/x/ · Pl. des chaises"],
    ["es", { word: "agua", plural: "las aguas" }, "/x/ · Pl. aguas"],
    ["en", { word: "knife", plural: "knives" }, "/x/"],
    [
      "ru",
      { word: "стул", gender: "m", plural: "стулья" },
      "/x/ (giống đực) · Pl. стулья",
    ],
  ];
  for (const [code, detection, expected] of cases) {
    const result = shown(code, { ...detection, phonetic: "/x/" })!;
    assert.equal(result.phonetic, expected);
    assert.equal("plural" in result, false);
  }
});

test("a plural that is missing or not a plain word is left out", () => {
  for (
    const plural of [
      null,
      undefined,
      "",
      "null",
      "-",
      "Stühle (selten)",
      "a/b",
      3,
      "x".repeat(61),
    ]
  ) {
    assert.equal(
      shown("de", { word: "Stuhl", phonetic: "/x/", plural })!.phonetic,
      "/x/",
    );
  }
  assert.equal(
    shown("ru", { word: "стул", phonetic: "/x/", plural: "chairs" })!.phonetic,
    "/x/",
  );
  assert.equal(
    shown("ja", { word: "椅子", phonetic: "いす (isu)", plural: "椅子" })!
      .phonetic,
    "いす (isu)",
  );
});

test("an activity keeps its phrase as it is written", () => {
  for (
    const word of ["einen Kuchen backen", "die Zähne putzen", "Fahrrad fahren"]
  ) {
    const result = shown("de", {
      word,
      phonetic: "/x/",
      phrase: true,
      plural: "Kuchen",
    })!;
    assert.deepEqual(result, { word, phonetic: "/x/" });
  }
  assert.equal(shown("ja", { word: "ride a bicycle", phrase: true }), null);
  assert.equal(
    shown("de", { article: "das", word: "Skateboard fahren", phrase: false })!
      .word,
    "Skateboard fahren",
  );
});

test("a marked phrase is always an object of its own", () => {
  for (const kind of ["activity", null, "part"]) {
    const result = shown("de", {
      kind,
      parent_id: "d1",
      word: "Fahrrad fahren",
      phrase: true,
    })! as Record<string, unknown>;
    assert.equal(result.kind, "object");
    assert.equal(result.parent_id, null);
  }
});

test("German nouns with a small last word keep article and plural", () => {
  assert.equal(
    shown("de", { article: "die", word: "Pommes frites" })!.word,
    "die Pommes frites",
  );
  assert.deepEqual(
    shown("de", {
      article: "der",
      word: "Coffee to go",
      plural: "Coffees to go",
      phonetic: "/x/",
    }),
    { word: "der Coffee to go", phonetic: "/x/ · Pl. die Coffees to go" },
  );
});

test("a word that is a plural already gets no second one", () => {
  for (
    const [code, article, word] of [
      ["de", "die", "Pommes frites"],
      ["fr", "des", "lunettes"],
      ["es", "las", "gafas"],
      ["it", "gli", "occhiali"],
      ["pt", "os", "óculos"],
      ["en", undefined, "scissors"],
    ] as const
  ) {
    assert.equal(
      shown(code, { article, word, plural: word, phonetic: "/x/" })!.phonetic,
      "/x/",
    );
  }
  assert.equal(
    shown("es", {
      article: "el",
      word: "paraguas",
      plural: "paraguas",
      phonetic: "/x/",
    })!.phonetic,
    "/x/ · Pl. paraguas",
  );
});

test("English is not asked for a plural, the languages that need it are", () => {
  const asked = (Object.keys(LEARNING_LANGUAGES) as LearningLanguageCode[])
    .filter((code) => describeWordFields(code).includes("`plural`"));
  assert.deepEqual(asked.sort(), ["de", "es", "fr", "it", "pt", "ru"]);
});

test("prompt and example ask only for the fields a language has", () => {
  for (
    const code of Object.keys(LEARNING_LANGUAGES) as LearningLanguageCode[]
  ) {
    const language = LEARNING_LANGUAGES[code];
    const fields = describeWordFields(code);
    const example = JSON.parse(`{${exampleWordFields(code)}}`);
    assert.equal(fields.includes("`article`"), "articles" in language);
    assert.equal(fields.includes("`gender`"), "genders" in language);
    assert.equal("article" in example, "articles" in language);
    assert.equal("gender" in example, "genders" in language);
    assert.equal(fields.includes("`plural`"), "pluralArticle" in language);
    assert.equal("plural" in example, "pluralArticle" in language);
    assert.ok(describeActivityPhrases(code).includes(language.phrase));
    // The example itself has to survive the checks every answer goes through.
    assert.ok(shown(code, example)!.word);
  }
});
