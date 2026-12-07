import { expect, test } from "bun:test";
import { layout } from "../src/layout.ts";

test("embedded layout reserves no legend rows (the window border holds the legend)", () => {
  const size = { w: 100, h: 30 };
  const plain = layout(size);
  const emb = layout(size, true);
  expect(emb.legendRows).toBe(0);
  expect(emb.paneH).toBe(plain.paneH + plain.legendRows);
});
