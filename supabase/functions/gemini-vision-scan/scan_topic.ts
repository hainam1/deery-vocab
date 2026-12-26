/**
 * The topic of a word: what the album sorts by. The keys are the topics of
 * photo homework (`photoTopics` in the app, `private.photo_topic_words`).
 */
const WORD_TOPICS = {
  food: "dishes, ingredients and drinks",
  fruit: "fruit, vegetables and herbs, also inside a dish",
  kitchen: "tableware, cookware and kitchen appliances",
  school: "stationery and things for studying",
  living: "living room furniture, decoration and parts of a house",
  bedroom: "things of a bedroom",
  bathroom: "things of a bathroom",
  clothes: "clothes, shoes, accessories and their parts",
  electronics: "electronic devices and their parts",
  street: "vehicles and their parts, buildings and things of a street",
  animals: "animals and their body parts",
  nature: "plants, landscapes and weather",
  sport: "sports, games and toys",
  tools: "tools and cleaning things",
  body: "parts of the human body",
} as const;

export const WORD_TOPIC_IDS = Object.keys(WORD_TOPICS);

/** Used by several topics and by a photo without a chosen one. */
const PARTS_OF = {
  food:
    "the common name of each dish, then every ingredient, garnish, sauce and drink that is clearly visible, such as noodles, sliced beef, an egg or herbs. Name only food that can be seen: never add what a recipe usually contains, such as salt, sugar or something hidden in a broth. When a dish has a name of its own that speakers of the language know, such as pho, banh mi, sushi or pizza, use that name and not a general one such as noodle soup or sandwich",
  body:
    "the visible parts of the face and the body, such as the eyebrow, cheek, chin, shoulder, elbow, wrist or ankle. Never name or describe who the person is",
  vehicle:
    "each vehicle, then its visible parts, such as the wheel, handlebar, headlight, mirror, saddle, windshield or license plate",
  animals:
    "each animal by its everyday name, then its visible parts, such as the paw, tail, wing, beak, fur or whiskers",
} as const;

/** What a person can ask a scan to look for. Keep in step with `ScanTopic`. */
const SCAN_TOPICS = {
  food: PARTS_OF.food,
  fruit:
    "every different fruit, vegetable, herb, nut and mushroom, each by its own name and never by a general word such as fruit or vegetable",
  body: PARTS_OF.body,
  clothes:
    "every piece of clothing, footwear and accessory, then its visible parts, such as the collar, sleeve, button, pocket, zipper, shoelace or heel",
  vehicle: PARTS_OF.vehicle,
  animals: PARTS_OF.animals,
  nature:
    "plants and their parts, and the landscape and sky, such as a tree, branch, leaf, mountain, river, cloud, rock or sand. Large areas such as the sky or the sea count here",
  street:
    "buildings and places by their kind, and the things of a street, such as a bakery, crosswalk, sidewalk, traffic light, street sign or bridge",
} as const;

export type ScanTopic = keyof typeof SCAN_TOPICS;

/** Older apps send nothing; an unknown topic scans as if none was chosen. */
export function readScanTopic(value: unknown): ScanTopic | null {
  return typeof value === "string" && Object.hasOwn(SCAN_TOPICS, value)
    ? value as ScanTopic
    : null;
}

const OBJECTS =
  "Accurately identify the true, complete root object (vật thể gốc) itself. Focus on concrete, standalone real-world objects rather than vague background surfaces, walls, floors, reflections, shadows, decorative patterns, textures, or disconnected sub-fragments.";

const PARTS =
  "An ingredient or a thing worn is an `object` of its own with `parent_id` null, also when the dish or the person is in the list. For a part of something, set `kind` to `part` and `parent_id` to the `id` of the whole when the whole is in the list too; otherwise set `kind` to `object` and `parent_id` to null. The box of a part or an ingredient encloses only its clearest visible portion, not the whole.";

/** What the prompt asks to look for in the photo. */
export function describeScanFocus(topic: ScanTopic | null): string {
  if (topic) {
    return `The learner chose what to learn from this photo. Look for ${
      SCAN_TOPICS[topic]
    }.

Return as many of these things as are clearly visible. When there are 4 or more of them, return nothing else, even if there is room for more: no furniture, tableware or other surroundings. Only when there are fewer than 4, add other clear objects of the photo after them. When the photo shows nothing of this kind, return its clearest objects instead; never invent something to fit.

${PARTS}`;
  }
  return `First decide what the photo is mainly about.
- Mainly food or a drink: return ${PARTS_OF.food}. Bowls, plates, cutlery and furniture come last.
- A close view of a face, a hand or another part of a person: return ${PARTS_OF.body}.
- A close view of one vehicle: return ${PARTS_OF.vehicle}.
- A close view of one animal: return ${PARTS_OF.animals}.
- Anything else, such as a room, a desk, a street or several different things: return the complete objects, not their parts. ${OBJECTS}

${PARTS}`;
}

/** What the prompt asks for `topic`. */
export function describeWordTopic(): string {
  const topics = Object.entries(WORD_TOPICS)
    .map(([id, meaning]) => `\`${id}\` (${meaning})`)
    .join(", ");
  return `In \`topic\`, the one that fits the thing best as it is shown here: ${topics}; or null when none fits.`;
}

/** Keeps `topic` only when the album knows it: the model may write anything. */
export function withKnownTopic(detection: unknown): unknown {
  if (
    !detection || typeof detection !== "object" || Array.isArray(detection)
  ) {
    return detection;
  }
  const { topic, ...rest } = detection as Record<string, unknown>;
  return typeof topic === "string" && Object.hasOwn(WORD_TOPICS, topic)
    ? { ...rest, topic }
    : rest;
}
