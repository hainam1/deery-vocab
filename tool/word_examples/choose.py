"""Chooses up to two sentences for every word and language.

    python -I choose.py <work folder>

Reads the files of find.py, writes <work>/chosen.json and prints the coverage.

A sentence counts only when a direct translation of it holds the same meaning
of the dictionary: "bank" with "banque" or "ngân hàng", never with "rive".
"""
import collections
import json
import math
import pickle
import sys

import regex

LANGUAGES = ['en', 'vi', 'zh', 'ja', 'ko', 'fr', 'de', 'es', 'it', 'pt', 'ru']
CODES = {
    'vi': 'vie', 'en': 'eng', 'zh': 'cmn', 'ja': 'jpn', 'ko': 'kor', 'fr': 'fra',
    'de': 'deu', 'es': 'spa', 'it': 'ita', 'pt': 'por', 'ru': 'rus',
}
PER_WORD = 2

# Never shown. Checked in English, or in Vietnamese where no English exists.
NEVER = regex.compile(
    r"\b(sex\w*|rape\w*|raping|porn\w*|nud(e|es|ity)|naked|topless|breasts?|boobs?|tits?|penis\w*|vagina\w*|testic\w*|orgasm\w*|"
    r"erotic\w*|condoms?|contracepti\w*|prostitut\w*|whores?|sluts?|brothel\w*|bitch\w*|bastards?|fuck\w*|shit\w*|crap|piss\w*|"
    r"ass(es|hole\w*)?|arse|butt|dick|cock|cunt|damn\w*|goddamn|hell|fart\w*|pee|poop\w*|turds?|virgin\w*|lesbian\w*|gay|gays|homosexual\w*|"
    r"transgender|incest\w*|pedophil\w*|molest\w*|abort\w*|suicid\w*|hang(ed)? (him|her|my|your)self|cocaine|heroin|marijuana|"
    r"cannabis|weed|opium|meth|stoned|overdos\w*|nazi\w*|hitler\w*|holocaust|genocid\w*|concentration camps?|terroris\w*|"
    r"jihad\w*|isis|slaves?|slavery|negro\w*|nigg\w*|racis\w*|racial|blacks|whites|jews?|jewish|muslims?|islam\w*|christians?|"
    r"christianity|allah|jesus|christ|god|gods|satan|devil|bible|quran|koran|sins?|sinners?|heaven|atheis\w*|israel\w*|palestin\w*|"
    r"gaza|ukrain\w*|putin\w*|trump\w*|biden\w*|obama\w*|clinton\w*|bush|stalin\w*|lenin|mao|zionis\w*|communis\w*|fascis\w*|"
    r"capitalis\w*|imperialis\w*|republicans?|democrats?|tortur\w*|behead\w*|decapitat\w*|massacr\w*|corpses?|cadavers?|"
    r"stupid\w*|idiot\w*|morons?|imbecile\w*|retard\w*|dumb\w*|loser|jerk|scum|cripple\w*|spinster|whip\w*|mistress\w*|adulter\w*|"
    r"seduc\w*|lover|lovers|horny|sexy|in bed with|slept with|sleep with|sleeping with|make love|made love|making love|undress\w*|"
    r"underwear|panties|bra|bras|lingerie|bikini|hate women|hates women|kill yourself|kill myself|killed himself|killed herself|"
    r"die alone|esperanto\w*|tatoeba|shut up|tibet\w*|taiwan\w*|hong kong|crimea\w*|strip club|stripp(er|ers)|women are|men are|"
    r"pregnan\w*|cheated on|cheating on|cheats on|beat(s|ing)? (his|her) (wife|husband|kids|children|son|daughter)|handcuff\w*|gestapo|kkk|"
    r"cancer|aids|hiv|obese|chok(e|ed|ing)|strangl\w*|stab\w*|slit|suffocat\w*|cannibal\w*|lynch\w*|hostages?|kidnap\w*|pussy|masturbat\w*|kinky|obscene|"
    r"buttocks?|thighs?|underpants|placenta|circumcis\w*|hallucinogen\w*|narcotics?|hezbollah|sharia|separatists?|uyghurs?|nixon|"
    r"pyongyang|reich|jingois\w*|fundamentalist\w*|cremat\w*|peed|machetes?|hunchback\w*|slay|slain|"
    r"(wild|good|bad|great|amazing|awesome|terrible) in bed|cut(ting|s)? off \w+ head)\b", regex.I)
