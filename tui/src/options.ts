// The options screen's rows. The truecolor row is shared; an app-specific option means
// adding a row here and a field to Settings.
import { type OptionRow, TRUECOLOR_ROW, type TruecolorSettings } from "opentui-nvim/options";

export type Settings = TruecolorSettings;

export const OPTIONS: readonly OptionRow<Settings>[] = [TRUECOLOR_ROW];
