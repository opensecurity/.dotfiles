#
# REGISTRY: lib/cmdcolor.sh
#
# Provides command-not-found handling with colored output and suggestions.
#

# ============================================================================
#  Command-Not-Found Handler
# ============================================================================
# Bash calls this function when a command is not found.
# Provides a clear, colored error with suggestions.
command_not_found_handle() {
    local cmd="$1"
    # Red error message with the failed command highlighted.
    printf '\e[38;5;203m%s\e[0m: command not found\n' "$cmd" >&2

    # If the command-not-found package handler exists, call it for
    # install suggestions (apt, dnf, etc.). This is lightweight because
    # it only runs on actual errors, not on every keystroke.
    if [ -x /usr/lib/command-not-found ]; then
        /usr/lib/command-not-found -- "$cmd" 2>/dev/null
    elif [ -x /usr/share/doc/pkgfile/command-not-found.bash ]; then
        /usr/share/doc/pkgfile/command-not-found.bash "$cmd" 2>/dev/null
    fi

    return 127
}
