/** How a scanned word is written and read in one language someone can study. */
interface LearningLanguage {
  readonly name: string;
  readonly spelling: string;
  readonly reading: string;
  /** The word "chair" the way the model has to return it. */
  readonly example: {
    readonly word: string;
    readonly phonetic: string;
    readonly article?: string;
    readonly gender?: string;
    readonly plural?: string;
  };
  /** "to ride a bicycle", as it is taught: how activity phrases are written. */
  readonly phrase: string;
  /** A word without a single one of these letters is in the wrong language. */
  readonly script?: RegExp;
  /**
   * For languages where a noun is learned together with its article: every
   * article the model may write, and the one shown to the learner. An empty
   * text means the article does not tell the gender and is only removed.
   */
  readonly articles?: Readonly<Record<string, string>>;
  readonly articleRule?: string;
  /** For languages with a gender but no article: what to write after the reading. */
  readonly genders?: Readonly<Record<string, string>>;
  readonly capitalized?: true;
  /**
   * For languages whose nouns have a plural form: what is shown before it.
   * Only where it is right for every noun; elsewhere the plural stands alone.
   */
  readonly pluralArticle?: string;
}

const MAX_ACTIVITY_PHRASES = 3;
const MAX_PLURAL_LENGTH = 60;

/**
 * Stands between the reading and the plural in `phonetic`. The app splits the
 * text there, so keep it in step with `readingPluralMark`; older versions show
 * it as it is.
 */
export const PLURAL_MARK = " · Pl. ";

/** Shown articles that only stand before a plural. */
const PLURAL_ONLY_ARTICLES = new Set([
  "los",
  "las",
  "os",
  "as",
  "i",
  "gli",
  "le",
]);

const LOWERCASE = "lowercase and normally singular";
const IPA = "the IPA pronunciation of the noun alone, between slashes";

/** Keep in step with `learningLanguageCodes` in the app and the database check. */
export const LEARNING_LANGUAGES = {
  en: {
    name: "English",
    spelling: LOWERCASE,
    reading: IPA,
    example: { word: "chair", plural: "chairs", phonetic: "/tʃer/" },
    phrase: "ride a bicycle",
    pluralArticle: "",
  },
  zh: {
    name: "Mandarin Chinese",
    spelling:
      "the everyday word used in mainland China, written in Simplified Chinese characters only, without a measure word",
    reading: "its Hanyu Pinyin with tone marks",
    example: { word: "椅子", phonetic: "yǐzi" },
    phrase: "骑自行车",
    script: /\p{Script=Han}/u,
  },
  ja: {
    name: "Japanese",
    spelling:
      "the everyday word written the way Japanese people normally write it (kanji, hiragana, or katakana for loanwords)",
    reading:
      "for a word containing kanji, its reading in hiragana, a space, then its Hepburn romaji in parentheses; for a word written only in kana, just its Hepburn romaji",
    example: { word: "椅子", phonetic: "いす (isu)" },
    phrase: "自転車に乗る",
    script: /[\p{Script=Han}\p{Script=Hiragana}\p{Script=Katakana}]/u,
  },
  ko: {
    name: "Korean",
    spelling: "the everyday word written in Hangul only",
    reading: "its Revised Romanization",
    example: { word: "의자", phonetic: "uija" },
    phrase: "자전거를 타다",
    script: /\p{Script=Hangul}/u,
  },
  fr: {
    name: "French",
    spelling: LOWERCASE,
    reading: IPA,
    example: {
      word: "chaise",
      article: "une",
      plural: "chaises",
      phonetic: "/ʃɛz/",
    },
    phrase: "faire du vélo",
    pluralArticle: "des ",
    // Never le/la: "l'assiette" would hide the gender a learner has to know.
    articles: {
      un: "un",
      une: "une",
      des: "des",
      le: "un",
      la: "une",
      les: "des",
      "l'": "",
    },
    articleRule:
      "the indefinite article that shows its gender: `un` for masculine, `une` for feminine, `des` only for a noun used in the plural such as lunettes",
  },
  de: {
    name: "German",
    spelling: "nominative singular, with the noun capitalized",
    reading: IPA,
    example: {
      word: "Stuhl",
      article: "der",
      plural: "Stühle",
      phonetic: "/ʃtuːl/",
    },
    phrase: "Fahrrad fahren",
    pluralArticle: "die ",
    articles: { der: "der", die: "die", das: "das", eine: "die", ein: "" },
    articleRule:
      "the definite article that shows its gender: `der` for masculine, `die` for feminine or a noun used only in the plural, `das` for neuter. In a compound noun the last part decides the gender",
    capitalized: true,
  },
  es: {
    name: "Spanish",
    spelling: LOWERCASE,
    reading: IPA,
    example: {
      word: "silla",
      article: "la",
      plural: "sillas",
      phonetic: "/ˈsiʝa/",
    },
    phrase: "montar en bicicleta",
    pluralArticle: "",
    articles: {
      el: "el",
      la: "la",
      los: "los",
      las: "las",
      un: "el",
      una: "la",
      unos: "los",
      unas: "las",
    },
    articleRule:
      "the definite article used with it: `el`, `la`, or `los`/`las` only for a noun used in the plural such as gafas",
  },
  it: {
    name: "Italian",
    spelling: LOWERCASE,
    reading: IPA,
    example: {
      word: "sedia",
      article: "una",
      plural: "sedie",
      phonetic: "/ˈsɛdja/",
    },
    phrase: "andare in bicicletta",
    pluralArticle: "",
    // Never il/lo/la: "l'orologio" would hide the gender.
    articles: {
      un: "un",
      uno: "uno",
      una: "una",
      "un'": "un'",
      i: "i",
      gli: "gli",
      le: "le",
      il: "un",
      lo: "uno",
      la: "una",
      "l'": "",
    },
    articleRule:
      "the indefinite article that shows its gender: `un` or `uno` for masculine, `una` or `un'` for feminine; only for a noun used in the plural such as occhiali or forbici, `i`, `gli` or `le`",
  },
  pt: {
    name: "Brazilian Portuguese",
    spelling: LOWERCASE,
    reading: IPA,
    example: {
      word: "cadeira",
      article: "a",
      plural: "cadeiras",
      phonetic: "/kaˈdejɾɐ/",
    },
    phrase: "andar de bicicleta",
    pluralArticle: "",
    articles: {
      o: "o",
      a: "a",
      os: "os",
      as: "as",
      um: "o",
      uma: "a",
      uns: "os",
      umas: "as",
    },
    articleRule:
      "the definite article that shows its gender: `o` for masculine, `a` for feminine, `os`/`as` only for a noun used in the plural such as óculos",
  },
  ru: {
    name: "Russian",
    spelling: `written in Cyrillic, in the nominative, ${LOWERCASE}`,
    reading: `${IPA}, with the stress marked`,
    example: {
      word: "стул",
      gender: "m",
      plural: "стулья",
      phonetic: "/stul/",
    },
    phrase: "кататься на велосипеде",
    pluralArticle: "",
    script: /\p{Script=Cyrillic}/u,
    genders: {
      m: "giống đực",
      f: "giống cái",
      n: "giống trung",
      pl: "số nhiều",
    },
  },
  th: {
    name: "Thai",
    spelling: "the everyday word written in Thai script only",
    reading: "its romanization with tone marks",
    example: { word: "เก้าอี้", phonetic: "kâo-îi" },
    phrase: "ขี่จักรยาน",
    script: /\p{Script=Thai}/u,
  },
  id: {
    name: "Indonesian",
    spelling: LOWERCASE,
    reading: IPA,
    example: { word: "kursi", phonetic: "/ˈkursi/" },
    phrase: "naik sepeda",
  },
} as const satisfies Record<string, LearningLanguage>;

