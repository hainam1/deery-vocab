"""Listens to the recordings and lists the words that sound wrong.

  venv/Scripts/python.exe -I -X utf8 verify.py mp3 [--languages ja,zh] [--batch 16] [--again]

Reads mp3/manifest.jsonl. Writes heard.jsonl (every word, so that a second run
goes on where this one stopped) and redo.tsv (words to listen to; the lines that
stay in it are what `record.ts --redo=redo.tsv` records again).
"""
import argparse, collections, difflib, json, math, os, re, sys, time, unicodedata
from concurrent.futures import ThreadPoolExecutor

HERE = os.path.dirname(os.path.abspath(__file__))
SURE = 0.5  # the recogniser finds the wanted word itself this likely, per token
ARTICLES = {
    "fr": r"^(le |la |les |l'|un |une |des )", "de": r"^(der |die |das |ein |eine )",
    "es": r"^(el |la |los |las |un |una )", "it": r"^(il |lo |la |i |gli |le |l'|un |una |uno )",
    "pt": r"^(o |a |os |as |um |uma )", "en": r"^(the |a |an |to )",
}
VI_TONES = "\u0300\u0301\u0303\u0309\u0323"


def letters(text):
    """Only letters, vowel marks and digits, without spaces."""
    return "".join(c for c in text if unicodedata.category(c)[0] in "LMN")


def kana(text):
    """Katakana as hiragana, long vowels written one way."""
    text = "".join(chr(ord(c) - 0x60) if "ァ" <= c <= "ヶ" else c for c in text)
    text = text.replace("づ", "ず").replace("ぢ", "じ").replace("を", "お")
    rows = {"あ": "あかさたなはまやらわがざだばぱぁゃ", "い": "いきしちにひみりぎじびぴぃ",
            "う": "うくすつぬふむゆるぐずぶぷぅゅおこそとのほもよろごぞどぼぽぉょ",
            "え": "えけせてねへめれげぜでべぺぇ"}
    out = ""
    for c in text:
        before = next((v for v, row in rows.items() if out and out[-1] in row), None)
        if c == "ー" and before:
            c = before
        elif c == "い" and before == "え":
            c = "え"
        elif c == "お" and out and out[-1] in "おこそとのほもよろごぞどぼぽぉょ":
            c = "う"
        out += c
    return "".join(c for c in out if "ぁ" <= c <= "ゖ")


class Sound:
    def __init__(self):
        import fugashi, pypinyin, unidic_lite
        self.tagger = fugashi.Tagger("-d " + unidic_lite.DICDIR.replace("\\", "/"))
        self.pinyin = pypinyin
        import espeakng_loader
        from phonemizer.backend.espeak.wrapper import EspeakWrapper
        EspeakWrapper.set_library(espeakng_loader.get_library_path())
        EspeakWrapper.set_data_path(espeakng_loader.get_data_path())
        self.speakers = {}

    def phonemes(self, language, text):
        """How the rules of the language say it, so that meet and meat agree."""
        if language not in self.speakers:
            from phonemizer.backend import EspeakBackend
            from phonemizer.separator import Separator
            name = {"en": "en-us", "fr": "fr-fr", "pt": "pt-br"}.get(language, language)
            self.speakers[language] = EspeakBackend(name, with_stress=language in ("en", "ru", "es", "it"),
                                                    language_switch="remove-flags"), Separator(phone="", word="", syllable="")
        backend, separator = self.speakers[language]
        return "".join(backend.phonemize([text.lower()], separator=separator, strip=True)).replace("ˌ", "")

    def forms(self, language, text, reading=""):
        """The ways to write how it sounds; two words agree if they share one."""
        text = unicodedata.normalize("NFKC", text).lower().replace("’", "'").strip()
        if language == "ja":
            if reading:
                return {kana(reading)}
            words = self.tagger(text)
            read = lambda name: kana("".join(getattr(w.feature, name, None) or w.surface for w in words))
            return {read("kana"), read("pron")} - {""}
        if language == "zh":
            if reading:
                marks = unicodedata.normalize("NFC", reading.lower())
                return {re.sub(r"[' ]", "", marks)}
            hanzi = "".join(c for c in text if unicodedata.category(c)[0] == "L")
            return {"".join(self.pinyin.lazy_pinyin(hanzi, style=self.pinyin.Style.TONE))} - {""}
        if language == "ru":
            text = text.replace("ё", "е")
        if language == "de":
            text = text.replace("ß", "ss")
        if language == "vi":
            # hoà and hòa: the same tone written over another letter
            out = []
            for syllable in re.split(r"[\s\-]+", unicodedata.normalize("NFD", text)):
                tone = "".join(c for c in syllable if c in VI_TONES)
                out.append(letters("".join(c for c in syllable if c not in VI_TONES)) + tone)
            return {unicodedata.normalize("NFC", "".join(out))} - {""}
        both = {text.strip(" .,!?"), re.sub(ARTICLES.get(language, r"^$"), "", text.strip(" .,!?"))}
        return {letters(unicodedata.normalize("NFC", t)) for t in both} - {""}


