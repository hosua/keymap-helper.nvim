// Command line of tui/src/index.tsx, as a pure function so it can be tested.
export interface Args {
  root?: string;
  template?: string;
  target?: string;
  /** Analysis snapshot handed over by `:KeymapHelper edit`; skips the scratch nvim. */
  analysis?: string;
  /** Where to write `{"saved": bool}` on exit, for `:KeymapHelper edit`. */
  result?: string;
  /** Seconds to wait for the analysis (default 30). */
  timeout?: string;
  /** Force 24-bit colour on or off; beats the saved choice and COLORTERM. */
  truecolor?: boolean;
}

export type Parsed = { kind: "run"; args: Args } | { kind: "help" } | { kind: "error"; message: string };

const FLAGS = new Map<string, Exclude<keyof Args, "truecolor">>([
  ["--root", "root"],
  ["--template", "template"],
  ["--target", "target"],
  ["--analysis", "analysis"],
  ["--result", "result"],
  ["--timeout", "timeout"],
]);

export function parseArgs(argv: string[]): Parsed {
  const args: Args = {};
  for (let i = 0; i < argv.length; i++) {
    const a = argv[i] as string;
    if (a === "-h" || a === "--help") return { kind: "help" };
    const eq = a.indexOf("=");
    const name = eq > 0 ? a.slice(0, eq) : a;
    if (name === "--truecolor") {
      const v = eq > 0 ? a.slice(eq + 1) : argv[++i];
      if (v !== "true" && v !== "false") return { kind: "error", message: "--truecolor needs true or false" };
      args.truecolor = v === "true";
      continue;
    }
    const key = FLAGS.get(name);
    if (!key) return { kind: "error", message: `unknown option ${a}` };
    const value = eq > 0 ? a.slice(eq + 1) : argv[++i];
    if (!value) return { kind: "error", message: `${name} needs a value` };
    args[key] = value;
  }
  return { kind: "run", args };
}

export function help(color: boolean): string {
  const b = (t: string) => (color ? `\x1b[1m${t}\x1b[0m` : t);
  return `${[
    b("USAGE"),
    "  $ opentui-nvim run tui/src/index.tsx -- [--root=DIR] [--template=FILE] [--target=FILE] [--analysis=FILE]",
    "      [--result=FILE] [--timeout=SECONDS] [--truecolor=true|false]",
    "",
    "sort the keymaps of a keymap-helper template into categories",
    "",
    b("OPTIONS"),
    "  --root=DIR        config root, relative paths resolve against it (default: stdpath config)",
    "  --template=FILE   template path (default: lua/mappings.template.json)",
    "  --target=FILE     mappings file (default: the template's target)",
    "  --analysis=FILE   analysis snapshot to use instead of starting a scratch nvim",
    '  --result=FILE     on exit, write {"saved": true|false} here',
    "  --timeout=SECONDS give up on the analysis after this long (default: 30)",
    "  --truecolor=BOOL  force 24-bit colour on or off, beats the saved choice (default: saved, else COLORTERM)",
    "  -h, --help        show this help",
    "",
    b("EXAMPLES"),
    "  $ opentui-nvim run tui/src/index.tsx -- --root=$HOME/.config/nvim",
    "  $ opentui-nvim run tui/src/index.tsx -- --root=/tmp/try --template=lua/maps.json",
    "  $ opentui-nvim run tui/src/index.tsx -- --truecolor=false",
  ].join("\n")}\n`;
}
