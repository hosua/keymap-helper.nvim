// The keymap editor's own mode legends. The generic ones (PICKER, INPUT, YES_NO, OPTIONS,
// ANY_KEY) and the column layout come from opentui-nvim/legend.
import type { LegendItem } from "opentui-nvim/legend";

export const NORMAL: LegendItem[] = [
  ["j k", "move"],
  ["h l", "pane"],
  ["gg G", "first, last"],
  ["^d ^u", "half page"],
  ["/ n N", "search"],
  ["space", "mark, next"],
  ["v", "mark"],
  ["V", "range"],
  ["A", "mark all"],
  ["esc", "clear marks"],
  ["m", "move to..."],
  ["c", "new category"],
  ["r", "rename"],
  ["d", "delete category"],
  ["J K", "reorder entry"],
  ["< >", "reorder category"],
  ["C", "category color"],
  ["u ^r", "undo, redo"],
  ["!", "conflicts only"],
  ["]c [c", "jump conflict"],
  ["o", "other entry"],
  ["x", "delete shadowed"],
  ["P", "swap winner"],
  ["D", "removed defs"],
  ["i", "preview import"],
  ["O", "options"],
  ["w", "save"],
  ["q", "quit"],
];

/**
 * The short set the float's footer shows in the normal mode. The whole NORMAL list is far
 * wider than one border line, so the rows inside the UI keep carrying it.
 */
export const NORMAL_FOOTER: LegendItem[] = [
  ["j k", "move"],
  ["h l", "pane"],
  ["space", "mark"],
  ["m", "move to..."],
  ["u ^r", "undo, redo"],
  ["w", "save"],
  ["O", "options"],
  ["q", "quit"],
];

const ICONS: Record<string, string> = { enter: "⏎", space: "␣", "S-enter": "⇧⏎", up: "↑", down: "↓", left: "←", right: "→" };

/** Key text for the footer: icons for Enter, Space and the arrows, never `<CR>` or `<Space>`. */
export function footerKey(key: string): string {
  return key
    .split(" ")
    .map((k) => ICONS[k] ?? k)
    .join(" ");
}

/** The items the float's footer shows for a legend: the same keys, written with icons. */
export const footerItems = (items: readonly LegendItem[]): LegendItem[] => items.map(([k, d]) => [footerKey(k), d]);

/**
 * Which legend entries the footer drops first when the float is narrow, by their key text as
 * listed in the mode legends (before icons). Entries not named here are dropped last, from the
 * end of the list backwards, and the last entry (quit, cancel, close) is never dropped.
 */
export const DROP_ORDER: readonly string[] = [
  "O",
  "u ^r",
  "up down",
  "^n ^p",
  "gg G",
  "/ n N",
  "h l",
  "space",
  "type",
  "m",
  "i",
  "w",
  "j k",
];

/** Display cells the float's footer needs: ` key desc  key desc ` (popup.nvim's footer). */
export function footerWidth(items: readonly LegendItem[]): number {
  if (items.length === 0) return 0;
  const cells = items.reduce((n, [k, d]) => n + Bun.stringWidth(k) + 1 + Bun.stringWidth(d), 0);
  return cells + 2 * (items.length - 1) + 2;
}

/**
 * The entries of `items` that fit a float `cols` cells wide, in their original order, with keys
 * written as icons. The footer line sits between the border corners with a cell of padding on
 * each side, so the budget is `cols - 4`. Entries go in `DROP_ORDER`; the last entry stays even
 * when nothing else fits. Pure.
 */
export function footerFit(items: readonly LegendItem[], cols: number): LegendItem[] {
  const budget = Math.max(0, cols - 4);
  const keep = items.length - 1;
  const order = [...DROP_ORDER.flatMap((k) => items.map((it, i) => (it[0] === k && i !== keep ? i : -1)).filter((i) => i >= 0))];
  for (let i = keep - 1; i >= 0; i--) if (!order.includes(i)) order.push(i);
  const shown = new Set(items.map((_, i) => i));
  const list = () => footerItems(items.filter((_, i) => shown.has(i)));
  for (const i of order) {
    if (footerWidth(list()) <= budget) break;
    shown.delete(i);
  }
  return list();
}

export const PREVIEW: LegendItem[] = [
  ["j k", "move"],
  ["h l", "pane"],
  ["gg G", "first, last"],
  ["/ n N", "search"],
  ["enter", "apply import"],
  ["i", "leave preview"],
  ["O", "options"],
  ["q", "quit"],
];

export const QUIT: LegendItem[] = [
  ["y", "discard and quit"],
  ["w", "save first"],
  ["n esc", "stay"],
];

export const MISSING: LegendItem[] = [
  ["y", "import, keep categories"],
  ["d", "import, all Uncategorized"],
  ["O", "options"],
  ["q", "quit"],
];

export const MISSING_NO_SOURCE: LegendItem[] = [
  ["O", "options"],
  ["q", "quit"],
];
