package main

import (
	"fmt"
	"path/filepath"
	"strings"
)

func (v *verifier) checkFlatpakApps() {
	if !v.has("flatpak") {
		return
	}
	v.checkCodeStudio()
	v.checkJetbrains("com.jetbrains.CLion", "CLion")
	v.checkJetbrains("com.jetbrains.RustRover", "RustRover")
	v.checkFlatpakPolicyDrift()
	if !flatpakAppInstalled("org.telegram.desktop") {
		return
	}

	if commandOK("flatpak", "run", "--command=sh", "org.telegram.desktop", "-c", "fc-match sans-serif 2>/dev/null | grep -q '^Inter'") {
		v.pass("Telegram Flatpak now picks up the user fontconfig stack")
	} else {
		v.fail("Telegram Flatpak is still missing the user fontconfig stack")
	}
	if commandOK("flatpak", "run", "--command=sh", "org.telegram.desktop", "-c", "test -f ~/.config/gtk-3.0/settings.ini && test -f ~/.local/share/themes/Catppuccin-Macchiato/index.theme && test -f ~/.local/share/themes/Catppuccin-Latte/index.theme && test -f ~/.local/share/icons/Papirus/index.theme && test -f ~/.local/share/icons/breeze/index.theme && test -f ~/.config/color-schemes/CatppuccinMacchiatoLavender.colors && test -f ~/.config/color-schemes/CatppuccinLatteLavender.colors") {
		v.pass("Telegram Flatpak can read the materialized theme stack")
	} else {
		v.fail("Telegram Flatpak is still missing part of the materialized theme stack")
	}
	if commandOKEnv(
		[]string{"XMODIFIERS=@im=fcitx", "QT_IM_MODULES=wayland;fcitx"},
		"flatpak", "run", "--command=sh", "org.telegram.desktop", "-c",
		"test -f ~/.config/fcitx5/config && test -f ~/.local/share/fcitx5/themes/plasma/theme.conf && test -f ~/.local/share/fcitx5/rime/default.yaml && printenv XMODIFIERS | grep -qx '@im=fcitx' && printenv QT_IM_MODULES | grep -qx 'wayland;fcitx'",
	) {
		v.pass("Telegram Flatpak can read the managed fcitx and rime stack")
	} else {
		v.fail("Telegram Flatpak is still missing part of the fcitx or rime stack")
	}

	globalOverride := v.path(".local/share/flatpak/overrides/global")
	if fileLineMatches(globalOverride, `^filesystems=.*xdg-config/kdeglobals:ro.*xdg-data/themes:ro`) &&
		!fileContainsRegex(globalOverride, `/usr/share/icons|/usr/share/themes|xdg-config/qt5ct|xdg-config/qt6ct`) {
		v.pass("Flatpak global override matches the Nix-managed host integration policy")
	} else {
		v.fail("Flatpak global override does not match the expected Nix-managed policy")
	}
}

func (v *verifier) checkCodeStudio() {
	appID := "io.github.trumank.CodeStudio"
	if !flatpakAppInstalled(appID) {
		return
	}
	home := shellQuote(v.home)
	if commandOK("flatpak", "run", "--command=code-studio-shell", appID, "-lc", miseToolchainScript(v.home)) {
		v.pass("Code Studio launcher uses the shared writable mise environment")
	} else {
		v.fail("Code Studio launcher cannot execute the shared mise tools; rebuild the local Flatpak after launcher changes")
	}
	if flatpakShell(appID, "for cmd in zsh mise git gh opencode node npm npx; do command -v \"$cmd\" >/dev/null 2>&1 || exit 1; done") {
		v.pass("Code Studio terminal resolves the shared host-managed toolchain")
	} else {
		v.fail("Code Studio terminal is missing part of the shared host-managed toolchain")
	}
	if flatpakShell(appID, fmt.Sprintf("test -f %s/.config/zsh/.zshrc && test -f %s/.config/starship/starship.toml && test -f %s/.config/atuin/config.toml && test -f %s/.config/opencode/tui.json", home, home, home, home)) {
		v.pass("Code Studio can read the host-side shared shell and opencode config")
	} else {
		v.fail("Code Studio cannot read the shared shell or opencode config")
	}
	if flatpakShell(appID, fmt.Sprintf("test \"$CODEX_HOME\" = %s/.local/share/codex && test -f \"$CODEX_HOME/config.toml\" && test \"$(readlink -f \"$CODEX_HOME/config.toml\")\" = %s/.codex/config.toml", home, home)) {
		v.pass("Code Studio uses app-private CODEX_HOME state with the host Codex config")
	} else {
		v.fail("Code Studio is not wired to the host Codex config as expected")
	}
	if !fileContainsRegex(commandOutput("flatpak", "override", "--user", "--show", appID), `(?m)^persistent=(.*;)?\.codex(;|$)`) {
		v.pass("Code Studio does not persist the obsolete ~/.codex mount")
	} else {
		v.fail("Code Studio should keep Codex state under app-private CODEX_HOME instead of persistent ~/.codex")
	}
	if fileContainsRegex(commandOutput("flatpak", "override", "--user", "--show", appID), `(?m)^filesystems=(.*;)?xdg-download:create(;|$)`) {
		v.pass("Code Studio can read and write the XDG download directory")
	} else {
		v.fail("Code Studio is missing access to the XDG download directory")
	}
	if flatpakShell(appID, fmt.Sprintf("! grep -q \" %s/.codex/config.toml %s/.codex/config.toml \" /proc/self/mountinfo", v.home, v.home)) {
		v.pass("Code Studio exposes Codex config through a directory mount for atomic writes")
	} else {
		v.fail("Code Studio should not expose Codex config as a single-file mount")
	}
	if flatpakShell(appID, secretPolicyScript()) {
		v.pass("Code Studio can reach the host secret service and KWallet session bus names")
	} else {
		v.fail("Code Studio is missing the host secret service or KWallet session bus policy")
	}
}

