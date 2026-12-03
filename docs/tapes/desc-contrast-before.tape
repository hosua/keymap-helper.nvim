# desc-contrast-before.png: the list on a theme with a dim Comment, guard off (ui.min_contrast = false).
# Regenerate: vhs docs/tapes/desc-contrast-before.tape   (from the repo root)
Source "docs/tapes/common.tape"
Set Width 1100
Output "/tmp/kmh-contrast-before.gif"
Hide
Type 'export PS1="$ " KMH_CONTRAST=off && clear'
Enter
Type "nvim --clean -u docs/tapes/contrast_init.lua"
Enter
Sleep 8s
Type ":KeymapHelper"
Enter
Sleep 800ms
Type "jjjj"
Sleep 400ms
Show
Sleep 600ms
Screenshot "docs/media/desc-contrast-before.png"
Sleep 500ms
