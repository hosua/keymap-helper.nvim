// Draws the state. Every row of text comes from rows.ts; this file only places
// rows inside OpenTUI boxes and turns key and mouse events into state events.
import { useKeyboard, useTerminalDimensions } from "@opentui/react";
import { keyName } from "opentui-nvim/keys";
import { scrollTop } from "opentui-nvim/layout";
import { publishLegend } from "opentui-nvim/legend";
import type { Row } from "opentui-nvim/rows";
import { paint } from "opentui-nvim/truecolor";
import { Line, Rows, TooSmall } from "opentui-nvim/ui";
import { useCallback, useEffect, useRef, useState } from "react";
import type { Bridge } from "./bridge.ts";
import { layout, MIN_H, MIN_W } from "./layout.ts";
import type { Settings } from "./options.ts";
import { C, legible, legibleRows } from "./palette.ts";
import {
  categoryRows,
  detailRows,
  entryRows,
  footerLegend,
  legendRows,
  messageRow,
  missingRows,
  paneHeader,
  popup,
  priorityOf,
  topBar,
  windowLegend,
} from "./rows.ts";
import { categoryAt, docOf, type Effect, type Event, entriesIn, init, type State, update } from "./state.ts";
import type { Loaded, Missing, Snapshot } from "./types.ts";

/** Run one side effect and report its outcome back to the state as an event. */
async function runEffect(fx: Effect, bridge: Bridge, send: (ev: Event) => void, onQuit: () => void, onSettings?: (s: Settings) => void) {
  try {
    if (fx.type === "quit") onQuit();
    else if (fx.type === "settings") onSettings?.(fx.settings);
    else if (fx.type === "analyze") {
      try {
        send({ type: "analyzed", snapshot: await bridge.analyze() });
      } catch (e) {
        send({ type: "analysis-failed", message: e instanceof Error ? e.message : String(e) });
      }
    } else if (fx.type === "preview") send({ type: "previewed", loaded: await bridge.preview(fx.keepHeaders) });
    else if (fx.type === "reload") send({ type: "loaded", loaded: (await bridge.show()) as Loaded });
    else if (fx.type === "import") {
      const text = await bridge.importTemplate(fx.keepHeaders);
      send({ type: "loaded", loaded: (await bridge.show()) as Loaded, note: { text, level: "ok" } });
    } else if (fx.type === "save") {
      const result = await bridge.save(fx.plan);
      send({ type: "saved", result, loaded: (await bridge.show()) as Loaded });
    }
  } catch (e) {
    send({ type: "failed", message: e instanceof Error ? e.message : String(e) });
  }
}

export interface AppProps {
  initial: Loaded | Missing;
  bridge: Bridge;
  onQuit: () => void;
  /** A ready analysis; without one the app asks the bridge for it. */
  snapshot?: Snapshot | null;
  /** Starting options; without them truecolor is on. */
  settings?: Settings;
  /** Called with the new options whenever one is changed, so the caller can save them. */
  onSettings?: (s: Settings) => void;
  /** Inside a ui.app window: the window's size, and a sink for the legend (it goes to the border). */
  embedded?: {
    size: { w: number; h: number };
    truecolor: boolean;
    focused: boolean;
    onLegend: (items: Array<{ key: string; desc: string; priority?: number }>) => void;
  };
}

/** The library's Popup, on the themed bar colour (its own box is fixed slate). */
function ThemedPopup(p: { rows: Row[]; width: number; term: { w: number; h: number }; title?: string; color?: string; tc: boolean }) {
  const color = paint(p.color ?? C.info, p.tc);
  return (
    <box
      position="absolute"
      left={Math.max(0, Math.floor((p.term.w - p.width) / 2))}
      top={Math.max(1, Math.floor((p.term.h - p.rows.length - 2) / 3))}
      width={p.width}
      height={p.rows.length + 2}
      border
      borderStyle="rounded"
      borderColor={color}
      title={p.title}
      titleColor={color}
      backgroundColor={paint(C.bar, p.tc)}
    >
      <Rows tc={p.tc} rows={p.rows} />
    </box>
  );
}

/** A pane's title bar in the theme's colours (the library's own uses its fixed slate bar). */
function ThemedHeader(p: { title: string; right?: string; width: number; active?: boolean; bg: string; tc: boolean }) {
  return <Line tc={p.tc} row={legible(paneHeader(p.title, p.right ?? "", p.width, p.active ?? true))} />;
}

