#
# REGISTRY: lib/prompt.sh
#
# Defines a unique, colorized, git-aware shell prompt (PS1)
# with privacy-focused truncation and individually-colored git-status indicators.
#

#
# TYPE_DEFINITIONS
#
# Truncates the username to the first and last letter, separated by asterisks.
_private_truncate_user() {
    local user_string="${USER:-$(id -un)}"
    if [ "${DOTFILES_PROMPT_PRIVACY:-true}" = "false" ] || [ "${#user_string}" -le 2 ]; then
        echo "$user_string"
        return
    fi
    local first_letter="${user_string:0:1}"
    local last_letter="${user_string: -1}"
    echo "${first_letter}**${last_letter}"
}

# Truncates the hostname to the first 3 and last letter, separated by asterisks.
_private_truncate_host() {
    local host_string="${HOSTNAME%%.*}"
    if [[ -z "$host_string" ]]; then host_string=$(hostname -s 2>/dev/null || echo "host"); fi
    if [ "${DOTFILES_PROMPT_PRIVACY:-true}" = "false" ] || [ "${#host_string}" -le 4 ]; then
        echo "$host_string"
        return
    fi
    local first_three="${host_string:0:3}"
    local last_letter="${host_string: -1}"
    echo "${first_three}**${last_letter}"
}


# Gets a comprehensive, individually-colorized git status.
_private_prompt_git_info() {
    # rev-parse also succeeds in bare repositories and inside .git.
    local repo git_dir
    repo=$(git rev-parse --is-inside-work-tree --git-dir 2>/dev/null) || return 1
    [[ "$repo" == true$'\n'* ]] || return 1
    git_dir="${repo#*$'\n'}"

    # Define colors here, wrapped for PS1 compatibility
    local c_reset='\[\e[0m\]'
    local c_bold_red='\[\e[1;31m\]'
    local c_red='\[\e[31m\]'
    local c_green='\[\e[32m\]'
    local c_yellow='\[\e[33m\]'
    local c_cyan='\[\e[36m\]'
    local c_magenta='\[\e[35m\]'

    # --- Git Action Status (Merge / Rebase / Cherry-pick) ---
    local git_action=''
    if [ -f "$git_dir/MERGE_HEAD" ]; then
        git_action="${c_bold_red}|MERGE${c_reset}"
    elif [ -d "$git_dir/rebase-merge" ] || [ -d "$git_dir/rebase-apply" ]; then
        git_action="${c_bold_red}|REBASE${c_reset}"
    elif [ -f "$git_dir/CHERRY_PICK_HEAD" ]; then
        git_action="${c_bold_red}|CHERRY-PICK${c_reset}"
    fi

    # Keep the headers and one example of each status. Reading every path in
    # Bash makes the prompt slow in a large, dirty work tree.
    local line oid='' branch_name='' remote_status='' stash_status=''
    local staged='' unstaged='' untracked=''
    while IFS= read -r line; do
        case "$line" in
            '# branch.oid '*) oid=${line##* } ;;
            '# branch.head '*) branch_name=${line##* } ;;
            '# branch.ab +0 -0') ;;
            '# branch.ab +0 -'*) remote_status="${c_red}<${c_reset}" ;;
            '# branch.ab '*" -0") remote_status="${c_green}>${c_reset}" ;;
            '# branch.ab '*) remote_status="${c_bold_red}<>${c_reset}" ;;
            '# stash '*) stash_status="${c_magenta}\$${c_reset}" ;;
            [12u]' '*)
                # The two status letters describe the index and work tree.
                if [[ ${line:2:1} != . ]]; then staged="${c_green}+${c_reset}"; fi
                if [[ ${line:3:1} != . ]]; then unstaged="${c_yellow}*${c_reset}"; fi
                ;;
            '? '*) untracked="${c_red}?${c_reset}" ;;
        esac
    done < <(
        git --no-optional-locks status --porcelain=v2 --branch --show-stash \
            --untracked-files=normal --ignore-submodules=all 2>/dev/null |
            LC_ALL=C awk '
                $1 == "#" { print }
                $1 == "?" && !untracked++ { print "? " }
                $1 ~ /^[12u]$/ && !seen[$2]++ { print $1, $2 }
            '
    )

    [[ -n "$branch_name" ]] || return 1
    if [[ "$branch_name" == "(detached)" ]]; then branch_name=${oid:0:7}; fi
    local final_status="${remote_status}${stash_status}${staged}${unstaged}${untracked}"

    if [ -n "$final_status" ]; then
        echo " on ${c_cyan}${branch_name}${c_reset}${git_action} ${final_status}"
    else
        echo " on ${c_cyan}${branch_name}${c_reset}${git_action}"
    fi
}

#
# IMPLEMENTATION
#
# Builds and exports the primary shell prompt (PS1).
#
_private_build_prompt() {
    local last_exit_code="$?"
    local prompt_symbol

    # ANSI color escape sequences.
    local c_reset='\[\e[0m\]'
    local c_bold='\[\e[1m\]'
    local c_blue='\[\e[34m\]'
    local c_cyan='\[\e[36m\]'
    local c_red='\[\e[31m\]'
    local c_green='\[\e[32m\]' # For host color

    # Determine user color
    local user_color
    if [ "$EUID" -eq 0 ]; then user_color="${c_red}"; else user_color="${c_blue}"; fi
    # Determine host color
    local host_color
    if [ -n "$SSH_TTY" ]; then host_color="${c_bold}${c_cyan}"; else host_color="${c_green}"; fi

    # Determine prompt symbol color based on last exit code
    if [ "$last_exit_code" -eq 0 ]; then prompt_symbol="\$"; else prompt_symbol="${c_red}\$${c_reset}"; fi

    # Get truncated and git info
    local truncated_user=$(_private_truncate_user)
    local truncated_host=$(_private_truncate_host)
    local git_info=$(_private_prompt_git_info)

    # Set terminal window title to user@host: folder.
    PS1="\[\033]0;\u@\h: \W\007\]"

    # Build the prompt line
    PS1+="${user_color}${truncated_user}${c_reset}@${host_color}${truncated_host}${c_reset}"
    PS1+=":${c_blue}\W${c_reset}" # Current folder name
    # git_info now contains its own colors, so we don't add any here.
    if [ -n "$git_info" ]; then
        PS1+="${git_info}"
    fi
    PS1+=" ${prompt_symbol} "

    export PS1
}

# Chain into PROMPT_COMMAND without overwriting existing entries (e.g., history sync).
if [[ "${PROMPT_COMMAND:-}" != *"_private_build_prompt"* ]]; then
    PROMPT_COMMAND="_private_build_prompt${PROMPT_COMMAND:+; $PROMPT_COMMAND}"
fi
