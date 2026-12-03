# list-two.png: wide screen (about 200 columns): two newspaper columns, intro full width, groups unsplit
# Regenerate: bash docs/tapes/capture.sh list-two
Source "docs/tapes/common.tape"
Set Width 1700
Output "/tmp/kmh-demo/discard-list-two.gif"
Hide
Type 'cd $KMH_DEMO/demo/work && export PS1="$ " && clear'
Enter
Type "nvim hello.lua"
Enter
Sleep 7s
Space
Type "km"
Sleep 800ms
Type "jjJ"
Sleep 300ms
Show
Sleep 800ms
Screenshot "docs/media/list-two.png"
Sleep 1s
