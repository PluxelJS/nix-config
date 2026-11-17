package main

import (
	"fmt"
	"os"
	"os/exec"
	"path/filepath"
	"regexp"
	"strings"
)

func (v *verifier) checkInteractiveShell() {
	expectedTools := []string{"zsh", "starship", "git", "gh", "fzf", "zoxide", "mise", "atuin", "agenix"}
	if v.has("fastfetch") {
		expectedTools = append(expectedTools, "fastfetch")
	}
	if v.has("ghostty") {
		expectedTools = append(expectedTools, "ghostty")
	}
	if v.has("gui") {
		expectedTools = append(expectedTools, "ark", "copyq", "dex", "file", "kate", "mark-shot", "notify-send", "openrazer-daemon", "polychromatic-controller", "songrec", "unar", "unrar", "wl-paste", "7z")
	}
	if commandOK("zsh", "-i", "-c", "command -v "+strings.Join(expectedTools, " ")+" >/dev/null") {
		v.pass("interactive zsh resolves the managed toolchain")
	} else {
		v.fail("interactive zsh cannot resolve one or more managed tools")
	}
	v.checkZsh(miseToolchainScript(v.home), "shell uses writable mise and its shared Node/pnpm/OpenCode tools", "shell mise installation or shared development tools are incomplete")

	if v.has("ghostty") {
		v.checkZsh("[[ \"$ELECTRON_OZONE_PLATFORM_HINT\" == \"auto\" && \"$TERMINAL\" == \"ghostty\" ]]", "interactive zsh exports the desktop helper environment", "interactive zsh is missing desktop helper environment variables")
	}
	if v.has("desktopXdg") {
		v.checkZsh("[[ \"$XDG_DESKTOP_DIR\" == \"$HOME/桌面\" && \"$XDG_DOWNLOAD_DIR\" == \"$HOME/下载\" ]]", "interactive zsh exports the managed XDG user directories", "interactive zsh is missing managed XDG user directory variables")
	}
	if v.has("gui") {
		v.checkZsh("command -v darkly-settings6 >/dev/null", "Darkly is provided by the system KDE/Qt package set", "Darkly is missing from the system KDE/Qt package set")
		v.checkZsh("[[ \"$INPUT_METHOD\" == \"fcitx\" && \"$XMODIFIERS\" == \"@im=fcitx\" && -z \"${GTK_IM_MODULE:-}\" && \"$QT_IM_MODULE\" == \"fcitx\" && \"$QT_IM_MODULES\" == \"wayland;fcitx\" ]]", "interactive zsh exports the managed fcitx environment", "interactive zsh is missing part of the managed fcitx environment")
	}
	if v.has("fonts") {
		if regexp.MustCompile(`^Inter`).MatchString(commandOutput("fc-match", "sans-serif")) {
			v.pass("sans-serif resolves to the Nix-managed Inter stack")
		} else {
			v.fail("sans-serif no longer resolves to Inter")
		}
		if regexp.MustCompile(`^(MapleMono-NF-CN|MapleMono-NF-CN-|Maple Mono NF CN)`).MatchString(commandOutput("fc-match", "monospace")) {
			v.pass("monospace resolves to the Nix-managed Maple Mono stack")
		} else {
			v.fail("monospace no longer resolves to Maple Mono NF CN")
		}
		if regexp.MustCompile(`^SourceHanSerif.*"Source Han Serif SC"`).MatchString(commandOutput("fc-match", "serif")) {
			v.pass("serif resolves to the Nix-managed Source Han Serif stack")
		} else {
			v.fail("serif no longer resolves to Source Han Serif SC")
		}
		if regexp.MustCompile(`^NotoColorEmoji.*"Noto Color Emoji"`).MatchString(commandOutput("fc-match", "emoji")) {
			v.pass("emoji resolves to Noto Color Emoji")
		} else {
			v.fail("emoji no longer resolves to Noto Color Emoji")
		}
	}

	v.checkZsh("bindkey '^R' | grep -q 'atuin-search'", "Atuin owns the interactive history keybinding", "Ctrl-R is not bound to Atuin history search")
	v.checkZsh("command -v pay-respects >/dev/null && alias f >/dev/null", "pay-respects is installed and wired into zsh", "pay-respects is missing or its zsh alias is unavailable")
	v.checkCleanZshWithoutTerm()
}

func (v *verifier) checkZsh(script, okMessage, failMessage string) {
	if commandOK("zsh", "-i", "-c", script) {
		v.pass(okMessage)
	} else {
		v.fail(failMessage)
	}
}

func (v *verifier) checkCleanZshWithoutTerm() {
	logPath := filepath.Join(os.TempDir(), "verify-deployment.zsh.log")
	cmd := exec.Command("zsh", "-i", "-c", ":")
	cmd.Env = append(os.Environ(), "TERM=")
	out, err := cmd.CombinedOutput()
	_ = os.WriteFile(logPath, out, 0o644)
	if err == nil && len(out) == 0 {
		v.pass("interactive zsh starts cleanly without TERM")
	} else if err == nil {
		v.fail("interactive zsh produced output without TERM; inspect %s", logPath)
	} else {
		v.fail("interactive zsh exited non-zero without TERM; inspect %s", logPath)
	}
}

func miseToolchainScript(home string) string {
	return fmt.Sprintf(`
test "$(sh -c 'command -v mise')" = %[1]s/.local/bin/mise &&
test ! -L %[1]s/.local/bin/mise &&
test -w %[1]s/.local/bin/mise &&
test "$MISE_CONFIG_DIR" = %[1]s/.config/mise &&
test "$MISE_DATA_DIR" = %[1]s/.local/share/mise &&
node -e 'if (!process.execPath.startsWith(process.env.MISE_DATA_DIR + "/installs/node/")) process.exit(1)' &&
npm --version >/dev/null && npx --version >/dev/null &&
pnpm --version >/dev/null && opencode --version >/dev/null
`, shellQuote(home))
}
