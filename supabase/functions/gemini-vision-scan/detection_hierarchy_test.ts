import assert from "node:assert/strict";
import test from "node:test";

import {
  GeminiHierarchyShapeError,
  normalizeVersion2Hierarchy,
} from "./detection_hierarchy.ts";

const summarize = (words: unknown[], extra = {}) =>
  normalizeVersion2Hierarchy({ schema_version: 2, words, ...extra })
    .response.words.map(({ word, id, kind, parent_id }) => [
      word,
      id,
      kind,
      parent_id,
    ]);

test("a complete answer keeps its objects and parts", () => {
  assert.deepEqual(
    summarize([
      { word: "desk", id: "d1", kind: "object", parent_id: null },
      { word: "drawer", id: "d2", kind: "part", parent_id: "d1" },
    ]),
    [["desk", "d1", "object", null], ["drawer", "d2", "part", "d1"]],
  );
});

test("words missing hierarchy details stay in the scan", () => {
  assert.deepEqual(
    summarize([
      { word: "desk", id: "d1", kind: "object", parent_id: null },
      { word: "lamp", id: "d2", kind: "object" },
      { word: "cup", kind: "object", parent_id: null },
      { word: "pen", id: "d4", parent_id: null },
      { word: "drawer", id: "d5", kind: "part" },
      { word: "book", id: " ", kind: "furniture", parent_id: 7 },
    ]),
    [
      ["desk", "d1", "object", null],
      ["lamp", "d2", "object", null],
      ["cup", "server-d3", "object", null],
      ["pen", "d4", "unknown", null],
      ["drawer", "d5", "unknown", null],
      ["book", "server-d6", "unknown", null],
    ],
  );
});

test("the answer follows version 2 whatever number the model wrote", () => {
  for (const schema_version of [undefined, 1, "2"]) {
    const { response } = normalizeVersion2Hierarchy({
      schema_version,
      words: [{ word: "cup", id: "d1", kind: "object", parent_id: null }],
    });
    assert.equal(response.schema_version, 2);
    assert.equal(response.words.length, 1);
  }
});

test("a word that is not an object is skipped and duplicate IDs are renamed", () => {
  const { response, metrics } = normalizeVersion2Hierarchy({
    schema_version: 2,
    words: [
      "cup",
      { word: "desk", id: "d1", kind: "object", parent_id: null },
      { word: "lamp", id: "d1", kind: "object", parent_id: null },
      { word: "drawer", id: "d3", kind: "part", parent_id: "d1" },
    ],
  });
  assert.deepEqual(
    response.words.map(({ word, id, kind }) => [word, id, kind]),
    [
      ["desk", "d1", "object"],
      ["lamp", "server-d2", "object"],
      // Which "d1" it belongs to is unknown.
      ["drawer", "d3", "unknown"],
    ],
  );
  assert.equal(metrics.duplicateIdCount, 1);
});

test("an answer without a word list is still rejected", () => {
  for (const value of [null, [], { schema_version: 2 }, { words: {} }]) {
    assert.throws(
      () => normalizeVersion2Hierarchy(value),
      GeminiHierarchyShapeError,
    );
  }
});
