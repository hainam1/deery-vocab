import assert from "node:assert/strict";
import test from "node:test";

import {
  describeScanFocus,
  describeWordTopic,
  readScanTopic,
  withKnownTopic,
  WORD_TOPIC_IDS,
} from "./scan_topic.ts";

test("only a known scan topic is used; older apps send none", () => {
  assert.equal(readScanTopic("food"), "food");
  for (const value of [undefined, null, "", "Food", "toString", 1, ["food"]]) {
    assert.equal(readScanTopic(value), null);
  }
});

test("a chosen topic leads the prompt and never invents things", () => {
  const food = describeScanFocus("food");
  assert.match(food, /every ingredient/);
  assert.match(food, /Name only food that can be seen/);
  assert.match(food, /shows nothing of this kind, return its clearest objects/);
  assert.match(describeScanFocus("vehicle"), /handlebar/);
  assert.doesNotMatch(describeScanFocus("vehicle"), /every ingredient/);
});

test("without a topic food and close views get their parts, rooms do not", () => {
  const auto = describeScanFocus(null);
  assert.match(auto, /Mainly food or a drink: .*every ingredient/);
  assert.match(auto, /Anything else, .*complete objects, not their parts/);
});

test("the album topics are asked for and anything else is dropped", () => {
  for (const topic of WORD_TOPIC_IDS) {
    assert.ok(describeWordTopic().includes("`" + topic + "`"));
    assert.deepEqual(withKnownTopic({ word: "x", topic }), {
      word: "x",
      topic,
    });
  }
  for (const topic of ["vehicle", "toString", null, 3]) {
    assert.deepEqual(withKnownTopic({ word: "x", topic }), { word: "x" });
  }
  assert.equal(withKnownTopic(null), null);
});
