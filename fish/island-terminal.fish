# Shows long commands in the island: a running clock after 5 seconds, then a
# tick or a cross. Copy to ~/.config/fish/conf.d/ and open a new terminal.
status is-interactive; or return

# Interactive programs you'd be looking at anyway
set -g __island_skip nvim vim vi n micro nano less man ssh tmux t claude opencode codex htop btop top fzf yazi lazygit watch
set -g __island_seq (date +%s)

function __island_window
    hyprctl activewindow 2>/dev/null | string match -rg '^Window (\w+)'
end

function __island_preexec --on-event fish_preexec
    set -g __island_win (__island_window)
    set -g __island_seq (math $__island_seq + 1)
    set -l first (string split -n ' ' -- $argv[1])[1]
    contains -- "$first" $__island_skip; and return
    # In the background, so the command doesn't wait for it.
    # The command line can hold passwords, so it goes through a private file
    # (the runtime folder is yours alone), written by fish itself.
    string join ' ' -- (string split \n -- $argv[1]) | string sub -l 60 >$XDG_RUNTIME_DIR/island-term.$fish_pid.$__island_seq
    omarchy-shell -q island termStart $fish_pid $__island_seq &>/dev/null &
    disown 2>/dev/null
end

function __island_postexec --on-event fish_postexec
    set -l st $status
    # take the file back if the island has not already
    test -f $XDG_RUNTIME_DIR/island-term.$fish_pid.$__island_seq; and command rm -f $XDG_RUNTIME_DIR/island-term.$fish_pid.$__island_seq
    set -l first (string split -n ' ' -- $argv[1])[1]
    contains -- "$first" $__island_skip; and return
    set -l secs (math -s0 $CMD_DURATION / 1000)
    set -l took {$secs}s
    test $secs -ge 60; and set took (math -s0 $secs / 60)m(math $secs % 60)s
    test $secs -lt 5; and set took "" # too quick to announce
    set -l watching 0
    test (__island_window) = "$__island_win"; and set watching 1
    omarchy-shell -q island termEnd $fish_pid $__island_seq $st "$took" $watching &>/dev/null &
    disown 2>/dev/null
end

# Closing the shell mid-command leaves nothing behind.
function __island_exit --on-event fish_exit
    omarchy-shell -q island termEnd $fish_pid (math $__island_seq + 1) 0 "" 0 &>/dev/null
end