func (v *verifier) checkJetbrains(appID, product string) {
	if !flatpakAppInstalled(appID) {
		return
	}
	home := shellQuote(v.home)
	if flatpakShell(appID, miseToolchainScript(v.home)) {
		v.pass("%s uses the shared writable mise environment", product)
	} else {
		v.fail("%s cannot execute the shared mise tools", product)
	}
	profileZsh := filepath.Join(v.home, ".local", "state", "nix", "profiles", "profile", "bin", "zsh")
	if flatpakShell(appID, "for cmd in zsh git gh opencode node npm npx; do command -v \"$cmd\" >/dev/null 2>&1 || exit 1; done") {
		v.pass("%s terminal resolves the shared host-managed toolchain", product)
	} else {
		v.fail("%s terminal is missing part of the shared host-managed toolchain", product)
	}
	if flatpakShell(appID, fmt.Sprintf("test -f %s/.config/zsh/.zshrc && test -f %s/.config/starship/starship.toml && test -f %s/.config/atuin/config.toml && test -f %s/.config/opencode/tui.json", home, home, home, home)) {
		v.pass("%s can read the host-side shared shell and opencode config", product)
	} else {
		v.fail("%s cannot read the shared shell or opencode config", product)
	}
	if flatpakShell(appID, fmt.Sprintf("test \"$CODEX_HOME\" = %s/.local/share/codex && test -f \"$CODEX_HOME/config.toml\" && test \"$(readlink -f \"$CODEX_HOME/config.toml\")\" = %s/.codex/config.toml", home, home)) {
		v.pass("%s uses app-private CODEX_HOME state with the host Codex config", product)
	} else {
		v.fail("%s is not wired to the host Codex config as expected", product)
	}
	if !fileContainsRegex(commandOutput("flatpak", "override", "--user", "--show", appID), `(?m)^persistent=(.*;)?\.codex(;|$)`) {
		v.pass("%s does not persist the obsolete ~/.codex mount", product)
	} else {
		v.fail("%s should keep Codex state under app-private CODEX_HOME instead of persistent ~/.codex", product)
	}
	if flatpakShell(appID, fmt.Sprintf("! grep -q \" %s/.codex/config.toml %s/.codex/config.toml \" /proc/self/mountinfo", v.home, v.home)) {
		v.pass("%s exposes Codex config through a directory mount for atomic writes", product)
	} else {
		v.fail("%s should not expose Codex config as a single-file mount", product)
	}
	if flatpakShell(appID, "test -d \"$XDG_CONFIG_HOME/JetBrains\" && test -d \"$XDG_DATA_HOME/JetBrains\" && test -d \"$XDG_CACHE_HOME/JetBrains\"") {
		v.pass("%s keeps JetBrains config, data, and cache in app-private XDG state", product)
	} else {
		v.fail("%s is missing one of the app-private JetBrains XDG state directories", product)
	}
	appHome := filepath.Join(v.home, ".var", "app", appID, "home")
	if isDir(filepath.Join(appHome, ".config", "JetBrains")) &&
		isDir(filepath.Join(appHome, ".local", "share", "JetBrains")) &&
		isDir(filepath.Join(appHome, ".cache", "JetBrains")) &&
		evalSymlink(filepath.Join(appHome, ".codex", "config.toml")) == filepath.Join(v.home, ".codex", "config.toml") {
		v.pass("%s exposes a host-side home view for app-private XDG and Codex state", product)
	} else {
		v.fail("%s host-side home view is missing an expected compatibility path", product)
	}
	if flatpakShell(appID, "sed -n '/\\[Context\\]/,/\\[Session Bus Policy\\]/p' /.flatpak-info | grep -q '^sockets=wayland;$'") {
		v.pass("%s stays on Wayland-only sockets without X11 fallback", product)
	} else {
		v.fail("%s should stay on Wayland-only sockets without X11 fallback", product)
	}
	if flatpakShell(appID, secretPolicyScript()) {
		v.pass("%s can reach the host secret service and KWallet session bus names", product)
	} else {
		v.fail("%s is missing the host secret service or KWallet session bus policy", product)
	}
	if flatpakShell(appID, "env_block=\"$(sed -n '/\\[Environment\\]/,/^\\[/p' /.flatpak-info)\"; printf '%s\n' \"$env_block\" | grep -q '^FLATPAK_IDE_ENV=1$' && printf '%s\n' \"$env_block\" | grep -Fqx "+shellQuote("SHELL="+profileZsh)+" && printf '%s\n' \"$env_block\" | grep -q '^GTK_IM_MODULE=$' && printf '%s\n' \"$env_block\" | grep -q '^QT_IM_MODULE=$' && printf '%s\n' \"$env_block\" | grep -q '^QT_IM_MODULES=wayland$' && printf '%s\n' \"$env_block\" | grep -q '^XMODIFIERS=$'") {
		v.pass("%s keeps its Wayland-specific input env override instead of inheriting desktop IM settings", product)
	} else {
		v.fail("%s should keep its Wayland-specific input env override", product)
	}
	if flatpakShell(appID, "options_dir=\"$(find \"$XDG_CONFIG_HOME/JetBrains\" -maxdepth 2 -mindepth 2 -type d -name options | sort | head -n1)\"; test -n \"$options_dir\" && grep -q 'FONT_FAMILY\" value=\"Maple Mono NF CN\"' \"$options_dir/editor-font.xml\" && grep -q 'FONT_FAMILY\" value=\"Maple Mono NF CN\"' \"$options_dir/terminal-font.xml\" && (grep -Fq "+shellQuote("myShellPath\" value=\""+profileZsh)+" \"$options_dir/terminal.xml\" || grep -Fq 'myShellPath\" value=\"$USER_HOME$/.local/state/nix/profiles/profile/bin/zsh' \"$options_dir/terminal.xml\") && grep -q 'terminalEngine\" value=\"CLASSIC\"' \"$options_dir/terminal.xml\" && grep -q 'terminalEngineInRemDev\" value=\"CLASSIC\"' \"$options_dir/terminal.xml\" && grep -q 'selectedLocale\" value=\"zh-CN\"' \"$options_dir/ide.general.xml\"") {
		v.pass("%s has JetBrains-wide seeded defaults for font, classic terminal shell, and locale", product)
	} else {
		v.fail("%s is missing one of the JetBrains-wide seeded IDE defaults", product)
	}
	if flatpakShell(appID, "test -f \"$HOME/.java/.userPrefs/jetbrains/region/prefs.xml\" && grep -q 'key=\"code\" value=\"apac\"' \"$HOME/.java/.userPrefs/jetbrains/region/prefs.xml\"") {
		v.pass("%s persists JetBrains Java Preferences with a fixed region code", product)
	} else {
		v.fail("%s is missing the persisted JetBrains Java Preferences region code", product)
	}
}

