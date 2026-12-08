// The editor's colours. Standalone (a plain terminal, the tests) it is the library's dark palette;
// inside Neovim `useTheme` below swaps in the core's theme tokens (`app.theme.tokens`), so the editor
// follows the colorscheme. Every foreground is lifted to WCAG contrast >= MIN_CONTRAST on the
// backgrounds it is drawn on. `C` is one mutable object so rows.ts stays a set of pure functions
// of the state: it is refilled before each render, never during one.
import { C as BASE, CATEGORY_COLORS as BASE_CATS, levelColor as baseLevel, modeColor as baseMode } from "opentui-nvim/palette";
import type { Row } from "opentui-nvim/rows";
import type { Tokens } from "opentui-nvim/theme";

export const MIN_CONTRAST = 4.5;

export const C: { -readonly [K in keyof typeof BASE]: string } = { ...BASE };
export const CATEGORY_COLORS: string[] = [...BASE_CATS];
let MODES: Record<string, string> | null = null;
let SEL_FG: string | null = null;

const rgb = (h: string): [number, number, number] =>
  [1, 3, 5].map((i) => Number.parseInt(h.slice(i, i + 2), 16)) as [number, number, number];
const hex = (v: number[]) =>
  `#${v
    .map((x) =>
      Math.round(Math.max(0, Math.min(255, x)))
        .toString(16)
        .padStart(2, "0"),
    )
    .join("")}`;
export const mix = (a: string, b: string, t: number): string => {
  const x = rgb(a);
  const y = rgb(b);
  return hex(x.map((v, i) => v + ((y[i] as number) - v) * t));
};
const lum = (h: string) => {
  const [r, g, b] = rgb(h).map((v) => {
    const s = v / 255;
    return s <= 0.03928 ? s / 12.92 : ((s + 0.055) / 1.055) ** 2.4;
  }) as [number, number, number];
  return 0.2126 * r + 0.7152 * g + 0.0722 * b;
};
export const contrast = (a: string, b: string): number => {
  const [hi, lo] = [lum(a), lum(b)].sort((p, q) => q - p) as [number, number];
  return (hi + 0.05) / (lo + 0.05);
};

/** Move `fg` away from the backgrounds (towards `pole`) until it reads on all of them. */
export function ensure(fg: string, bgs: string[], pole: string, min = MIN_CONTRAST): string {
  const worst = (c: string) => Math.min(...bgs.map((b) => contrast(c, b)));
  let out = fg;
  for (let t = 0; worst(out) < min && t < 1; ) {
    t += 0.1;
    out = mix(fg, pole, Math.min(t, 1));
  }
  return out;
}

/** Fill `C`, the category and mode colours from the core's tokens. */
export function applyTokens(t: Tokens): void {
  const dark = lum(t.bg) < 0.4;
  const pole = dark ? "#ffffff" : "#000000";
  const strong = (c: string) => c;
  const bgs = {
    page: t.bg,
    left: mix(t.bg, t.fg, 0.04),
    mid: t.bg,
    right: mix(t.bg, t.fg, 0.07),
    bar: mix(t.bg, t.fg, 0.1),
  };
  SEL_FG = t.select_fg;
  const cursorBlur = mix(t.bg, t.select_bg, 0.55);
  const all = [...new Set([...Object.values(bgs), t.select_bg, cursorBlur])];
  const on = (c: string) => ensure(strong(c), all, pole);
  Object.assign(C, bgs, {
    cursorFocus: t.select_bg,
    cursorBlur: mix(t.bg, t.select_bg, 0.55),
    range: mix(t.bg, t.info, 0.18),
    text: on(t.fg),
    grey: on(t.desc),
    dim: on(mix(t.dim, t.fg, 0.35)),
    error: on(t.danger),
    danger: on(t.danger),
    warn: on(t.warn),
    ok: on(t.ok),
    info: on(t.info),
    key: on(t.key),
    match: on(t.match),
  });
  // the page colour is also the text colour on badges (`fg: C.page, bg: C.warn`): same ratio as above
  const spread = [t.info, t.ok, t.section, t.mode, t.warn, t.key, t.danger, t.change, t.add, t.hunk, t.bullet, t.title];
  CATEGORY_COLORS.length = 0;
  for (let i = 0; i < 12; i++) CATEGORY_COLORS.push(on(spread[i % spread.length] as string));
  MODES = {
    n: on(t.info),
    i: on(t.ok),
    v: on(t.hunk),
    x: on(t.hunk),
    s: on(t.hunk),
    o: on(t.mode),
    t: on(t.bullet),
    c: on(t.danger),
    l: on(t.warn),
  };
}

export const modeColor = (m: string): string => (MODES ? (MODES[m] ?? C.grey) : baseMode(m));
export const levelColor = (l: "info" | "ok" | "warn" | "error" | "dim"): string =>
  MODES ? (l === "ok" ? C.ok : l === "warn" ? C.warn : l === "error" ? C.error : l === "dim" ? C.dim : C.info) : baseLevel(l);

/** Back to the standalone palette (tests). */
export function resetTokens(): void {
  Object.assign(C, BASE);
  CATEGORY_COLORS.length = 0;
  CATEGORY_COLORS.push(...BASE_CATS);
  MODES = null;
  SEL_FG = null;
}

/**
 * Merge neighbouring segments that look the same and drop empty ones. The renderer keeps one
 * text node (and a native style run) per segment, and a row is drawn from many short pieces
 * (padding, separators, a key and its gap), so a full screen costs a few MB more than it needs.
 * The painted cells are identical.
 */
export function coalesce(row: Row): Row {
  const out: Row = [];
  for (const seg of row) {
    if (seg.t === "") continue;
    const last = out[out.length - 1];
    if (
      last &&
      last.fg === seg.fg &&
      last.bg === seg.bg &&
      !last.bold === !seg.bold &&
      !last.italic === !seg.italic &&
      !last.underline === !seg.underline
    ) {
      out[out.length - 1] = { ...last, t: last.t + seg.t, meaning: last.meaning || seg.meaning };
    } else {
      out.push(seg);
    }
  }
  return out;
}

/**
 * Last word on legibility: with a theme applied, every segment that sets a background gets a
 * foreground that reads on it (the selection band takes the theme's `select_fg`; anything else
 * that is still under 4.5:1 is moved towards the readable pole). Standalone rows keep their colours.
 * Either way the row leaves with as few segments as draw the same cells (see `coalesce`).
 */
export function legible(row: Row): Row {
  if (!MODES) return coalesce(row);
  return coalesce(
    row.map((seg) => {
      if (!seg.bg) return seg;
      const fg = seg.fg ?? C.text;
      const pole = contrast("#ffffff", seg.bg) >= contrast("#000000", seg.bg) ? "#ffffff" : "#000000";
      if (seg.bg === C.cursorFocus && SEL_FG) return { ...seg, fg: ensure(SEL_FG, [seg.bg], pole) };
      if (contrast(fg, seg.bg) >= MIN_CONTRAST) return seg;
      return { ...seg, fg: ensure(fg, [seg.bg], pole) };
    }),
  );
}
export const legibleRows = (rows: Row[]): Row[] => rows.map(legible);