def once(heard):
    """Whisper says a lone word again and again: 'Red. Red. Red.' is 'Red'."""
    words = heard.split()
    plain = [letters(w.lower()) for w in words]
    for n in range(1, len(words) // 2 + 1):
        if len(words) % n == 0 and plain == plain[:n] * (len(words) // n):
            return " ".join(words[:n])
    if len(words) == 1:
        m = re.fullmatch(r"(.+?)\1+", plain[0])
        if m:
            return m[1]
    return heard


def judge(sound, term, heard, likely):
    language = term["language"]
    text = unicodedata.normalize("NFC", term["text"])
    plain = lambda s: letters(unicodedata.normalize("NFKC", s).lower())
    ways = list(dict.fromkeys([heard, once(heard)]))
    want = sound.forms(language, text, term.get("reading", ""))
    got = set().union(*(sound.forms(language, h) for h in ways))
    if want & got or plain(text) in map(plain, ways):
        return "same", 1.0
    if language not in ("ja", "zh"):
        want, got = {sound.phonemes(language, text)}, {sound.phonemes(language, h) for h in ways} - {""}
        if want & got:
            return "same", 1.0
    alike = max((difflib.SequenceMatcher(None, a, b).ratio() for a in want for b in got), default=0.0)
    return ("likely" if likely >= SURE else "check"), round(alike, 2)


def load_model(folder):
    # CTranslate2 finds NVIDIA's libraries on PATH; they are in this environment.
    site = os.path.join(sys.prefix, "Lib", "site-packages", "nvidia")
    for name in ("cublas", "cudnn"):
        path = os.path.join(site, name, "bin")
        if os.path.isdir(path):
            os.environ["PATH"] = path + os.pathsep + os.environ["PATH"]
            os.add_dll_directory(path)
    from faster_whisper import WhisperModel
    return WhisperModel(folder, device="cuda", compute_type="float16", local_files_only=True)


class Listener:
    def __init__(self, folder):
        import ctranslate2, numpy
        from faster_whisper.audio import decode_audio, pad_or_trim
        from faster_whisper.tokenizer import Tokenizer
        self.np, self.ct2 = numpy, ctranslate2
        self.decode_audio, self.pad = decode_audio, pad_or_trim
        self.whisper = load_model(folder)
        self.tokenizers = {}
        self.Tokenizer = Tokenizer

    def read(self, path):
        """Sound of one file: its features, seconds and loudest sample."""
        audio = self.decode_audio(path, sampling_rate=16000)
        quiet = self.np.zeros(4800, dtype=self.np.float32)  # speech right at the edge is misheard
        features = self.pad(self.whisper.feature_extractor(self.np.concatenate([quiet, audio, quiet])))
        return features, len(audio) / 16000, float(self.np.abs(audio).max()) if len(audio) else 0.0

    def tokenizer(self, language):
        if language not in self.tokenizers:
            self.tokenizers[language] = self.Tokenizer(
                self.whisper.hf_tokenizer, True, task="transcribe", language=language)
        return self.tokenizers[language]

    def listen(self, language, features, wanted, frames=3000):
        """What it hears, and how likely each wanted word is, for one language."""
        tok = self.tokenizer(language)
        model = self.whisper.model
        encoded = model.encode(self.ct2.StorageView.from_array(self.np.ascontiguousarray(self.np.stack(features)[:, :, :frames])), to_cpu=False)
        start = [*tok.sot_sequence]
        out = model.generate(encoded, [start + [tok.no_timestamps]] * len(features), beam_size=5,
                             max_length=60, suppress_blank=True, suppress_tokens=[-1])
        heard = [tok.decode(r.sequences_ids[0]).strip() for r in out]
        texts = [tok.encode(" " + w if language not in ("ja", "zh") else w) for w in wanted]
        scored = model.align(encoded, start, texts, [frames] * len(texts), median_filter_width=7)
        likely = []
        for s in scored:
            p = [max(x, 1e-9) for x in s.text_token_probs]
            likely.append(math.exp(sum(map(math.log, p)) / len(p)) if p else 0.0)
        return heard, likely


def main():
    a = argparse.ArgumentParser()
    a.add_argument("folder")
    a.add_argument("--languages")
    a.add_argument("--batch", type=int, default=16)
    a.add_argument("--again", action="store_true", help="listen to every file again")
    a.add_argument("--model", default=os.path.join(HERE, "model"))
    a.add_argument("--heard", default="heard.jsonl")
    a.add_argument("--redo", default="redo.tsv")
    o = a.parse_args()
    with open(os.path.join(o.folder, "manifest.jsonl"), encoding="utf-8") as f:
        terms = [json.loads(line) for line in f if line.strip()]
    if o.languages:
        terms = [t for t in terms if t["language"] in o.languages.split(",")]
    stamp = {}
    for t in terms:
        try:
            s = os.stat(os.path.join(o.folder, t["path"]))
            stamp[t["path"]] = [s.st_size, int(s.st_mtime)]
        except FileNotFoundError:
            pass
    missing = len(terms) - len(stamp)
    terms = [t for t in terms if t["path"] in stamp]
    done = {}
    if os.path.exists(o.heard) and not o.again:
        with open(o.heard, encoding="utf-8") as f:
            for line in f:
                try:
                    r = json.loads(line)
                except ValueError:
                    continue  # the line that was being written when it stopped
                if stamp.get(r["path"]) == r["stamp"]:
                    done[r["path"]] = r
    todo = collections.defaultdict(list)
    for t in terms:
        if t["path"] not in done:
            todo[t["language"]].append(t)
    count = sum(map(len, todo.values()))
    print(f"{len(terms)} recordings, {len(done)} heard before, {count} to hear, {missing} not recorded")
    if count:
        started = time.time()
        listener = Listener(o.model)
        print(f"model ready after {time.time() - started:.0f} s", flush=True)
        started, n, said, twice = time.time(), 0, time.time(), 0
        sound = Sound()

        def hear(language, words, batch, frames, pool):
            """Yields every word with what was heard; files are read ahead."""
            parts = [words[i:i + batch] for i in range(0, len(words), batch)]
            load = lambda part: [listener.read(os.path.join(o.folder, t["path"])) for t in part]
            ahead = collections.deque()
            for i, part in enumerate(parts):
                while len(ahead) < 4 and i + len(ahead) < len(parts):
                    ahead.append(pool.submit(load, parts[i + len(ahead)]))
                sounds = ahead.popleft().result()
                heard, likely = listener.listen(language, [s[0] for s in sounds], [t["text"] for t in part], frames)
                for t, (_, seconds, peak), h, p in zip(part, sounds, heard, likely):
                    yield t, {"path": t["path"], "stamp": stamp[t["path"]], "heard": h,
                              "likely": round(p, 3), "seconds": round(seconds, 2), "peak": round(peak, 2)}

        with ThreadPoolExecutor(6) as pool, open(o.heard, "w" if o.again else "a", encoding="utf-8") as log:
            def keep(r):
                nonlocal n, said
                done[r["path"]] = r
                log.write(json.dumps(r, ensure_ascii=False) + "\n")
                log.flush()
                n += 1
                if time.time() - said > 15:
                    said = time.time()
                    speed = n / (said - started)
                    print(f"{n}/{count}  {speed:.1f}/s  {(count - n) / speed / 60:.0f} min left", flush=True)

            for language, words in todo.items():
                # Ten seconds are heard six times faster than Whisper's usual thirty,
                # but less well: what does not agree is heard again in full.
                unsure = []
                for t, r in hear(language, words, 2 * o.batch, 1000, pool):
                    if judge(sound, t, r["heard"], 0)[0] == "same" and r["seconds"] <= 8:
                        keep(r)
                    else:
                        unsure.append(t)
                twice += len(unsure)
                for t, r in hear(language, unsure, o.batch, 3000, pool):
                    keep(r)
        print(f"heard {count} in {time.time() - started:.1f} s, {twice} of them twice")
    else:
        sound = Sound()
    table = collections.defaultdict(collections.Counter)
    bad = []
    for t in terms:
        r = done[t["path"]]
        verdict, alike = judge(sound, t, r["heard"], r["likely"])
        if r["peak"] < 0.05 or not 0.2 <= r["seconds"] <= 8:
            verdict = "broken"
        table[t["language"]][verdict] += 1
        if verdict in ("check", "broken"):
            bad.append((r["likely"] + alike, verdict, t, r, alike))
    bad.sort(key=lambda b: b[0])
    with open(o.redo, "w", encoding="utf-8", newline="\n") as f:
        f.write("path\tword\tmeaning\theard\tlikely\talike\tseconds\twhy\t(add say=plain or say=<speak>…</speak>)\n")
        for _, verdict, t, r, alike in bad:
            clean = lambda s: re.sub(r"\s+", " ", s)
            f.write("\t".join([t["path"], clean(t["label"]), clean(t["meaning"]), clean(r["heard"]),
                               str(r["likely"]), str(alike), str(r["seconds"]), verdict]) + "\n")
    for language, c in sorted(table.items()):
        total = sum(c.values())
        print(f"{language}: {total} words, {c['same']} heard the same, {c['likely']} likely, "
              f"{c['check']} to check, {c['broken']} broken ({100 * (c['check'] + c['broken']) / total:.1f} %)")
    print(f"{len(bad)} lines in {o.redo}, the worst first")


if __name__ == "__main__":
    main()
