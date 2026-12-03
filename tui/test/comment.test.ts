import { describe, expect, test } from "bun:test";
import { blockText, moveEntries } from "../src/doc.ts";
import { entryRows } from "../src/rows.ts";
import { haystack } from "../src/state.ts";
import { comment, doc, ids, loaded, map, press, start } from "./helpers.ts";

const withNote = () =>
  doc([map("a", "a"), comment("c1", ["NvChad puts <leader>h on a terminal,", "", "so it moved."]), map("b", "b")], ["nav"]);

describe("comment entries", () => {
  test("blockText writes the -- prefixes, a blank line as a bare --", () => {
    const e = comment("c", ["one", "", "two"]);
    expect(blockText(e)).toBe("-- one\n--\n-- two");
  });

  test("the search text of a comment is its first line", () => {
    const e = comment("c", ["find me", "later"]);
    expect(haystack(e, () => "Uncategorized")).toContain("find me");
  });

  test("a comment can be moved like a raw block, and keeps its fields", () => {
    const d = moveEntries(withNote(), new Set(["c1"]), "nav");
    const c = d.entries.find((e) => e.id === "c1");
    expect(c?.category).toBe("nav");
    expect(c?.kind).toBe("comment");
    expect(c?.lines).toEqual(["NvChad puts <leader>h on a terminal,", "", "so it moved."]);
  });

  test("a map's own comment moves with the map", () => {
    const d = doc([map("a", "a", "uncategorized", { comment: "-- why a" }), map("b", "b")], ["nav"]);
    const moved = moveEntries(d, new Set(["a"]), "nav");
    expect(moved.entries.find((e) => e.id === "a")?.comment).toBe("-- why a");
  });

  test("the list draws it as a note without crashing, and the keys move it", () => {
    let s = start(withNote());
    const rows = entryRows(s, { midW: 60, listRows: 10 } as never);
    expect(rows.length).toBeGreaterThan(0);
    // l focuses the entries, j j reaches the comment (a, c1), m picks a category.
    s = press(s, "l", "j", "m", "return").s;
    expect(ids(s, "nav")).toEqual(["c1"]);
    expect(loaded(s.h.present).status).toBe("ready");
  });

  test("it cannot be deleted from the entry list", () => {
    let s = start(withNote());
    s = press(s, "l", "j", "x").s;
    expect(s.ui.overlay?.kind).not.toBe("confirm");
    expect(s.h.present.entries.map((e) => e.id)).toContain("c1");
  });
});
