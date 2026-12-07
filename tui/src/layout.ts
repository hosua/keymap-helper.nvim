import { clamp, type Size } from "opentui-nvim/layout";
import { grid } from "opentui-nvim/legend";
import { NORMAL } from "./legend.ts";

export type { Size };

export interface Layout {
  leftW: number;
  midW: number;
  rightW: number;
  /** Rows of the legend, fixed by the normal legend so panes do not jump when a prompt opens. */
  legendRows: number;
  /** Rows of each pane including its header row. */
  paneH: number;
  /** Rows available for list items. */
  listRows: number;
  tooSmall: boolean;
}

export const MIN_W = 60;
export const MIN_H = 14;

/** `embedded`: the legend lives in the window's border (ui.app), so the screen reserves no rows for it. */
export function layout(size: Size, embedded = false): Layout {
  const legendRows = embedded ? 0 : grid(NORMAL, size.w).rows;
  const paneH = Math.max(2, size.h - 2 - legendRows); // top bar and message line
  const leftW = clamp(Math.floor(size.w * 0.25), 20, 32);
  const rightW = clamp(Math.floor(size.w * 0.34), 24, 64);
  return {
    leftW,
    rightW,
    midW: size.w - leftW - rightW,
    legendRows,
    paneH,
    listRows: paneH - 1,
    tooSmall: size.w < MIN_W || size.h < MIN_H,
  };
}
