import { describe, expect, test } from "bun:test";
import { ANY_KEY, INPUT, type LegendItem, OPTIONS, PICKER, YES_NO } from "opentui-nvim/legend";
import { footerFit, footerItems, footerWidth, MISSING, MISSING_NO_SOURCE, NORMAL, NORMAL_FOOTER, PREVIEW, QUIT } from "../src/legend.ts";
import { footerLegend } from "../src/rows.ts";
import { doc, map, start } from "./helpers.ts";

const MODES: Record<string, LegendItem[]> = {
  normal: NORMAL_FOOTER,
  preview: PREVIEW,
  picker: PICKER,
  input: INPUT,
  "yes/no": YES_NO,
  quit: QUIT,
  options: OPTIONS,
  "any key": ANY_KEY,
  missing: MISSING,
  "missing, no source": MISSING_NO_SOURCE,
};
const text = (items: readonly LegendItem[]) => items.map(([k, d]) => `${k} ${d}`).join("  ");

describe("footer legend fits the float", () => {
  for (const [mode, items] of Object.entries(MODES)) {
    for (const cols of [60, 80, 100, 160]) {
      test(`${mode} at ${cols} columns`, () => {
        const out = footerFit(items, cols);
        const all = footerItems(items);
        expect(footerWidth(out)).toBeLessThanOrEqual(cols - 4);
        // the last entry (quit, cancel, close) is always listed, and the order is kept
        expect(out.at(-1)).toEqual(all.at(-1) as LegendItem);
        let at = -1;
        for (const it of out) {
          const i = all.findIndex((a) => a[0] === it[0] && a[1] === it[1]);
          expect(i).toBeGreaterThan(at);
          at = i;
        }
        expect(text(out)).not.toMatch(/<CR>|<Space>/);
      });
    }
    test(`${mode}: everything is listed when there is room`, () => {
      expect(footerFit(items, 200)).toEqual(footerItems(items));
    });
  }

  test("the normal set is cut by priority, keeping move, save and quit longest", () => {
    expect(text(footerFit(NORMAL_FOOTER, 160))).toBe(
      "j k move  h l pane  ␣ mark  m move to...  u ^r undo, redo  w save  O options  q quit",
    );
    const at80 = text(footerFit(NORMAL_FOOTER, 80));
    expect(at80).toContain("j k move");
    expect(at80).toContain("w save");
    expect(at80.endsWith("q quit")).toBe(true);
    expect(footerFit(NORMAL_FOOTER, 18).map((i) => i[1])).toEqual(["quit"]);
  });

  test("every footer key is a key of the mode's full legend", () => {
    const keys = new Set(
      [...NORMAL, ...PREVIEW, ...PICKER, ...INPUT, ...YES_NO, ...QUIT, ...OPTIONS, ...ANY_KEY, ...MISSING].map((i) => i[0]),
    );
    const icon = (k: string) => footerItems([[k, ""]])[0]?.[0];
    const full = new Set([...keys].map((k) => icon(k)));
    for (const items of Object.values(MODES)) for (const [k] of footerFit(items, 80)) expect(full.has(k)).toBe(true);
  });

  test("footerLegend follows the width of the live state", () => {
    const s = start(doc([map("a", "a")], ["nav"]));
    expect(footerWidth(footerLegend(s, 80))).toBeLessThanOrEqual(76);
    expect(footerLegend(s, 160).length).toBeGreaterThan(footerLegend(s, 60).length);
  });
});
