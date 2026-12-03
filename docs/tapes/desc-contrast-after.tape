# desc-contrast-after.png: the list on a theme with a dim Comment, guard on (default 4.5).
# Regenerate: vhs docs/tapes/desc-contrast-after.tape   (from the repo root)
Source "docs/tapes/common.tape"
Set Width 1100
Output "/tmp/kmh-contrast-after.gif"
Hide
Type 'export PS1="$ " KMH_CONTRAST=on && clear'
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
Screenshot "docs/media/desc-contrast-after.png"
Sleep 500ms
