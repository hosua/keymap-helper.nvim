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
