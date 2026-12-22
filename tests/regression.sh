#!/usr/bin/env bash
set -eo pipefail

project=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
scratch=$(mktemp -d)
trap 'command rm -r "$scratch" </dev/null' EXIT
trap 'echo "Regression check failed at line $LINENO" >&2' ERR
export HOME="$scratch/test home"
export HISTFILE="$HOME/.bash_history"
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE
dot="$HOME/.dotfiles"
backups="$HOME/.dotfiles_backup"
mkdir -p "$dot"
cp -R "$project"/{install.sh,uninstall.sh,root,lib} "$dot/"
cd "$HOME"

# Successful runs may warn about optional programs and intentionally skipped files.
run_script() {
    bash "$dot/$1" > "$scratch/installer.log" 2>&1 || {
        cat "$scratch/installer.log" >&2
        return 1
    }
}

# Round-trip regular files, relative links and dangling links. Do not overwrite
# files or links the user replaced after installing.
echo original > .bashrc
echo '# settings' > original
ln -s original .gitconfig
ln -s missing .inputrc
echo older > .bash_profile
run_script install.sh
run_script install.sh
[[ -L .bashrc && -f .hushlogin ]]
rm .bash_profile .gitignore_global
echo newer > .bash_profile
ln -s original .gitignore_global
run_script uninstall.sh
[[ ! -L .bashrc && $(cat .bashrc) == original ]]
[[ $(readlink .gitconfig) == original && $(readlink .inputrc) == missing ]]
[[ $(cat .bash_profile) == newer && $(readlink .gitignore_global) == original ]]
[[ $(cat original) == '# settings' && ! -e .hushlogin ]]

# A fresh install must not resurrect stale backups for absent paths.
rm .bashrc
touch .hushlogin
run_script install.sh
run_script uninstall.sh
[[ ! -e .bashrc && ! -L .bashrc && -f .hushlogin ]]

# Older installations have timestamped backups but no active records.
ln -s "$dot/root/bashrc" .bashrc
echo earlier > "$backups/.bashrc.backup.20990101-000000"
echo later > "$backups/.bashrc.backup.20990102-000000"
touch -t 200001010000 "$backups/.bashrc.backup.20990102-000000"
run_script uninstall.sh
[[ $(cat .bashrc) == later ]]

source "$dot/lib/history.sh"
history -s 'local entry'
if HISTFILE="$HOME/missing/history" hsync 2>/dev/null; then exit 1; fi
[[ $(history) == *'local entry'* ]]
history -a
printf '#1700000000\nother session\n' >> "$HISTFILE"
history -s 'second local entry'
hsync > sync-output
[[ ! -s sync-output && $(history) == *'other session'* ]]
[[ $(hs -n 1 LOCAL entry) == *second* ]]
if hs -n 2>/dev/null || hs -n invalid 2>/dev/null; then exit 1; fi

# Test the prompt against an actual work tree and its internal directory.
source "$dot/lib/prompt.sh"
git init -q repo
cd repo
echo first > tracked
git add tracked
echo second >> tracked
touch untracked
info=$(_private_prompt_git_info)
[[ "$info" == *'+'*'*'*'?'* ]]
cd .git
if _private_prompt_git_info > "$HOME/output" 2>&1; then exit 1; fi
[[ ! -s "$HOME/output" ]]
cd "$HOME"

# Simulate Helm and OpenSSL without contacting a server.
helm() { echo "$*"; }
openssl() {
    if [[ $1 == s_client ]]; then
        echo "$*"
    else
        cat
        echo "$*"
    fi
}
DOTFILES_OS=Linux
# Use Bash as a stand-in for ss so any injected options break the invocation.
hash -p "$BASH" ss
shopt -s expand_aliases
source "$dot/lib/aliases.sh"
source "$dot/lib/functions.sh"
source "$dot/lib/history.sh"
[[ $(type -t hs) == function && $(hsr chart) == 'search repo chart' ]]
[[ $(ss -c 'echo forwarded') == forwarded ]]
[[ $(sslexpiry example.test:443) == $'s_client -connect example.test:443\nx509 -noout -dates' ]]
[[ $(certsubj example.test:443) == $'s_client -connect example.test:443\nx509 -noout -subject -issuer' ]]
[[ $(certsan example.test:443) == $'s_client -connect example.test:443\nx509 -noout -ext subjectAltName' ]]
[[ $(certfinger example.test:443) == $'s_client -connect example.test:443\nx509 -noout -fingerprint -sha256' ]]
echo "Regression tests passed."
