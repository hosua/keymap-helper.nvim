import { afterEach, describe, expect, test } from "bun:test";
import { mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { loadSettings, saveSettings } from "opentui-nvim/settings";
import { settingsPath } from "opentui-nvim/truecolor";

// The file the editor saves to: the lib is generic, the app name is ours.
const APP = "keymap-helper";

describe("persistence", () => {
  let dir = "";
  afterEach(() => dir && rmSync(dir, { recursive: true, force: true }));
  const fresh = () => {
    dir = mkdtempSync(join(tmpdir(), "kh-settings-"));
    return { XDG_STATE_HOME: dir } as Record<string, string>;
  };
  test("the file lives in the nvim state dir of the plugin", () => {
    expect(settingsPath(APP, { XDG_STATE_HOME: "/s" })).toBe("/s/nvim/keymap-helper/tui.json");
    expect(settingsPath(APP, { XDG_STATE_HOME: "/s", NVIM_APPNAME: "mine" })).toBe("/s/mine/keymap-helper/tui.json");
    expect(settingsPath(APP, { HOME: "/h" })).toBe("/h/.local/state/nvim/keymap-helper/tui.json");
  });
  test("missing file loads as empty", () => {
    expect(loadSettings(APP, undefined, fresh())).toEqual({});
  });
  test("save then load round-trips and creates the folders", () => {
    const env = fresh();
    saveSettings(APP, { truecolor: false }, env);
    expect(loadSettings(APP, undefined, env)).toEqual({ truecolor: false });
    expect(JSON.parse(readFileSync(settingsPath(APP, env), "utf8"))).toEqual({ truecolor: false });
  });
  test("a corrupt file loads as empty instead of crashing", () => {
    const env = fresh();
    mkdirSync(join(dir, "nvim", "keymap-helper"), { recursive: true });
    writeFileSync(settingsPath(APP, env), "{nope");
    expect(loadSettings(APP, undefined, env)).toEqual({});
  });
  test("wrong types are dropped", () => {
    const env = fresh();
    mkdirSync(join(dir, "nvim", "keymap-helper"), { recursive: true });
    writeFileSync(settingsPath(APP, env), JSON.stringify({ truecolor: "yes" }));
    expect(loadSettings(APP, undefined, env)).toEqual({});
  });
});
