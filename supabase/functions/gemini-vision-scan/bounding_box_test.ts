import assert from "node:assert/strict";
import test from "node:test";

import {
  DEFAULT_BOUNDING_BOX_RATIO,
  normalizeBoundingBox,
  readObjectPoint,
  shrinkBoundingBox,
} from "./bounding_box.ts";

test("reads the object's own point as [y, x] when it lies in the box", () => {
  const box = { x: 100, y: 200, w: 300, h: 400 };
  assert.deepEqual(readObjectPoint({ point: [250, 120] }, box), {
    x: 120,
    y: 250,
  });
  assert.deepEqual(readObjectPoint({ point: [[600, 399.6]] }, box), {
    x: 400,
    y: 600,
  });
  for (
    const point of [
      undefined,
      null,
      [],
      [250],
      [250, 120, 1],
      ["250", 120],
      [NaN, 120],
      // Swapped into [x, y], so it falls outside this object.
      [120, 250],
      { x: 120, y: 250 },
    ]
  ) {
    assert.equal(readObjectPoint({ point }, box), null);
  }
  assert.equal(readObjectPoint(null, box), null);
});

test("shrinks both dimensions by the default ratio while preserving center", () => {
  assert.equal(DEFAULT_BOUNDING_BOX_RATIO, 0.25);
  assert.deepEqual(
    shrinkBoundingBox({ x: 100, y: 200, w: 400, h: 200 }),
    { x: 250, y: 275, w: 100, h: 50 },
  );
});

test("shrinks a full-image box to the centered middle area", () => {
  assert.deepEqual(
    shrinkBoundingBox({ x: 0, y: 0, w: 1000, h: 1000 }),
    { x: 375, y: 375, w: 250, h: 250 },
  );
});

test("keeps a box touching the bottom-right edges within image bounds", () => {
  assert.deepEqual(
    shrinkBoundingBox({ x: 900, y: 800, w: 100, h: 200 }),
    { x: 938, y: 875, w: 25, h: 50 },
  );
});

test("keeps the minimum one-unit size for a tiny edge object", () => {
  assert.deepEqual(
    shrinkBoundingBox({ x: 999, y: 999, w: 1, h: 1 }),
    { x: 999, y: 999, w: 1, h: 1 },
  );
});

test("supports a custom ratio without changing the default", () => {
  assert.deepEqual(
    shrinkBoundingBox({ x: 100, y: 100, w: 400, h: 200 }, 0.5),
    { x: 200, y: 150, w: 200, h: 100 },
  );
});

test("clamps a malformed full box before shrinking it", () => {
  assert.deepEqual(
    shrinkBoundingBox({ x: 950, y: 950, w: 100, h: 100 }),
    { x: 969, y: 969, w: 13, h: 13 },
  );
});

test("rejects ratios outside the shrink range", () => {
  assert.throws(() => shrinkBoundingBox({ x: 0, y: 0, w: 10, h: 10 }, 0));
  assert.throws(() => shrinkBoundingBox({ x: 0, y: 0, w: 10, h: 10 }, 1.1));
});

test("unwraps a box the model nested one level too deep", () => {
  assert.deepEqual(
    normalizeBoundingBox({ box_2d: [[127, 169, 824, 876]] }),
    { x: 169, y: 127, w: 707, h: 697 },
  );
});

test("rejects a box with missing or non-numeric edges", () => {
  assert.equal(normalizeBoundingBox({ box_2d: [1, 2, 3] }), null);
  assert.equal(normalizeBoundingBox({ box_2d: [1, 2, null, 4] }), null);
  assert.equal(normalizeBoundingBox({ box_2d: [[]] }), null);
});
