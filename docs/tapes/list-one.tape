# list-one.png: narrow screen (about 80 columns): one column, cursor on the first selectable row after the intro
# Regenerate: bash docs/tapes/capture.sh list-one
Source "docs/tapes/common.tape"
Set Width 700
Output "/tmp/kmh-demo/discard-list-one.gif"
Hide
Type 'cd $KMH_DEMO/demo/work && export PS1="$ " && clear'
Enter
Type "nvim hello.lua"
Enter
Sleep 7s
Space
Type "km"
Sleep 800ms
Type "j"
Sleep 300ms
Show
Sleep 800ms
Screenshot "docs/media/list-one.png"
Sleep 1s
