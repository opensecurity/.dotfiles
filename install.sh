#!/usr/bin/env bash
#
# REGISTRY: install.sh
#
# Dotfiles Installer
# Repeated installations keep the original backups.
#
set -o errexit
set -o nounset
set -o pipefail

#
# CONSTANTS
#
readonly C_DOTFILES_DIR="$HOME/.dotfiles"
readonly C_BACKUP_DIR="$HOME/.dotfiles_backup"
readonly C_TIMESTAMP=$(date +"%Y%m%d-%H%M%S")
readonly C_DOTFILES_TO_LINK=( "bash_profile" "bashrc" "inputrc" "gitconfig" "gitignore_global" )

#
# PRIVATE_HELPERS
#
_log_info() {
    echo "[INFO] $1"
}

_log_warn() {
    echo "[WARN] $1" >&2
}

_log_error() {
    echo "[ERROR] $1" >&2
}

_check_dependencies() {
    local has_error=0
    local required_deps=( "git" )
    local optional_deps=( "tput" "dircolors" )

    _log_info "Checking for required dependencies..."
    for cmd in "${required_deps[@]}"; do
        if ! command -v "$cmd" &> /dev/null; then
            _log_error "Required command not found: '$cmd'"
            has_error=1
        fi
    done
    if [ "$has_error" -eq 1 ]; then
        exit 1
    fi

    for cmd in "${optional_deps[@]}"; do
        if ! command -v "$cmd" &> /dev/null; then
            _log_warn "Optional tool not found (non-fatal): '$cmd'"
        fi
    done
}

#
# IMPLEMENTATION
#
main() {
    _log_info "Starting Dotfiles installation..."

    # Guard Clause: Ensure script is run from the .dotfiles directory.
    if [ "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)" != "$C_DOTFILES_DIR" ]; then
        _log_error "This script must be run from within the '$C_DOTFILES_DIR' directory."
        _log_error "Current location: $(pwd)"
        _log_info "Please clone the repository to ~/.dotfiles and run from there."
        exit 1
    fi

    _check_dependencies

    # Check every path before replacing anything.
    local dotfile target_link source_file backup_file state suffix
    local attempt
    for dotfile in "${C_DOTFILES_TO_LINK[@]}"; do
        target_link="$HOME/.$dotfile"
        if [[ ! -f "$C_DOTFILES_DIR/root/$dotfile" ]]; then
            _log_error "Missing source file for '$dotfile'."
            return 1
        fi
        if [[ -e "$target_link" && ! -f "$target_link" && ! -L "$target_link" ]]; then
            _log_error "Refusing to replace '$target_link'."
            return 1
        fi
    done

    mkdir -p "$C_BACKUP_DIR"

    for dotfile in "${C_DOTFILES_TO_LINK[@]}"; do
        target_link="$HOME/.$dotfile"
        source_file="$C_DOTFILES_DIR/root/$dotfile"
        if [[ -L "$target_link" && $(readlink "$target_link") == "$source_file" ]]; then
            continue
        fi

        # Move the link itself, including relative and dangling symlinks.
        state="$C_BACKUP_DIR/.$dotfile.active"
        suffix=""
        if [[ -e "$target_link" || -L "$target_link" ]]; then
            suffix="$C_TIMESTAMP"
            attempt=0
            backup_file="$C_BACKUP_DIR/.$dotfile.backup.$suffix"
            while [[ -e "$backup_file" || -L "$backup_file" ]]; do
                ((++attempt))
                printf -v suffix '%s.%06d' "$C_TIMESTAMP" "$attempt"
                backup_file="$C_BACKUP_DIR/.$dotfile.backup.$suffix"
            done
            _log_info "Backing up existing '$target_link' to '$backup_file'..."
            mv "$target_link" "$backup_file"
        fi

        # An empty record means the path was absent, even if old backups exist.
        if ! printf '%s\n' "$suffix" > "$state" || ! ln -s "$source_file" "$target_link"; then
            if [[ -n "$suffix" && ! -e "$target_link" && ! -L "$target_link" ]]; then
                mv "$backup_file" "$target_link"
            fi
            return 1
        fi
    done

    # A hard link lets uninstall recognize the exact empty file we created.
    if [[ ! -e "$HOME/.hushlogin" && ! -L "$HOME/.hushlogin" ]]; then
        touch "$HOME/.hushlogin"
        ln -f "$HOME/.hushlogin" "$C_BACKUP_DIR/.hushlogin.created"
    fi

    _log_info "Dotfiles installation complete."
    _log_info "Please restart your shell or run 'source ~/.bash_profile' to apply changes."
}

main "$@"
