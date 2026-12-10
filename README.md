# Dotfiles

My [dotfiles](https://wiki.archlinux.org/title/Dotfiles) for `macOS` and `Linux` (primarily Arch Linux).

Successor of my [dotfiles](https://github.com/allaman/dotfiles) repo

## Bootstrap

[bootstrap](./bootstrap.sh) is an all-in-one script to download [chezmoi](https://www.chezmoi.io/) and [age](https://github.com/FiloSottile/age) and initialize chezmoi with this repository.

```sh
wget -q https://raw.githubusercontent.com/Allaman/dots/main/bootstrap.sh -O /tmp/bootstrap.sh
chmod +x /tmp/bootstrap.sh
bash -c /tmp/./bootstrap.sh
```

Tested with Arch Linux and macOS on Apple Silicone. Should work with most Linux variants.

**Regarding the included brewfile keep in mind that Brew on Linux only supports amd64 on Linux**

## Neovim

My Neovim setup is in its own [repo](https://github.com/Allaman/nvim)

## NixOS

My NixOS config is in its own [repo](https://github.com/Allaman/nix)

## Karabiner

Karabiner is an exception for several reasons:

1. Karabiner modifies its content
2. Symlinking only works on the whole `.config/karabiner` folder as Karabiner creates new files as well

To solve this special case `.chezmoiscripts/run_once_link-karabiner.sh.tmpl` creates the symlink on macOS systems and `.config/karabiner` is in `.chezmoiignore`.

## Coding Agents (Claude Code, pi)

Everything is applied with `chezmoi apply`. Never install skills, plugins or packages by hand.

| What | Where | Notes |
|---|---|---|
| Global instructions | `.chezmoitemplates/agents.md` | Rendered to `~/.claude/CLAUDE.md` and `~/.pi/agent/AGENTS.md` |
| Own skill | `dot_agents/skills/<name>/SKILL.md` | Lands in `~/.agents/skills` |
| Third-party skill | `.chezmoiexternal.toml` | Copy the `terraform-skill` entry; follows latest, refreshed weekly |
| Claude settings | `.chezmoitemplates/claude-settings.json` | Merged into `~/.claude/settings.json` |
| Claude plugin | `claude-settings.json`: `extraKnownMarketplaces` + `enabledPlugins` | Installed when the list changes |
| pi settings / package | `.chezmoitemplates/pi-settings.json` (`packages`) | pi installs on start |
| pi providers / models | `dot_pi/agent/models.json` | Plain file; local endpoints, keys are placeholders |
| pi extension / theme | `dot_pi/agent/extensions/`, `dot_pi/agent/themes/` | Plain files |

How it works:

- pi reads `~/.agents/skills` natively. For Claude, `run_after_link-claude-skills.sh` symlinks each skill into `~/.claude/skills` and removes dangling links.
- `modify_settings.json.tmpl` deep-merges the managed JSON over the live file with `jq`. Managed keys win; keys the tools write themselves (changelog versions etc.) stay local and never reach this repo.
- Removing a key or plugin from the managed JSON does not remove it from the live file. Delete it there too (or `claude plugin uninstall` / `pi remove`).
- `run_onchange_after_agent-plugins.sh.tmpl` installs Claude plugins, only when the plugin list changes.
- Updating is manual: run `agents-update` (`dot_shell/funcs`). It updates Claude plugins, pi packages and third-party skills.
- `~/.claude/skills/synced` is managed by Claude Code (claude.ai account skills). Leave it alone.

## Keyboad Layout

The German nodeadkeys Keyboard must be copied to `/Library/Keyboard\ Layouts/` as well.

## TODOs

- check out [include external files](https://www.chezmoi.io/user-guide/include-files-from-elsewhere/#include-a-subdirectory-from-a-url) as replacement for Ansible git
- Whats included
- pictures
