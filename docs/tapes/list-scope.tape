# list-scope.png: cursor on the Git group title: its rows get the subtle scope background
# Regenerate: bash docs/tapes/capture.sh list-scope
Source "docs/tapes/common.tape"
Set Width 700
Output "/tmp/kmh-demo/discard-list-scope.gif"
Hide
Type 'cd $KMH_DEMO/demo/work && export PS1="$ " && clear'
Enter
Type "nvim hello.lua"
Enter
Sleep 7s
Space
Type "km"
Sleep 800ms
Type "jjJJ"
Sleep 300ms
Show
Sleep 800ms
Screenshot "docs/media/list-scope.png"
Sleep 1s