export type LearningLanguageCode = keyof typeof LEARNING_LANGUAGES;

/** Older apps send nothing, and people studying Vietnamese scan English words. */
export function readLearningLanguage(value: unknown): LearningLanguageCode {
  return typeof value === "string" && Object.hasOwn(LEARNING_LANGUAGES, value)
    ? value as LearningLanguageCode
    : "en";
}

/** What the prompt asks for one word, up to and including how it is read. */
export function describeWordFields(code: LearningLanguageCode): string {
  const language: LearningLanguage = LEARNING_LANGUAGES[code];
  const article = language.articles
    ? ` Do not put an article in \`word\`; return it separately in \`article\`: ${language.articleRule}.`
    : "";
  const gender = language.genders
    ? " Return its grammatical gender in `gender`: `m`, `f`, `n`, or `pl` for a noun used only in the plural."
    : "";
  const plural = language.pluralArticle === undefined
    ? ""
    : " Return its plural in `plural`, without an article: the form a dictionary gives (for German, the nominative plural), or null when `word` is a plural already or the noun is not normally used in the plural.";
  return `in \`word\`, the natural and accurate ${language.name} name for the root object, ${language.spelling}.${article}${gender}${plural} Every \`word\` must be a real, correctly spelled ${language.name} dictionary word, never a word from another language unless native speakers normally use it. Use a plural only when the thing itself is normally named in the plural, such as glasses or scissors. In \`phonetic\`, ${language.reading}`;
}

