// The keymap editor's own mode legends. The generic ones (PICKER, INPUT, YES_NO, OPTIONS,
// ANY_KEY), the column layout and the footer helpers come from opentui-nvim/legend.
import { footerFit as fit, type LegendItem } from "opentui-nvim/legend";

export { footerItems, footerKey, footerWidth } from "opentui-nvim/legend";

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

/**
 * The entries of `items` that fit a float `cols` cells wide, keys written as icons: the shared
 * `footerFit` with this app's `DROP_ORDER`.
 */
export const footerFit = (items: readonly LegendItem[], cols: number): LegendItem[] => fit(items, cols, DROP_ORDER);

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
