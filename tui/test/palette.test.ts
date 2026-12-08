import { afterAll, expect, test } from "bun:test";
import type { Row } from "opentui-nvim/rows";
import { DEFAULT_TOKENS } from "opentui-nvim/theme";
import { applyTokens, C, CATEGORY_COLORS, coalesce, contrast, legible, modeColor, resetTokens } from "../src/palette.ts";
import { priorityOf } from "../src/rows.ts";

// catppuccin (dark), ashes (dark, low contrast) and one_light, as the tokens the core resolves for them.
const THEMES = {
  catppuccin: {
    ...DEFAULT_TOKENS,
    bg: "#1e1e2e",
    fg: "#cdd6f4",
    dim: "#6c7086",
    desc: "#7f849c",
    select_bg: "#313244",
    key: "#89dceb",
    match: "#94e2d5",
    info: "#89b4fa",
    ok: "#a6e3a1",
    warn: "#f9e2af",
    danger: "#f38ba8",
    mode: "#fab387",
    hunk: "#cba6f7",
    bullet: "#94e2d5",
  },
  ashes: {
    ...DEFAULT_TOKENS,
    bg: "#1c2023",
    fg: "#c7ccd1",
    dim: "#747c84",
    desc: "#899096",
    select_bg: "#393f45",
    key: "#95c7ae",
    match: "#95c7ae",
    info: "#ae95c7",
    ok: "#95c7ae",
    warn: "#c7c795",
    danger: "#c79595",
    mode: "#c7ae95",
    hunk: "#ae95c7",
    bullet: "#95aec7",
  },
  one_light: {
    ...DEFAULT_TOKENS,
    bg: "#fafafa",
    fg: "#383a42",
    dim: "#a0a1a7",
    desc: "#696c77",
    select_bg: "#e5e5e6",
    key: "#0184bc",
    match: "#0184bc",
    info: "#4078f2",
    ok: "#50a14f",
    warn: "#c18401",
    danger: "#e45649",
    mode: "#986801",
    hunk: "#a626a4",
    bullet: "#0997b3",
  },
};

for (const [name, tokens] of Object.entries(THEMES)) {
  test(`${name}: every foreground reads at 4.5:1 on every pane background`, () => {
    applyTokens(tokens);
    const bgs = [C.page, C.left, C.mid, C.right, C.bar, C.cursorFocus];
    const fgs = [
      C.text,
      C.grey,
      C.dim,
      C.error,
      C.warn,
      C.ok,
      C.info,
      C.key,
      C.match,
      ...CATEGORY_COLORS,
      ..."nivxsotcl".split("").map(modeColor),
    ];
    for (const f of fgs) for (const b of bgs) expect(contrast(f, b)).toBeGreaterThanOrEqual(4.5);
  });
}

for (const [name, tokens] of Object.entries(THEMES)) {
  test(`${name}: the selection band takes select_fg and any segment is legible`, () => {
    applyTokens(tokens);
    const [sel] = legible([{ t: "x", fg: "#808080", bg: C.cursorFocus }]);
    expect(sel?.fg).toBeDefined();
    expect(contrast(sel?.fg as string, C.cursorFocus)).toBeGreaterThanOrEqual(4.5);
    const [any] = legible([{ t: "x", fg: "#101010", bg: "#2a2a35" }]);
    expect(contrast(any?.fg as string, "#2a2a35")).toBeGreaterThanOrEqual(4.5);
  });
}

test("narrow window legend keeps save, undo and move", () => {
  expect(priorityOf("w", 5)).toBe(0);
  expect(priorityOf("u ^r", 4)).toBe(0);
  expect(priorityOf("m", 3)).toBeGreaterThan(0);
});

afterAll(resetTokens);

test("coalesce merges neighbours that paint the same cells and drops empty pieces", () => {
  const row: Row = [
    { t: "ab", fg: "#111111" },
    { t: "", fg: "#222222" },
    { t: "cd", fg: "#111111" },
    { t: " ", fg: "#111111", bg: "#000000" },
    { t: "e", fg: "#111111", bg: "#000000", bold: true },
    { t: "f", fg: "#111111", bg: "#000000", bold: true },
    { t: "g", fg: "#111111", bg: "#000000", bold: false },
  ];
  expect(coalesce(row)).toEqual([
    { t: "abcd", fg: "#111111" },
    { t: " ", fg: "#111111", bg: "#000000" },
    { t: "ef", fg: "#111111", bg: "#000000", bold: true },
    { t: "g", fg: "#111111", bg: "#000000", bold: false },
  ]);
  // the text and the cell count do not change
  const text = (r: Row) => r.map((g) => g.t).join("");
  expect(text(coalesce(row))).toBe(text(row));
});

test("legible hands out rows with no two neighbouring segments of the same look, themed or not", () => {
  const row = [
    { t: "x", fg: "#123456" },
    { t: "y", fg: "#123456" },
    { t: "z", fg: "#654321", bg: "#101010" },
  ];
  expect(legible(row).length).toBe(2);
  applyTokens(THEMES.catppuccin);
  expect(legible(row).length).toBe(2);
  resetTokens();
});
