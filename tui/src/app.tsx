// The editor as a `ui.app` window (opentui.nvim core): `:KeymapHelper edit` opens it with
// `args` = { root, template, analysis, plugin_root, timeout }. The title and the legend live in the
// window's border (AppWindow publishes the legend over RPC), colour mode comes from the core's
// theme (`app.theme.truecolor`), and "saved" is reported to Lua through the `saved` handler.
import { AppWindow, useApp } from "opentui-nvim/app";
import { useEffect, useMemo, useState } from "react";
import { createBridge, readSnapshot } from "./bridge.ts";
import type { Settings } from "./options.ts";
import { applyTokens } from "./palette.ts";
import type { Loaded, Missing, Snapshot } from "./types.ts";
import { App } from "./ui.tsx";

interface Args {
  root?: string;
  template?: string;
  analysis?: string;
  plugin_root?: string;
  timeout?: number;
}

function Editor({ args }: { args: Args }) {
  const app = useApp();
  const [legend, setLegend] = useState<Array<{ key: string; desc: string; priority?: number }>>([]);
  const [initial, setInitial] = useState<Loaded | Missing | null>(null);
  const [failure, setFailure] = useState<string | null>(null);
  const bridge = useMemo(() => {
    const inner = createBridge({ root: args.root, template: args.template, pluginRoot: args.plugin_root, timeout: args.timeout });
    return {
      ...inner,
      save: async (plan: Parameters<typeof inner.save>[0]) => {
        const r = await inner.save(plan);
        void app.call("saved", {}).catch(() => {});
        return r;
      },
    };
  }, [args.root, args.template, args.plugin_root, args.timeout, app]);
  const snapshot = useMemo<Snapshot | null>(() => {
    if (!args.analysis) return null;
    try {
      return readSnapshot(args.analysis);
    } catch {
      return null;
    }
  }, [args.analysis]);
  useEffect(() => {
    bridge.show().then(setInitial, (e: unknown) => setFailure(e instanceof Error ? e.message : String(e)));
  }, [bridge]);
  // The truecolor choice is the core's (theme.truecolor), not an app setting.
  const settings: Settings = { truecolor: app.theme.truecolor };
  // The colours follow the colorscheme: refill the palette before this render draws.
  applyTokens(app.theme.tokens);
  return (
    <AppWindow legend={legend} min={{ w: 60, h: 14 }}>
      {(inner) =>
        initial ? (
          <App
            initial={initial}
            bridge={bridge}
            snapshot={snapshot}
            settings={settings}
            onQuit={() => app.close("quit")}
            embedded={{ size: inner, truecolor: app.theme.truecolor, focused: app.focused, onLegend: setLegend }}
          />
        ) : (
          <text>{failure ?? "loading…"}</text>
        )
      }
    </AppWindow>
  );
}

export default function main(args: Args) {
  return <Editor args={args} />;
}
