import assert from "node:assert/strict";
import test from "node:test";

import {
  selectHierarchyDetections,
  selectLegacyDetections,
} from "./detection_ranking.ts";

const names = (words: unknown[]) =>
  words.map((item) => (item as { word: string }).word);

const chairs = [
  { word: "chair", id: "d1", kind: "object", box_2d: [0, 0, 50, 50] },
  { word: "lamp", id: "d2", kind: "object", box_2d: [0, 0, 300, 100] },
  { word: "Chair", id: "d3", kind: "object", box_2d: [100, 100, 900, 700] },
];

test("legacy ranking reads the model's box_2d, largest object first", () => {
  const { words, metrics } = selectLegacyDetections(chairs, 12);
  assert.deepEqual(names(words), ["Chair", "lamp"]);
  assert.equal(metrics.inputCount, 3);
  assert.equal(metrics.selectedCount, 2);
  assert.deepEqual(names(selectLegacyDetections(chairs, 1).words), ["Chair"]);
});

test("hierarchy ranking keeps the largest of two equal words in answer order", () => {
  const { words } = selectHierarchyDetections(chairs, 12);
  assert.deepEqual(
    words.map((item) => (item as { id: string }).id),
    ["d2", "d3"],
  );
});
