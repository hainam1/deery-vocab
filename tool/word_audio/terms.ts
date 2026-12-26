// The arena words and how each one is said.
import {
  cleanWord,
  wordAudioPath,
} from "file:///D:/01_Projects/CapyVocabApp/supabase/functions/word-audio/word_audio.ts";

export interface Term {
  language: string;
  label: string;
  meaning: string; // Vietnamese, decides between two readings
  text: string; // what the app asks for: the label without its bracket
  reading: string; // kana or pinyin from the bracket
  ssml?: string;
  path: string;
}

const CONTAINER = Deno.env.get("DB_CONTAINER") ?? "supabase_db_capy_reh_a_1223";

/** Two readings of one spelling; the meaning in the bank chose this one. */
export const ENGLISH: Record<string, string> = {
  ally: "ˈælaɪ",
  bow: "ˈboʊ",
  close: "ˈkloʊz",
  compound: "ˈkɑːmpaʊnd",
  conflict: "ˈkɑːnflɪkt",
  content: "ˈkɑːntɛnt",
  contract: "ˈkɑːntɹækt",
  delegate: "ˈdɛləgət",
  desert: "ˈdɛzɚt",
  discount: "ˈdɪskaʊnt",
  dove: "ˈdʌv",
  entrance: "ˈɛntɹəns",
  estimate: "ˈɛstəˌmeɪt",
  frequent: "ˈfɹiːkwənt",
  graduate: "ˈgɹæʤuːˌeɪt",
  house: "ˈhaʊs",
  import: "ɪmˈpɔːɹt",
  incense: "ˈɪnsɛns",
  insult: "ˈɪnsʌlt",
  invite: "ɪnˈvaɪt",
  lead: "ˈlɛd",
  live: "ˈlɪv",
  minute: "ˈmɪnət",
  moderate: "ˈmɑːdəɹət",
  perfect: "ˈpɚfɪkt",
  present: "ˈpɹɛzənt",
  progress: "ˈpɹɑːgɹɛs",
  protest: "ˈpɹoʊtɛst",
  read: "ˈɹiːd",
  rebel: "ˈɹɛbəl",
  record: "ˈɹɛkɚd",
  refund: "ˈɹiːfʌnd",
  refuse: "ɹəˈfjuːz",
  resign: "ɹəˈzaɪn",
  suspect: "ˈsʌspɛkt",
  survey: "ˈsɚveɪ",
  tear: "ˈtɪɹ",
  update: "ʌpˈdeɪt",
  use: "ˈjuːz",
  wind: "ˈwɪnd",
  wound: "ˈwuːnd",
};

/** Russian spellings where the stress decides the word. */
export const RUSSIAN: Record<string, string> = {
  "бронировать": "braˈnʲiravatʲ", // reserve, not plate with armour
  "занятой": "zanʲiˈtoj", // busy
  "замок": "zaˈmok", // lock, not castle
  "мука": "muˈka", // flour, not torment
  "писать": "pʲiˈsatʲ", // write
  "сбегать": "zbʲiˈgatʲ", // escape
  "слова": "slaˈva", // lyrics: words, not "of the word"
  "уже": "uˈʒe", // already, not narrower
  "хлопок": "ˈxlopak", // cotton, not clap
};

const TONES: Record<string, [string, number]> = {};
for (
  const [plain, marked] of [
    ["a", "āáǎà"],
    ["e", "ēéěè"],
    ["i", "īíǐì"],
    ["o", "ōóǒò"],
    ["u", "ūúǔù"],
    ["ü", "ǖǘǚǜ"],
  ]
) [...marked].forEach((c, i) => TONES[c] = [plain, i + 1]);

// Every Mandarin syllable, to cut words such as xiàngyá.
const SYLLABLES = new Set(
  `a ai an ang ao ba bai ban bang bao bei ben beng bi bian biao bie bin bing bo bu
ca cai can cang cao ce cen ceng cha chai chan chang chao che chen cheng chi chong chou chu chua chuai chuan chuang chui chun chuo ci cong cou cu cuan cui cun cuo
da dai dan dang dao de dei den deng di dia dian diao die ding diu dong dou du duan dui dun duo e ei en eng er
fa fan fang fei fen feng fo fou fu ga gai gan gang gao ge gei gen geng gong gou gu gua guai guan guang gui gun guo
ha hai han hang hao he hei hen heng hong hou hu hua huai huan huang hui hun huo
ji jia jian jiang jiao jie jin jing jiong jiu ju juan jue jun ka kai kan kang kao ke kei ken keng kong kou ku kua kuai kuan kuang kui kun kuo
la lai lan lang lao le lei leng li lia lian liang liao lie lin ling liu lo long lou lu luan lun luo lü lüe
ma mai man mang mao me mei men meng mi mian miao mie min ming miu mo mou mu
na nai nan nang nao ne nei nen neng ni nian niang niao nie nin ning niu nong nou nu nuan nuo nü nüe o ou
pa pai pan pang pao pei pen peng pi pian piao pie pin ping po pou pu qi qia qian qiang qiao qie qin qing qiong qiu qu quan que qun
ran rang rao re ren reng ri rong rou ru rua ruan rui run ruo sa sai san sang sao se sen seng sha shai shan shang shao she shei shen sheng shi shou shu shua shuai shuan shuang shui shun shuo si song sou su suan sui sun suo
ta tai tan tang tao te teng ti tian tiao tie ting tong tou tu tuan tui tun tuo wa wai wan wang wei wen weng wo wu
xi xia xian xiang xiao xie xin xing xiong xiu xu xuan xue xun ya yan yang yao ye yi yin ying yo yong you yu yuan yue yun
za zai zan zang zao ze zei zen zeng zha zhai zhan zhang zhao zhe zhei zhen zheng zhi zhong zhou zhu zhua zhuai zhuan zhuang zhui zhun zhuo zi zong zou zu zuan zui zun zuo`
    .split(/\s+/),
);