export function App({ initial, bridge, onQuit, snapshot, settings, onSettings, embedded }: AppProps) {
  const term = useTerminalDimensions();
  const width = embedded ? embedded.size.w : term.width;
  const height = embedded ? embedded.size.h : term.height;
  const [state, setState] = useState<State>(() => init(initial, { w: width, h: height }, settings));
  const ref = useRef(state);

  const send = useCallback(
    (ev: Event) => {
      const [next, effects] = update(ref.current, ev);
      ref.current = next;
      setState(next);
      for (const fx of effects) void runEffect(fx, bridge, send, onQuit, onSettings);
    },
    [bridge, onQuit, onSettings],
  );

  useKeyboard((e) => {
    if (embedded && !embedded.focused) return;
    const key = keyName(e);
    // Inside the core's window colour mode is a core setting: the editor has no options screen.
    if (key && !(embedded && key === "O")) send({ type: "key", key });
  });

  useEffect(() => {
    send({ type: "resize", size: { w: width, h: height } });
  }, [width, height, send]);

  useEffect(() => {
    send(snapshot ? { type: "analyzed", snapshot } : { type: "analysis-start" });
  }, [snapshot, send]);

  // The lib's usePublishLegend hook would run on the lib checkout's own copy of React under
  // `bun test` (two copies, no dispatcher), so the effect lives here; the binary has one React.
  const footer = embedded ? windowLegend(state) : footerLegend(state, width);
  const footerKey = JSON.stringify(footer);
  // biome-ignore lint/correctness/useExhaustiveDependencies: `footerKey` is the content of `footer`
  useEffect(() => {
    if (embedded) embedded.onLegend(footer.map(([key, desc], i) => ({ key, desc, priority: priorityOf(key, i) })));
    else publishLegend(footer);
  }, [footerKey]);

  const analysing = state.analysis.status === "running";
  useEffect(() => {
    if (!analysing) return;
    const t = setInterval(() => send({ type: "tick" }), 120);
    return () => clearInterval(t);
  }, [analysing, send]);

  const size = { w: width, h: height };
  const tc = embedded ? embedded.truecolor : state.settings.truecolor;
  const px = (c: string) => paint(c, tc);
  if (width < MIN_W || height < MIN_H) return <TooSmall size={size} min={{ w: MIN_W, h: MIN_H }} tc={tc} />;
  const l = layout(size, !!embedded);
  const pop = popup(state, size);
  const top = <Line tc={tc} row={legible(topBar(state, width))} />;
  const bottom = (
    <>
      <Line tc={tc} row={legible(messageRow(state, width))} />
      {!embedded && <Rows tc={tc} rows={legendRows(state, width, l.legendRows)} />}
    </>
  );
  const popupBox = pop && (
    <ThemedPopup rows={legibleRows(pop.rows)} width={pop.width} term={size} title={pop.title} color={pop.color} tc={tc} />
  );

  if (state.screen === "missing") {
    return (
      <box flexDirection="column" width={width} height={height} backgroundColor={px(C.page)}>
        <Rows tc={tc} rows={legibleRows(missingRows(state, height, width))} />
        {!embedded && <Rows tc={tc} rows={legendRows(state, width, l.legendRows)} />}
        {popupBox}
      </box>
    );
  }

  const doc = docOf(state);
  const list = entriesIn(state);
  const cat = categoryAt(state);
  const catTop = scrollTop(state.ui.catIdx, doc.categories.length, l.listRows);
  const entTop = scrollTop(state.ui.entIdx, list.length, l.listRows);
  const wheel = (e: { scroll?: { direction?: string } }) => send({ type: "scroll", delta: e.scroll?.direction === "up" ? -1 : 1 });
  return (
    <box flexDirection="column" width={width} height={height} backgroundColor={px(C.page)}>
      {top}
      <box flexDirection="row" height={l.paneH} flexShrink={0}>
        <box flexDirection="column" width={l.leftW} height={l.paneH} flexShrink={0} backgroundColor={px(C.left)} onMouseScroll={wheel}>
          <ThemedHeader
            title="Categories"
            right={String(doc.categories.length)}
            width={l.leftW}
            active={state.ui.focus === "cats"}
            bg={C.left}
            tc={tc}
          />
          <Rows
            tc={tc}
            rows={legibleRows(categoryRows(state, l))}
            onClickRow={(i) => send({ type: "select", pane: "cats", index: catTop + i })}
          />
        </box>
        <box flexDirection="column" width={l.midW} height={l.paneH} flexShrink={0} backgroundColor={px(C.mid)} onMouseScroll={wheel}>
          <ThemedHeader
            title={cat?.title ?? ""}
            right={`${list.length ? state.ui.entIdx + 1 : 0}/${list.length}`}
            width={l.midW}
            active={state.ui.focus === "entries"}
            bg={C.mid}
            tc={tc}
          />
          <Rows
            tc={tc}
            rows={legibleRows(entryRows(state, l))}
            onClickRow={(i) => send({ type: "select", pane: "entries", index: entTop + i })}
          />
        </box>
        <box flexDirection="column" width={l.rightW} height={l.paneH} flexShrink={0} backgroundColor={px(C.right)}>
          <ThemedHeader title="Details" width={l.rightW} active={false} bg={C.right} tc={tc} />
          <Rows tc={tc} rows={legibleRows(detailRows(state, l))} />
        </box>
      </box>
      {bottom}
      {popupBox}
    </box>
  );
}