func (v *verifier) checkFlatpakPolicyDrift() {
	installed := commandOutput("flatpak", "list", "--app", "--columns=application,installation")
	installations := map[string][]string{}
	order := []string{}
	for _, line := range strings.Split(installed, "\n") {
		fields := strings.Fields(line)
		if len(fields) < 2 {
			continue
		}
		appID := fields[0]
		if _, seen := installations[appID]; !seen {
			order = append(order, appID)
		}
		installations[appID] = append(installations[appID], fields[1])
	}

	for _, appID := range order {
		locations := installations[appID]
		if !v.flatpaks[appID] {
			v.warn("Flatpak app `%s` is installed but not declared for profile `%s`", appID, v.profile)
		}
		if len(locations) > 1 {
			v.warn("Flatpak app `%s` is installed more than once: %s", appID, strings.Join(locations, ", "))
		}
	}
}

func flatpakShell(appID, script string) bool {
	return commandOK("flatpak", "run", "--command=sh", appID, "-c", script)
}

func secretPolicyScript() string {
	return "policy_block=\"$(sed -n '/\\[Session Bus Policy\\]/,/^\\[/p' /.flatpak-info)\"; printf '%s\n' \"$policy_block\" | grep -q '^org.freedesktop.secrets=talk$' && printf '%s\n' \"$policy_block\" | grep -q '^org.kde.kwalletd6=talk$' && printf '%s\n' \"$policy_block\" | grep -q '^org.kde.secretservicecompat=talk$'"
}