/** What the prompt asks when the photo shows somebody doing something. */
export function describeActivityPhrases(code: LearningLanguageCode): string {
  const { name, phrase }: LearningLanguage = LEARNING_LANGUAGES[code];
  return `Return every clear object first, including what a person wears, holds or uses. Then check whether the image clearly shows a person or an animal doing something, such as a sport, work or a daily routine. If it does, the last 1 to ${MAX_ACTIVITY_PHRASES} items of \`words\` must be that activity; keep room for them. In \`word\` of such an item, write the short fixed phrase ${name} speakers use for the activity, in the form a dictionary lists, such as \`${phrase}\`; never a sentence, and never a name for the person. Set \`phrase\` to true for these items and to false for objects, give the reading of the whole phrase in \`phonetic\` and its natural Vietnamese meaning in \`meaning_vi\`, and let \`box_2d\` enclose whoever does it together with the thing they use. Leave these items out when nobody is doing anything recognizable; never guess an activity.`;
}

/** The example item of the JSON contract, with only the fields this language has. */
export function exampleWordFields(code: LearningLanguageCode): string {
  return JSON.stringify(LEARNING_LANGUAGES[code].example).slice(1, -1);
}

/**
 * Turns the separate fields of the model into the word a learner sees, such as
 * "der Stuhl". Returns null when the word is not in the studied language.
 */
export function toLearnerWord(
  code: LearningLanguageCode,
  detection: unknown,
): unknown {
  if (
    !detection || typeof detection !== "object" || Array.isArray(detection)
  ) {
    return detection;
  }
  const language: LearningLanguage = LEARNING_LANGUAGES[code];
  const { article, gender, plural, phrase, ...rest } = detection as Record<
    string,
    unknown
  >;
  if (typeof rest.word !== "string") return rest;

  let word = rest.word.normalize("NFC").replaceAll("’", "'").trim();
  if (language.script && word !== "" && !language.script.test(word)) {
    return null;
  }
  // "die Zähne putzen" is written as it came: its article is part of it.
  // Not every answer marks it, but a small last word ending in n is a German
  // verb: "Skateboard fahren" must not become "das Skateboard fahren", while
  // "Pommes frites" and "Coffee to go" are nouns.
  if (
    phrase === true || (language.capitalized && /\s\p{Ll}*n$/u.test(word))
  ) {
    // Some answers call the kind "activity", which would fail the whole scan.
    return "kind" in rest
      ? { ...rest, word, kind: "object", parent_id: null }
      : { ...rest, word };
  }

  let shownArticle = readArticle(language, article);
  if (language.articles) {
    // Some answers repeat the article inside the word.
    const written = /^(\p{L}+'|\p{L}+(?=\s))\s*(.+)$/u.exec(word);
    if (written && Object.hasOwn(language.articles, written[1].toLowerCase())) {
      shownArticle ||= readArticle(language, written[1]);
      word = written[2];
    }
  }
  if (language.capitalized) {
    word = word.charAt(0).toLocaleUpperCase(code) + word.slice(1);
  }
  if (shownArticle && word !== "") {
    word = shownArticle.endsWith("'")
      ? shownArticle + word
      : `${shownArticle} ${word}`;
  }

  const genderNote = typeof gender === "string" &&
      language.genders && Object.hasOwn(language.genders, gender)
    ? language.genders[gender]
    : "";
  const readable = readPlural(code, plural);
  // "die Pommes frites", "las gafas", "scissors": a plural already.
  const shownPlural = readable === word || (
      PLURAL_ONLY_ARTICLES.has(shownArticle) &&
      word === `${shownArticle} ${readable}`
    )
    ? ""
    : readable;
  const phonetic = typeof rest.phonetic === "string"
    ? rest.phonetic + (genderNote && ` (${genderNote})`) +
      (shownPlural && PLURAL_MARK + shownPlural)
    : rest.phonetic;
  return {
    ...rest,
    word,
    phonetic: typeof phonetic === "string" ? phonetic.trim() : phonetic,
  };
}

/** The plural as it is shown, or nothing when the answer is not a plain word. */
function readPlural(code: LearningLanguageCode, value: unknown): string {
  const language: LearningLanguage = LEARNING_LANGUAGES[code];
  if (language.pluralArticle === undefined || typeof value !== "string") {
    return "";
  }
  let plural = value.normalize("NFC").replaceAll("’", "'").trim();
  const written = /^(\p{L}+)\s+(.+)$/u.exec(plural);
  if (
    written && language.articles &&
    Object.hasOwn(language.articles, written[1].toLowerCase())
  ) plural = written[2];
  if (
    plural.length > MAX_PLURAL_LENGTH ||
    !/^\p{L}[\p{L}\p{M}' -]*$/u.test(plural) ||
    ["null", "none"].includes(plural.toLowerCase()) ||
    (language.script && !language.script.test(plural))
  ) return "";
  if (language.capitalized) {
    plural = plural.charAt(0).toLocaleUpperCase(code) + plural.slice(1);
  }
  return language.pluralArticle + plural;
}

function readArticle(language: LearningLanguage, value: unknown): string {
  if (!language.articles || typeof value !== "string") return "";
  const written = value.replaceAll("’", "'").trim().toLowerCase();
  return Object.hasOwn(language.articles, written)
    ? language.articles[written]
    : "";
}
