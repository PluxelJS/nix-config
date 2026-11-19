# Shortcut policy

[Shell shortcuts](shell-shortcuts.md) is the operator cheatsheet. This file
records cross-application choices. Bindings come from the Zsh snippets,
Ghostty config, Dolphin seed and Mango config under `home/files/`.

## Editing and tabs

| Action | Shell/Ghostty | Dolphin |
| --- | --- | --- |
| Delete previous word | `Ctrl+W` | — |
| New tab | `Ctrl+T` in Ghostty | `Ctrl+T` |
| Close tab | `Ctrl+Shift+W` | `Ctrl+W` |
| Previous/next tab | `Ctrl+PgUp` / `Ctrl+PgDn` | Same |
| Alternate tab navigation | `Ctrl+Shift+Tab` / `Ctrl+Tab` | Same |
| Reopen closed tab | — | `Ctrl+Shift+T` |

Ghostty leaves `Ctrl+W` available to shell editing. Zsh retains `Ctrl+E` for
end-of-line and `Ctrl+T` for transpose when the terminal passes it through.
Keep standard shell editing stable and use one primary shortcut per action.

## Shell helpers

`F1` and `keys` show help. `Up` and `Ctrl+P` step through local history;
`Ctrl+R` searches Atuin and `Alt+R` searches by the current prefix.
`Alt+E` opens environment/path
insertion, `Alt+S` toggles sudo and `Alt+A` opens OpenCode. OpenCode owns its
own TUI bindings; scripted prompts use explicit `opencode run ...` commands.

Keep `F1`/`keys` output in sync whenever bindings change. `f`/`fix` repairs
the previous command and uses Arch package lookup for missing host commands.

## Mango desktop shortcuts

| Action | Binding |
| --- | --- |
| Terminal / files / browser | `Super+T` / `Super+E` / `Super+B` |
| CopyQ window | `Ctrl+\``; `Esc` dismisses it |
| SongRec, initially not recording | `Super+Shift+M` |
| Mister Download Manager | `Super+D` |
| Region to clipboard | `Ctrl+F1` |
| Annotate region / screen | `Shift+F1` / `Shift+F3` |
| DMS launcher / compositor overview | `Super+Tab` / `Super+Space` |
| DMS control center / notifications | `Super+P` / `Super+N` |
| Lock / suspend | `Super+L` / `Super+Shift+L` |
| Show desktop keybinds | `Super+Shift+/` |
| Reload Mango configuration | `Super+Shift+R` |

The complete window, tag and layout bindings remain in
[`mango/bindings.toml`](../home/files/mango/bindings.toml).