// Google's table writes the neutral tone as 0, its own example as 5 (de5).
const NEUTRAL = Deno.env.get("PINYIN_NEUTRAL") ?? "5";

/** 象牙 + xiàngyá → [["xiang",4],["ya",2]]; throws unless exactly one cut fits. */
export function cutPinyin(hanzi: string, pinyin: string): [string, number][] {
  const count = [...hanzi].length;
  const found: [string, number][][] = [];
  const walk = (rest: string, done: [string, number][]) => {
    rest = rest.replace(/^ /, "");
    if (!rest) {
      if (done.length === count) found.push(done);
      return;
    }
    if (done.length === count) return;
    for (let n = Math.min(6, rest.length); n > 0; n--) {
      let plain = "", tone = 0, marks = 0;
      for (const c of rest.slice(0, n)) {
        const t = TONES[c];
        if (t) [plain, tone, marks] = [plain + t[0], t[1], marks + 1];
        else plain += c;
      }
      if (marks > 1 || !SYLLABLES.has(plain)) continue;
      const left = rest.slice(n);
      // Inside a word a syllable that starts with a vowel needs an apostrophe.
      if (/^[aoeāáǎàōóǒòēéěè]/.test(left)) continue;
      walk(left.replace(/^'/, " "), [...done, [plain, tone]]);
    }
  };
  walk(pinyin.toLowerCase(), []);
  if (found.length !== 1) {
    throw new Error(`${hanzi} (${pinyin}): ${found.length} ways to cut`);
  }
  return found[0];
}

/** Numbered pinyin as it is spoken: 一 and 不 change with the next tone. */
export function spokenPinyin(hanzi: string, pinyin: string): string {
  const cut = cutPinyin(hanzi, pinyin), chars = [...hanzi];
  return cut.map(([syllable, tone], i) => {
    const next = cut[i + 1]?.[1];
    if (next) {
      if (chars[i] === "不" && tone === 4 && next === 4) tone = 2;
      if (
        chars[i] === "一" && tone === 1 && !/[第十之]/.test(chars[i - 1] ?? "")
      ) tone = next === 4 ? 2 : 4;
    }
    return syllable + (tone || NEUTRAL);
  }).join(" ");
}

const xml = (s: string) =>
  s.replace(/[<>&"]/g, (c) => `&#${c.charCodeAt(0)};`);
const phoneme = (alphabet: string, ph: string, text: string) =>
  `<speak><phoneme alphabet="${alphabet}" ph="${xml(ph)}">${
    xml(text)
  }</phoneme></speak>`;

export async function makeTerm(
  language: string,
  label: string,
  meaning: string,
): Promise<Term> {
  // The same cut as `spoken` in lib/features/solo_arena/domain/arena_models.dart
  const text = cleanWord(label.replace(/ \(.*\)$/, ""));
  const bracket = label.match(/ \((.*)\)$/)?.[1] ?? "";
  let reading = "", ssml: string | undefined;
  if (language === "ja" && bracket) {
    reading = bracket;
    ssml = phoneme("yomigana", reading, text);
  } else if (language === "zh" && bracket) {
    reading = bracket;
    ssml = phoneme("pinyin", spokenPinyin(text, reading), text);
  } else if (language === "en" && Object.hasOwn(ENGLISH, text)) {
    ssml = phoneme("ipa", ENGLISH[text], text);
  } else if (language === "ru" && Object.hasOwn(RUSSIAN, text)) {
    ssml = phoneme("ipa", RUSSIAN[text], text);
  }
  return {
    language,
    label,
    meaning,
    text,
    reading,
    ssml,
    path: await wordAudioPath(language, text),
  };
}

/** What Google bills: every character sent, tags included. */
export const billed = (t: Term) => [...(t.ssml ?? t.text)].length;

export async function loadTerms(): Promise<Term[]> {
  const { code, stdout, stderr } = await new Deno.Command("docker", {
    args: [
      "exec", CONTAINER, "psql", "-U", "postgres", "-At", "-c",
      `select json_agg(json_build_array(t.language, t.label, v.label)
         order by t.language, t.concept_id)
       from private.arena_terms t
       join private.arena_terms v on v.concept_id = t.concept_id and v.language = 'vi'`,
    ],
  }).output();
  if (code !== 0) throw new Error(new TextDecoder().decode(stderr));
  const rows: [string, string, string][] = JSON.parse(
    new TextDecoder().decode(stdout),
  );
  const terms = await Promise.all(rows.map((r) => makeTerm(...r)));
  // Two labels may share one spoken word: 角 (かど) and 角 (つの).
  const paths = new Map<string, Term>();
  for (const t of terms) {
    const other = paths.get(t.path);
    if (!other) paths.set(t.path, t);
    else if (other.ssml !== t.ssml) clashes.push([other, t]);
  }
  return [...paths.values()];
}

/** Words that are written the same but read differently share one file. */
export const clashes: [Term, Term][] = [];
