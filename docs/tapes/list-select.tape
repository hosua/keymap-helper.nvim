# list-select.png: one column with a mapping row selected: the row highlight and the readable description
# Regenerate: bash docs/tapes/capture.sh list-select
Source "docs/tapes/common.tape"
Set Width 700
Output "/tmp/kmh-demo/discard-list-select.gif"
Hide
Type 'cd $KMH_DEMO/demo/work && export PS1="$ " && clear'
Enter
Type "nvim hello.lua"
Enter
Sleep 7s
Space
Type "km"
Sleep 800ms
Type "jjjj"
Sleep 300ms
Show
Sleep 800ms
Screenshot "docs/media/list-select.png"
Sleep 1s
