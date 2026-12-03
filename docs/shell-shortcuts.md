# Shell shortcuts

`F1` or `keys` displays the interactive help. The source is
`home/files/zsh/interactive.zsh`; cross-app choices are in
[shortcut policy](shortcut-policy.md).

## Keys

| Key | Action |
| --- | --- |
| `Ctrl+R` | Atuin history search |
| `Up`, `Ctrl+P` | Step backward through local history |
| `Alt+R` | Atuin search filtered by the current prefix |
| `Down` | Normal history/down-line behavior |
| `Alt+E` | Environment-variable picker, then optional path picker |
| `Alt+S` | Toggle sudo; on an empty line, first load the previous command |
| `Esc Esc` | Compatibility alias for sudo toggle |
| `Alt+A` | Open OpenCode in the current workspace |
| `Ctrl+A`, `Ctrl+E` | Beginning/end of line |
| `Ctrl+W` | Delete previous word |
| `Ctrl+U`, `Ctrl+K` | Delete to beginning/end of line |
| `Ctrl+Y` | Yank killed text |
| `Alt+B`, `Alt+F` | Previous/next word |
| `Ctrl+T` | Transpose characters when passed through by the terminal |

The second consecutive `Up` press displays a reminder about `Ctrl+R` and
`Alt+R`; it does not open Atuin. `Ctrl+P` uses ordinary shell history without
the reminder.

In quick insert, a partial `$NAME` or `${NAME` becomes the initial environment
query. `Enter` inserts the selection; `Tab` opens Yazi. In Yazi, `Space`
selects items and `Enter`/`o` confirms. An existing path fragment is replaced
by the chosen path.

## Commands

| Command | Action |
| --- | --- |
| `o [PATH...]` | Open paths or the current directory with `xdg-open` |
| `z DIRECTORY` | Jump by directory frecency |
| `ffcd` | Fuzzy-pick a directory and enter it |
| `ffe` | Fuzzy-pick a file for `$EDITOR` |
| `ffec` | Pick a file by content match for `$EDITOR` |
| `yy` | Run Yazi with directory-change integration |
| `f`, `fix` | Repair/rerun the previous command with pay-respects |
| `oc` | Launch OpenCode |
| `gst` | Short Git status |
| `gl` | Last 20 commits as a decorated graph |
| `ff` | Fastfetch, when enabled |
| `ahdg` | Open the [maintenance shell](operations.md#maintenance-shell) or run a subcommand directly |
| `nixup` | Published config update; see [update modes](operations.md#updates) |
| `dev-runtime` | Local service management; see [operations](operations.md#development-services) |

Editor defaults are Kate on desktop and Micro in shell/container profiles.

## Persistent terminal sessions

In your project directory, open a named session before starting a build or
editor. At a Zsh prompt, press `F1` and search for `zmx` to recall the basics.

| Command or key | Action |
| --- | --- |
| `zmx a dev` | Create a shell named `dev`, or reattach to it with its previous output |
| `Ctrl+\` | Detach this terminal and let the session keep running. Closing the tab also detaches |
| `zmx ls` | List active sessions for your account on this machine |
| `exit` | End the session when entered at its shell prompt |

To run a check in the background from the repository root, give it a separate
session name. You can inspect its output or wait for it from another terminal.

```sh
zmx run checks -d nix flake check --no-build
zmx history checks | tail -n 40
zmx wait checks
```

For SSH work, create the session on the remote host and use the same name
after reconnecting. [Upstream usage guide](https://zmx.sh/getting-started)
