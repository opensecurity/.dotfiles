# .dotfiles

dotfiles for a customized shell environment.

## clone

clone the repository to your home directory:

```bash
git clone https://github.com/opensecurity/.dotfiles.git ~/.dotfiles
cd ~/.dotfiles
```

## install

run the installer to create backups of your existing files and set up the necessary symlinks:

```bash
./install.sh
```

open a new Bash session after installing or upgrading to clear old aliases and prompt hooks.

## uninstall

run `./uninstall.sh` to restore files and symlinks from `~/.dotfiles_backup`. the uninstaller skips paths you replaced after installation. it removes `~/.hushlogin` only if it can identify the empty file the installer created.

## history search

- **up / down arrows**: automatically matches any typed word anywhere in the command (whether it appears at the start, middle, or end).
- **`hs -n 20 git commit`** shows the last 20 commands containing both words.
- **`hsync`** synchronizes history across open terminal sessions.
- **`hsr`** searches Helm repositories when Helm is installed.

## tests

run `make test` to check Bash syntax and run regression tests in a temporary home directory.