# Shown only with a word that is about the same thing.
MILD = regex.compile(
    r"\b(kill\w*|murder\w*|assassin\w*|execut(e|ed|ion|ions)|die|dies|died|dying|dead|deaths?|deadly|funerals?|coffins?|graves?|cemeter\w*|bury|buried|"
    r"blood\w*|bleed\w*|wounds?|wounded|wars?|battles?|weapons?|guns?|pistols?|rifles?|bullets?|shoot\w*|shot|bomb\w*|explo(de|ded|sion|sions|sives?)|"
    r"armed|army|soldiers?|troops|knife|knives|swords?|drugs?|drunk\w*|alcohol\w*|beers?|wines?|whisk(e)?y|vodka|liquor|booze|brandy|soju|cocktails?|cigar\w*|smok(e|es|ed|er|ers|ing)|tobacco|"
    r"gambl\w*|casino|bet|bets|gunshots?|terrif\w*|coronavirus|covid|ebola|nuclear|prison\w*|jail\w*|arrest\w*|criminals?|crimes?|thie(f|ves)|steal\w*|stole\w*|robb\w*|attack\w*|violen\w*|abus\w*|"
    r"victims?|hate[ds]?|hatred|ugly|fat|fool\w*|crazy|insane|mad|divorc\w*|kiss\w*|lonely|kick\w*|hit|hits|punch\w*|beat|beaten|slap\w*|threat\w*|"
    r"enem(y|ies)|coward\w*|liars?|lied|president|politic\w*|elections?|vot(e|es|ed|ing)|government|church\w*|pray\w*|prayer|priest|religio\w*|mosque|"
    r"temple|hospital|sick|disease\w*|vomit\w*|toilets?|fir(ed|ing)|drown\w*|poison\w*|ghosts?|monsters?|witch\w*|hang(ed|ing)?|burn(ed|t|ing)?|"
    r"american(s)?|russian(s)?|chinese|japanese|german(s)?|french|arab\w*|african(s)?|police\w*|cops?|slaughter\w*)\b", regex.I)
# Only for the few sentences that have no English translation.
NEVER_VI = regex.compile(
    r"tình dục|hiếp|khỏa thân|khoả thân|trần truồng|dương vật|âm đạo|mại dâm|gái điếm|tự tử|tự sát|ma túy|ma tuý|cần sa|"
    r"phá thai|khủng bố|nô lệ|do thái|hồi giáo|chúa|quỷ|địa ngục|ngu|đần|khốn|chết tiệt|đồ lót|làm tình|ngủ với|giết|chém|"
    r"máu|chết|súng|bom|đĩ|cứt|đéo|vú|mông|ung thư|có thai|mang bầu|quốc tế ngữ|đài loan|tây tạng|bị bắt|điên|rượu|bia|say", regex.I)
NAMES = regex.compile(r"\b(Tom|Mary|Maria|John|Boston|Layla|Sami|Ziri|Yanni|Skura|Algeri\w*|Kabyl\w*|Fadil|Dan|Linda|Mennad|Berber|Amazigh\w*|"
                      r"Marika|Taro|Dima|Jamal|Rima|Walid)\b")
RARE_NAMES = regex.compile(r"\b(Layla|Sami|Ziri|Yanni|Skura|Algeri\w*|Kabyl\w*|Fadil|Mennad|Berber|Amazigh\w*|Rima|Walid)\b")


def pairs(work, one, two):
    with open(f'{work}/tsv/{CODES[one]}-{CODES[two]}_links.tsv', encoding='utf-8') as lines:
        for line in lines:
            a, b = line.split('\t')
            yield int(a), int(b)


