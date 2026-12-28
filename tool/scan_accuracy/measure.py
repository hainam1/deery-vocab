"""Measures how well scans find objects, against boxes drawn by a person.

    python -X utf8 -I measure.py FOLDER     (prints the report)
    python -X utf8 -I measure.py check      (tests this script itself)

FOLDER needs two files for every photo, with the same name:

    truth/kitchen.json     boxes drawn by a person in LabelMe, one rectangle
                           for each object, labelled with its English word
    answers/kitchen.json   what the scan answered for that photo, `{"words":
                           [...]}`: `raw_response_json` of its row in scan_runs

Keep the folder in `artifacts/`, which git ignores: the photos are private.
Draw the boxes before looking at the answers. Use 30 photos or more, of the
kinds people really take; with fewer, one photo moves the result too much.

To compare two versions of the scan, keep `truth` and measure two `answers`.
"""
import json
import pathlib
import statistics
import sys

ALIASES = pathlib.Path(__file__).resolve().parents[1] / 'photo_words' / 'aliases.txt'


def read_aliases():
    lines = ALIASES.read_text(encoding='utf-8').splitlines()
    return dict(line.split('|') for line in lines if '|' in line and line[0] != '#')


def read_truth(data):
    """[(word, (left, top, right, bottom))] from a LabelMe file, 0-1."""
    width, height = data['imageWidth'], data['imageHeight']
    objects = []
    for shape in data['shapes']:
        xs = [x / width for x, _ in shape['points']]
        ys = [y / height for _, y in shape['points']]
        objects.append((shape['label'], (min(xs), min(ys), max(xs), max(ys))))
    return objects


def read_box(value):
    if not isinstance(value, dict):
        return None
    x, y, w, h = (value[side] / 1000 for side in 'xywh')
    return x, y, x + w, y + h


def overlap(a, b):
    """Intersection over union: 1 is the same box, 0 is apart."""
    width = min(a[2], b[2]) - max(a[0], b[0])
    height = min(a[3], b[3]) - max(a[1], b[1])
    if width <= 0 or height <= 0:
        return 0.0
    shared = width * height
    return shared / (area(a) + area(b) - shared)


def area(box):
    return (box[2] - box[0]) * (box[3] - box[1])


def centre(box):
    return (box[0] + box[2]) / 2, (box[1] + box[3]) / 2


def inside(point, box):
    return box[0] <= point[0] <= box[2] and box[1] <= point[1] <= box[3]


def measure(photos, aliases=None):
    """photos: {name: (truth file, answer file)}, both as read from JSON."""
    aliases = aliases or {}

    def same(word):
        word = ' '.join(word.lower().split())
        return aliases.get(word, word)

    rows, missed, extra, without_box = [], 0, 0, 0
    for name, (truth, answer) in photos.items():
        left = read_truth(truth)
        for item in answer['words']:
            if item.get('phrase'):
                continue  # An action such as "ride a bicycle" is no object.
            box = read_box(item.get('full_box'))
            if box is None:
                without_box += 1
                continue
            matches = [found for found in left if same(found[0]) == same(item['word'])]
            if not matches:
                extra += 1
                continue
            best = max(matches, key=lambda found: overlap(found[1], box))
            left.remove(best)
            spot = item.get('point')
            rows.append({
                'photo': name,
                'word': item['word'],
                'overlap': overlap(best[1], box),
                'centre': inside(centre(box), best[1]),
                'arrow': inside(
                    (spot['x'] / 1000, spot['y'] / 1000) if spot else centre(box),
                    best[1],
                ),
            })
        missed += len(left)
    return {'rows': rows, 'missed': missed, 'extra': extra, 'without_box': without_box}


def report(result, photo_count):
    rows = result['rows']
    total = len(rows) + result['missed']
    print(f'{photo_count} photos, {total} objects drawn by a person')
    if photo_count < 30:
        print('Fewer than 30 photos: too few to rely on.')
    if result['without_box']:
        print(f"{result['without_box']} answers have no full_box: an older scan version")
    if not rows:
        print('No answer matches a drawn object.')
        return

    def share(count, of):
        return f'{count / of:6.1%} ({count}/{of})'

    count = len(rows)
    print('found                 ', share(count, total))
    print('words nobody drew     ', result['extra'])
    print('overlap, middle value ', f"{statistics.median(r['overlap'] for r in rows):6.2f}")
    print('overlap 0.5 or more   ', share(sum(r['overlap'] >= .5 for r in rows), count))
    print('overlap 0.75 or more  ', share(sum(r['overlap'] >= .75 for r in rows), count))
    print('arrow ends in the box ', share(sum(r['arrow'] for r in rows), count))
    print('same, without `point` ', share(sum(r['centre'] for r in rows), count))
    print('\nworst boxes')
    for row in sorted(rows, key=lambda r: r['overlap'])[:15]:
        arrow = '' if row['arrow'] else '  arrow misses'
        print(f"  {row['overlap']:.2f}  {row['photo']}: {row['word']}{arrow}")


def load(folder):
    truth = {path.stem: path for path in (folder / 'truth').glob('*.json')}
    answers = {path.stem: path for path in (folder / 'answers').glob('*.json')}
    if not truth:
        sys.exit(f'No drawn boxes in {folder / "truth"}. Nothing was measured.')
    if truth.keys() != answers.keys():
        # Leaving a photo out quietly would make the result look better.
        sys.exit(f'Not in both folders: {sorted(truth.keys() ^ answers.keys())}')
    return {
        name: tuple(
            json.loads(path.read_text(encoding='utf-8'))
            for path in (truth[name], answers[name])
        )
        for name in sorted(truth)
    }


def check():
    def drawn(*objects):
        return {
            'imageWidth': 200,
            'imageHeight': 100,
            'shapes': [{'label': w, 'points': [[l, t], [r, b]]} for w, l, t, r, b in objects],
        }

    def box(x, y, w, h):
        return dict(x=x, y=y, w=w, h=h)

    result = measure({
        'a': (
            # The second cup is drawn from its bottom right corner.
            drawn(('cup', 0, 0, 100, 50), ('cup', 200, 100, 100, 50), ('lamp', 0, 60, 20, 100)),
            {'words': [
                {'word': 'Cup', 'full_box': box(500, 500, 500, 500)},
                {'word': 'cup', 'full_box': box(0, 0, 500, 250), 'point': {'x': 900, 'y': 900}},
                {'word': 'door', 'full_box': box(0, 0, 10, 10)},
                {'word': 'chair', 'box': box(0, 0, 10, 10)},
                {'word': 'drink tea', 'phrase': True},
            ]},
        ),
        'b': (drawn(('fridge', 0, 0, 200, 100)), {'words': [
            {'word': 'refrigerator', 'full_box': box(0, 0, 1000, 1000)},
        ]}),
    }, {'refrigerator': 'fridge'})
    rows = result['rows']
    assert [round(row['overlap'], 3) for row in rows] == [1, .5, 1], rows
    assert [row['arrow'] for row in rows] == [True, False, True]
    assert all(row['centre'] for row in rows)
    assert (result['missed'], result['extra'], result['without_box']) == (1, 1, 1)
    assert overlap((0, 0, .1, .1), (.5, .5, 1, 1)) == 0
    assert read_aliases()['sofa'] == 'couch'
    report(result, 2)
    print('\ncheck: ok')


if __name__ == '__main__':
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    if sys.argv[1] == 'check':
        check()
    else:
        photos = load(pathlib.Path(sys.argv[1]))
        report(measure(photos, read_aliases()), len(photos))
