#!/usr/bin/env bash
#
# REGISTRY: uninstall.sh
#
# Dotfiles Uninstaller
# Restores backups and cleans up symlinks.
#
set -o errexit
set -o nounset
set -o pipefail

#
# CONSTANTS
#
readonly C_DOTFILES_DIR="$HOME/.dotfiles"
readonly C_BACKUP_DIR="$HOME/.dotfiles_backup"
readonly C_DOTFILES_TO_UNLINK=( "bash_profile" "bashrc" "inputrc" "gitconfig" "gitignore_global" )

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

#
# IMPLEMENTATION
#
main() {
    _log_info "Starting Dotfiles uninstallation..."

    local LC_ALL=C
    local dotfile target_link source_file state suffix backup candidate restore_dir
    for dotfile in "${C_DOTFILES_TO_UNLINK[@]}"; do
        target_link="$HOME/.$dotfile"
        source_file="$C_DOTFILES_DIR/root/$dotfile"
        state="$C_BACKUP_DIR/.$dotfile.active"

        if [[ ! -L "$target_link" || $(readlink "$target_link") != "$source_file" ]]; then
            _log_warn "Symlink for '$dotfile' does not exist or points elsewhere. Skipping."
            continue
        fi

        backup=""
        if [[ -f "$state" ]]; then
            IFS= read -r suffix < "$state"
            if [[ -n "$suffix" ]]; then
                backup="$C_BACKUP_DIR/.$dotfile.backup.$suffix"
                if [[ "$suffix" == */* || ( ! -f "$backup" && ! -L "$backup" ) ]]; then
                    _log_error "Missing or invalid backup for '$dotfile'. Keeping the current link."
                    return 1
                fi
            fi
        else
            # Legacy backups sort by the timestamp in their name, not file mtime.
            for candidate in "$C_BACKUP_DIR/.$dotfile.backup."*; do
                if [[ ( -f "$candidate" || -L "$candidate" ) && "$candidate" > "$backup" ]]; then
                    backup="$candidate"
                fi
            done
        fi

        if [[ -n "$backup" ]]; then
            _log_info "Restoring '$target_link' from '$backup'..."
            # Prepare the original beside the link so a failed copy leaves
            # the managed path intact. Preserve symlinks without following them.
            restore_dir=$(mktemp -d "$HOME/.dotfiles-restore.XXXXXXXX")
            if ! cp -RPp "$backup" "$restore_dir/original" ||
               ! mv "$restore_dir/original" "$target_link"; then
                _log_error "Could not restore '$target_link'. Backup retained at '$backup'."
                if [[ -f "$restore_dir/original" || -L "$restore_dir/original" ]]; then
                    rm "$restore_dir/original"
                fi
                rmdir "$restore_dir"
                return 1
            fi
            rmdir "$restore_dir"
        else
            rm "$target_link"
        fi
        if [[ -f "$state" ]]; then rm "$state"; fi
    done

    local marker="$C_BACKUP_DIR/.hushlogin.created"
    if [[ -f "$marker" && ! -L "$marker" ]]; then
        if [[ ! -L "$HOME/.hushlogin" && ! -s "$HOME/.hushlogin" && "$HOME/.hushlogin" -ef "$marker" ]]; then
            rm "$HOME/.hushlogin"
        fi
        rm "$marker"
    fi

    _log_info "Dotfiles uninstallation complete."
    _log_info "The repository at '$C_DOTFILES_DIR' and backups at '$C_BACKUP_DIR' have NOT been removed."
    _log_info "You may remove them manually if you wish."
    _log_info "Please restart your shell to apply changes."
}

main "$@"