def suitable(texts, texts_vi, label):
    """The mild topics only with the words that are about them."""
    for text in texts:
        if NEVER.search(text) or RARE_NAMES.search(text):
            return False
        for found in MILD.finditer(text):
            if found.group().lower()[:4] != label.lower()[:4]:
                return False
    return bool(texts) or not any(NEVER_VI.search(text) for text in texts_vi)


def main():
    work = sys.argv[1]
    terms = json.load(open(f'{work}/terms.json', encoding='utf-8'))
    label = {(lang, c): text for c, lang, text, _, _ in terms}
    level = {c: lv for c, _, _, _, lv in terms}
    refused, approved = set(), set()
    with open(f'{work}/data/users_sentences.csv.d/users_sentences.csv', encoding='utf-8') as lines:
        for line in lines:
            row = line.split('\t')
            (refused if row[2] == '-1' else approved if row[2] == '1' else set()).add(int(row[1]))
    approved -= refused

    english, english_known = pickle.load(open(f'{work}/out/en.pickle', 'rb'))
    vietnamese, vietnamese_known = pickle.load(open(f'{work}/out/vi.pickle', 'rb'))
    # Which languages agree on a meaning of an English sentence, and which could.
    english_says = collections.defaultdict(collections.Counter)
    english_heard = collections.defaultdict(set)
    english_vi = collections.defaultdict(list)
    for v, e in pairs(work, 'vi', 'en'):
        if v in vietnamese and e in english:
            english_vi[e].append(v)

    def usable(number, sentence):
        return sentence[2] and number not in refused

    def easy(sentence, known, total, own):
        """How rare the hardest other word is."""
        hardest = 0.0
        for word in set(sentence[4]):
            if word not in own:
                hardest = max(hardest, math.log10(total / known.get(word, 1)))
        return hardest

    def best(numbers, bank, concept, need):
        found = [(concept in bank[n][5], bank[n][3], n in approved, -len(bank[n][0]), -n, n)
                 for n in numbers if usable(n, bank[n]) and (not need or concept in bank[n][5])]
        return max(found)[-1] if found else None

    def agreement(e, concept):
        """Agreeing languages speak for the meaning, and for a natural sentence; silent ones against it."""
        agree = english_says[e][concept]
        could = sum((other, concept) in label for other in english_heard[e])
        return .35 * min(agree, 8) - 2 * (1 - agree / could) if agree else -9

    chosen, report = [], []

    def choose(language, bank, known, translations):
        """translations(number) -> (English numbers, Vietnamese numbers, meaning -> how sure)"""
        total = max(known.values())
        offers = collections.defaultdict(list)
        for number, sentence in bank.items():
            if not usable(number, sentence) or not sentence[5]:
                continue
            size = len(sentence[0]) / 1.7 if language in ('zh', 'ja') else len(sentence[4]) if language != 'ko' else len(sentence[0]) / 2.6
            if size < 3 or size > 14:
                continue
            in_english, in_vietnamese, sure = translations(number)
            if not sure:
                continue
            for concept, (start, end, same) in sentence[5].items():
                strength = sure.get(concept)
                if strength is None:
                    continue
                e = None if language == 'en' else best(in_english, english, concept, True)
                v = None if language == 'vi' else best(in_vietnamese, vietnamese, concept, False)
                if language != 'en' and e is None and (v is None or concept not in vietnamese[v][5]):
                    continue
                own = set(regex.findall(r'\w+', sentence[0][start:end].lower()))
                score = -.3 * abs(size - 4.5 - level[concept] * .8) - (0 if same else 1)
                score += 1.5 * sentence[3] + .5 * (number in approved) + strength
                score -= .8 * max(0, easy(sentence, known, total, own) - 2.6 - .3 * level[concept])
                score -= .5 * bool(NAMES.search(sentence[0]))
                if language != 'vi':
                    score += 3 * (v is not None)
                if e is not None:
                    score += .5 * english[e][3]
                offers[concept].append((score, -number, number, start, end, e, v))
        checked = {}

        def fits(number, concept):
            texts = checked.get(number)
            if texts is None:
                in_english, in_vietnamese, _ = translations(number)
                texts = ([english[e][0] for e in in_english] + [bank[number][0]] * (language == 'en'),
                         [vietnamese[v][0] for v in in_vietnamese] + [bank[number][0]] * (language == 'vi'))
                checked[number] = texts
            return suitable(*texts, label['en', concept])

        used = collections.Counter()
        counts = collections.Counter()
        words = [c for lang, c in label if lang == language]
        for concept in sorted(words, key=lambda c: len(offers.get(c, ()))):
            taken = []
            ranked = []
            for offer in sorted(offers.get(concept, ()), reverse=True):
                if fits(offer[2], concept):
                    ranked.append(offer)
                    if len(ranked) == 40:
                        break
            while ranked and len(taken) < PER_WORD:
                ranked.sort(key=lambda o: (o[0] - used[o[2]], o[1]), reverse=True)
                offer = ranked.pop(0)
                mine = set(bank[offer[2]][4])
                if any(len(mine & set(bank[o[2]][4])) > .5 * min(len(mine), len(set(bank[o[2]][4]))) for o in taken):
                    continue
                if taken and offer[0] < -3.5:
                    break
                taken.append(offer)
                used[offer[2]] += 1
            for _, _, number, start, end, e, v in taken:
                chosen.append({
                    'concept': concept, 'language': language, 'id': number, 'text': bank[number][0],
                    'author': bank[number][1], 'start': start, 'end': end,
                    'en': None if e is None else (e, english[e][0], english[e][1]),
                    'vi': None if v is None else (v, vietnamese[v][0], vietnamese[v][1]),
                })
            counts['any'] += bool(taken)
            counts['two'] += len(taken) > 1
            counts['vi'] += any(o[6] is not None for o in taken)
            counts['en'] += any(o[5] is not None for o in taken)
        all_words = len(words)
        report.append((language, all_words, counts['any'], counts['two'], counts['vi'], counts['en']))

    others = LANGUAGES[2:] + ['vi']

    def load(language):
        if language == 'vi':
            return vietnamese, vietnamese_known
        return pickle.load(open(f'{work}/out/{language}.pickle', 'rb'))

    for language in others:
        bank, _ = load(language)
        found = collections.defaultdict(set)
        for x, e in pairs(work, language, 'en'):
            if x in bank and e in english:
                english_heard[e].add(language)
                found[e] |= bank[x][5].keys() & english[e][5].keys()
        for e, concepts in found.items():
            english_says[e].update(concepts)

    for language in others:
        bank, known = load(language)
        to_english, to_vietnamese = collections.defaultdict(list), collections.defaultdict(list)
        for x, e in pairs(work, language, 'en'):
            if x in bank and e in english:
                to_english[x].append(e)
        if language != 'vi':
            for x, v in pairs(work, language, 'vi'):
                if x in bank and v in vietnamese:
                    to_vietnamese[x].append(v)

        def translations(x):
            sure = {}
            for e in to_english.get(x, ()):
                for concept in bank[x][5].keys() & english[e][5].keys():
                    sure[concept] = max(sure.get(concept, -9), agreement(e, concept))
            for v in to_vietnamese.get(x, ()):
                for concept in bank[x][5].keys() & vietnamese[v][5].keys():
                    sure[concept] = max(sure.get(concept, 0), 0) + .5
            return to_english.get(x, []), to_vietnamese.get(x, []), sure

        choose(language, bank, known, translations)

    choose('en', english, english_known, lambda e: (
        [], english_vi.get(e, []), {c: agreement(e, c) for c in english_says.get(e, ())}))

    json.dump(chosen, open(f'{work}/chosen.json', 'w', encoding='utf-8'), ensure_ascii=False)
    print('language  words  example%  two%  with Vietnamese%  with English%')
    for language, words, *counts in sorted(report):
        print(f'{language:8} {words:6}', *(f'{100 * c / words:8.1f}' for c in counts))
    print(len(chosen), 'examples')


main()
