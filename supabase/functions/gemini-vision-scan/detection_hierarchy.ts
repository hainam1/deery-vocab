export const HIERARCHY_SCHEMA_VERSION = 2;
export const DETECTION_KINDS = ["object", "part", "unknown"] as const;

export type DetectionKind = typeof DETECTION_KINDS[number];

export interface HierarchyValidationMetrics {
  duplicateIdCount: number;
  normalizedRelationshipCount: number;
}

export interface NormalizedHierarchyResponse {
  response: Record<string, unknown> & {
    schema_version: typeof HIERARCHY_SCHEMA_VERSION;
    words: Record<string, unknown>[];
  };
  metrics: HierarchyValidationMetrics;
}

export class GeminiHierarchyShapeError extends Error {
  constructor(message: string) {
    super(message);
    this.name = "GeminiHierarchyShapeError";
  }
}

interface ParsedDetection {
  record: Record<string, unknown>;
  /** Null when the model left it out; a fallback ID is given later. */
  id: string | null;
  kind: DetectionKind;
  parentId: string | null;
}

/**
 * Only the learner's words matter to a scan, so a model answer that leaves out
 * hierarchy details is completed here instead of rejecting every word. The
 * result always follows version 2, whatever version number the model wrote.
 */
export function normalizeVersion2Hierarchy(
  value: unknown,
): NormalizedHierarchyResponse {
  if (!isRecord(value)) {
    throw new GeminiHierarchyShapeError("Response must be an object");
  }
  if (!Array.isArray(value.words)) {
    throw new GeminiHierarchyShapeError("words must be an array");
  }

  const parsedWords = value.words.filter(isRecord).map(parseDetectionShape);
  const idCounts = countIds(parsedWords);
  const ambiguousIds = new Set(
    [...idCounts.entries()]
      .filter(([, count]) => count > 1)
      .map(([id]) => id),
  );
  const usedIds = new Set<string>();
  let duplicateIdCount = 0;

  const uniqueWords = parsedWords.map((detection, index) => {
    let id = detection.id;
    if (id === null || usedIds.has(id)) {
      if (id !== null) duplicateIdCount++;
      id = nextFallbackId(index, usedIds);
    }
    usedIds.add(id);
    return { ...detection, id };
  });
  const kindById = new Map(
    uniqueWords.map((detection) => [detection.id, detection.kind]),
  );
  let normalizedRelationshipCount = 0;

  const words = uniqueWords.map((detection) => {
    const hasValidParent = detection.kind === "part" &&
      detection.parentId !== null &&
      detection.parentId !== detection.id &&
      !ambiguousIds.has(detection.parentId) &&
      kindById.get(detection.parentId) === "object";
    const hasValidNoParent = detection.kind !== "part" &&
      detection.parentId === null;

    if (hasValidParent || hasValidNoParent) {
      return {
        ...detection.record,
        id: detection.id,
        kind: detection.kind,
        parent_id: detection.parentId,
      };
    }

    normalizedRelationshipCount++;
    return {
      ...detection.record,
      id: detection.id,
      kind: "unknown",
      parent_id: null,
    };
  });

  return {
    response: {
      ...value,
      schema_version: HIERARCHY_SCHEMA_VERSION,
      words,
    },
    metrics: { duplicateIdCount, normalizedRelationshipCount },
  };
}

function parseDetectionShape(value: Record<string, unknown>): ParsedDetection {
  return {
    record: value,
    id: readId(value.id),
    kind: isDetectionKind(value.kind) ? value.kind : "unknown",
    parentId: readId(value.parent_id),
  };
}

function readId(value: unknown): string | null {
  return typeof value === "string" && value.trim() !== "" ? value.trim() : null;
}

function countIds(words: ParsedDetection[]): Map<string, number> {
  const counts = new Map<string, number>();
  for (const word of words) {
    if (word.id === null) continue;
    counts.set(word.id, (counts.get(word.id) ?? 0) + 1);
  }
  return counts;
}

function nextFallbackId(index: number, usedIds: Set<string>): string {
  let suffix = index + 1;
  let candidate = `server-d${suffix}`;
  while (usedIds.has(candidate)) {
    candidate = `server-d${++suffix}`;
  }
  return candidate;
}

function isDetectionKind(value: unknown): value is DetectionKind {
  return typeof value === "string" &&
    (DETECTION_KINDS as readonly string[]).includes(value);
}

function isRecord(value: unknown): value is Record<string, unknown> {
  return typeof value === "object" && value !== null && !Array.isArray(value);
}
