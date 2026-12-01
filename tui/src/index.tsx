// Entry point: opentui-nvim run tui/src/index.tsx -- --root=DIR [--template=FILE]

import { writeFileSync } from "node:fs";
import { createCliRenderer } from "@opentui/core";
import { createRoot } from "@opentui/react";
import { loadSettings, saveSettings } from "opentui-nvim/settings";
import { detectTruecolor, resolveTruecolor } from "opentui-nvim/truecolor";
import { help, parseArgs } from "./args.ts";
import { createBridge, readSnapshot } from "./bridge.ts";
import { App } from "./ui.tsx";

/** Names the settings file: `$XDG_STATE_HOME/<NVIM_APPNAME>/keymap-helper/tui.json`. */
const APP = "keymap-helper";

async function main(argv: string[]): Promise<number> {
  const parsed = parseArgs(argv);
  if (parsed.kind === "help") {
    process.stdout.write(help(process.stdout.isTTY === true && !process.env.NO_COLOR));
    return 0;
  }
  if (parsed.kind === "error") {
    process.stderr.write(`keymap-helper-tui: ${parsed.message}\ntry \`opentui-nvim run tui/src/index.tsx -- --help\`\n`);
    return 2;
  }
  if (!process.stdout.isTTY) {
    process.stderr.write("keymap-helper-tui: needs a terminal\n");
    return 2;
  }
  const { analysis, result, timeout, truecolor, ...rest } = parsed.args;
  const settings = {
    truecolor: resolveTruecolor({ flag: truecolor, saved: loadSettings(APP).truecolor, detected: detectTruecolor(process.env) }),
  };
  const inner = createBridge({ ...rest, timeout: timeout ? Number(timeout) : undefined });
  let saved = false;
  const bridge = {
    ...inner,
    save: async (plan: Parameters<typeof inner.save>[0]) => {
      const r = await inner.save(plan);
      saved = true;
      return r;
    },
  };
  let snapshot: ReturnType<typeof readSnapshot> | null = null;
  if (analysis) {
    try {
      snapshot = readSnapshot(analysis);
    } catch (e) {
      process.stderr.write(`keymap-helper-tui: ${e instanceof Error ? e.message : String(e)}\n`);
      return 1;
    }
  }
  let initial: Awaited<ReturnType<typeof bridge.show>>;
  try {
    initial = await bridge.show();
  } catch (e) {
    process.stderr.write(`keymap-helper-tui: ${e instanceof Error ? e.message : String(e)}\n`);
    return 1;
  }
  const renderer = await createCliRenderer({ exitOnCtrlC: false, useMouse: true });
  const done = new Promise<void>((resolve) => {
    renderer.once("destroy", () => resolve());
  });
  createRoot(renderer).render(
    <App
      initial={initial}
      bridge={bridge}
      snapshot={snapshot}
      settings={settings}
      onSettings={(s) => saveSettings(APP, { truecolor: s.truecolor })}
      onQuit={() => renderer.destroy()}
    />,
  );
  await done;
  if (result) writeFileSync(result, JSON.stringify({ saved }));
  return 0;
}

process.exit(await main(process.argv.slice(2)));
