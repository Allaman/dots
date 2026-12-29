# sesh features we don't use

Our Rex setup replaces these on purpose:

- `sesh picker` (Rex support 2.35.0): `ctrl+a>f` runs our own fzf script (`~/.config/rex/bin/rex-sesh`), for its filter keys,
  `^p` preview toggle, and a current-session preview that shows the terminal instead of the picker.
  So the update notice (2.37.0), `[picker]`, `[picker.keys]` and whole-word ranking (2.39.0) don't apply.
- `sesh rex install` (2.39.0; plugin, cmd+k/cmd+l/cmd+o/cmd+9, `mode = "ui"`): our `init.lua` has its own
  actions (`ctrl+a>f`, `ctrl+a>tab` via `sesh last`).
- Built-in frecency store (2.39.0): `[frecency]` points at zoxide, so shell `cd`/`z` keep ranking the picker.
  `~/.local/share/sesh/frecency.txt` is unused.
- `[rex] all_hosts` (2.36.0): too slow, since it asks every host over ssh. Rex's own switcher (`ctrl+a>t`)
  lists remote sessions instead.
- `cache_multiplexer` (2.38.0): needs an always-running `rex do` hook script; listing running sessions is already fast.
- Popup `shell = "none"` (2.38.0 README): saves only ~0.1 s with our zsh.
- Custom sources (2.37.0) `ssh` and `worktrees`: ssh hosts aren't Rex hosts, and worktrees added lag. Only `repos` is kept.
- `sesh scripts` (2.39.0): not set up.
