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
