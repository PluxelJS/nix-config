package main

import (
	"encoding/json"
	"os"
	"os/exec"
	"path/filepath"
	"regexp"
	"strings"
)

func (v *verifier) checkAtop() {
	if !commandExists("atop") {
		v.fail("atop is missing from the desktop host dependencies")
		return
	}

	config := readFile(atopConfigPath)
	if lineHasValue(config, "LOGINTERVAL", "10") &&
		lineHasValue(config, "LOGGENERATIONS", "7") &&
		lineHasValue(config, "LOGPATH", "/var/log/atop") {
		v.pass("atop records 10-second samples with 7-day retention")
	} else {
		v.fail("atop sampling policy is missing or stale")
	}

	if commandOK("systemctl", "is-enabled", "--quiet", "atop.service") &&
		commandOK("systemctl", "is-enabled", "--quiet", "atop-rotate.timer") &&
		commandOK("systemctl", "is-active", "--quiet", "atop.service") {
		v.pass("atop recorder and daily rotation are enabled and active")
	} else {
		v.fail("atop recorder or daily rotation is not enabled and active")
	}
}

func (v *verifier) checkLocalSend() {
	if commandExists("localsend_app") && commandExists("localsend") {
		v.pass("LocalSend is installed through the Home Manager profile")
	} else {
		v.fail("Nix-managed LocalSend launchers are missing")
	}

	profile := readFile(localSendUFWProfilePath)
	if strings.Contains(profile, "[LocalSend]") && strings.Contains(profile, "ports=53317/tcp|53317/udp") {
		v.pass("LocalSend UFW application profile declares TCP/UDP 53317")
	} else {
		v.fail("LocalSend UFW application profile is missing or invalid")
	}
	if localSendUFWRulesPresent() {
		v.pass("LocalSend UFW rules allow discovery and transfer on TCP/UDP 53317")
	} else {
		v.fail("LocalSend UFW rules are missing TCP/UDP 53317")
	}
}

func (v *verifier) checkGUIFiles() {
	for _, rel := range []string{
		".gtkrc-2.0",
		".config/fcitx5/config",
		".config/fcitx5/profile",
		".config/fcitx5/conf/classicui.conf",
		".local/share/fcitx5/themes/plasma/theme.conf",
		".local/share/fcitx5/themes/catppuccin-macchiato-lavender/theme.conf",
		".local/share/fcitx5/themes/catppuccin-mocha-lavender/theme.conf",
		".local/share/fcitx5/rime/default.yaml",
		".local/share/fcitx5/rime/.nix-resource-manifest.sha256",
		".local/share/fcitx5/rime/wanxiang.schema.yaml",
		".local/share/fcitx5/rime/wanxiang-lts-zh-hans.gram",
		".config/gtk-3.0/settings.ini",
		".config/gtk-4.0/gtk.css",
		".config/xsettingsd/xsettingsd.conf",
		".config/ahdg/theme/session.env",
		".config/ahdg/theme/mode",
		".local/share/themes/Catppuccin-Macchiato/index.theme",
		".local/share/themes/Catppuccin-Latte/index.theme",
		".local/share/icons/Papirus/index.theme",
		".local/share/icons/breeze/index.theme",
		".local/share/icons/Bibata-Modern-Ice/index.theme",
		".config/color-schemes/CatppuccinMacchiatoLavender.colors",
		".local/share/color-schemes/CatppuccinMacchiatoLavender.colors",
		".config/color-schemes/CatppuccinLatteLavender.colors",
		".local/share/color-schemes/CatppuccinLatteLavender.colors",
	} {
		v.checkFile(rel)
	}
	for _, rel := range []string{
		".config/autostart/misterdownloadmanager.desktop",
		".config/autostart/ahdg-copyq.desktop",
		".config/autostart/ahdg-mihomo-party.desktop",
		".config/autostart/ahdg-zen-browser-warmup.desktop",
		".config/autostart/com.shellyorg.shelly-notifications.desktop",
		".config/systemd/user/ahdg-disable-dms-clipboard.service",
		".config/systemd/user/dms.service",
		".config/systemd/user/copyq.service",
		".config/systemd/user/mango-session.target",
		".config/menus/plasma-applications.menu",
		".local/share/plasma/look-and-feel/Catppuccin-Macchiato-Lavender",
		".local/share/plasma/look-and-feel/Catppuccin-Latte-Lavender",
		".local/share/aurorae/themes/CatppuccinMacchiato-Modern",
		".local/share/aurorae/themes/CatppuccinLatte-Modern",
	} {
		v.checkSymlink(rel)
	}
}

func (v *verifier) checkRimeStaticPayload() {
	rimeDir := v.path(".local/share/fcitx5/rime")
	manifest := filepath.Join(rimeDir, ".nix-resource-manifest.sha256")
	cmd := exec.Command("sha256sum", "--check", "--quiet", filepath.Base(manifest))
	cmd.Dir = rimeDir
	if out, err := cmd.CombinedOutput(); err == nil {
		v.pass("Rime static payload matches the Nix-built resource manifest")
	} else {
		v.fail("Rime static payload failed its resource manifest check: %s", strings.TrimSpace(string(out)))
	}

	schema := readFile(filepath.Join(rimeDir, "wanxiang.schema.yaml"))
	if regexp.MustCompile(`(?m)^grammar:\s*$`).MatchString(schema) &&
		regexp.MustCompile(`(?m)^\s+language:\s*wanxiang-lts-zh-hans\s*$`).MatchString(schema) {
		v.pass("Wanxiang schema selects the pinned zh-Hans grammar model")
	} else {
		v.fail("Wanxiang schema does not select the pinned zh-Hans grammar model")
	}
}

func (v *verifier) checkMutableKDEConfig() {
	for _, rel := range []string{
		".config/arkrc",
		".config/dolphinrc",
		".config/kcminputrc",
		".config/kdeglobals",
		".local/share/kxmlgui5/dolphin/dolphinui.rc",
	} {
		v.checkWritableRegularFile(rel)
	}
}

func (v *verifier) checkFonts() {
	for _, rel := range []string{
		".config/fontconfig/fonts.conf",
		".config/fontconfig/conf.d/53-hm-ahdg-ui-font-mappings.conf",
		".local/share/fonts/custom/README.txt",
	} {
		v.checkFile(rel)
	}
}

func (v *verifier) checkMaterializedGUI() {
	for _, rel := range []string{
		".gtkrc-2.0",
		".config/fcitx5/config",
		".config/fcitx5/profile",
		".config/fcitx5/conf/classicui.conf",
		".local/share/fcitx5/themes/plasma",
		".local/share/fcitx5/themes/catppuccin-macchiato-lavender",
		".local/share/fcitx5/themes/catppuccin-mocha-lavender",
		".config/gtk-3.0/settings.ini",
		".config/xsettingsd/xsettingsd.conf",
		".config/gtk-4.0",
		".local/share/themes/Catppuccin-Macchiato",
		".local/share/themes/Catppuccin-Latte",
		".local/share/icons/Papirus",
		".local/share/icons/breeze",
		".config/color-schemes/CatppuccinMacchiatoLavender.colors",
		".local/share/color-schemes/CatppuccinMacchiatoLavender.colors",
		".config/color-schemes/CatppuccinLatteLavender.colors",
		".local/share/color-schemes/CatppuccinLatteLavender.colors",
	} {
		v.checkMaterializedPath(rel)
	}

	v.checkFlatpakOverridesWritable()
}

func (v *verifier) checkPointerCursor() {
	sessionEnvironment := readFile(v.path(".config/ahdg/theme/session.env"))
	match := regexp.MustCompile(`(?m)^XCURSOR_THEME=([^\s]+)$`).FindStringSubmatch(sessionEnvironment)
	if len(match) != 2 {
		v.fail("active cursor theme is missing from the managed session environment")
		return
	}

	cursorTheme := match[1]
	inheritanceLine := "Inherits=" + cursorTheme
	legacyDefault := v.path(".icons/default/index.theme")
	xdgDefault := v.path(".local/share/icons/default/index.theme")
	cursorAssets := v.path(filepath.Join(".local/share/icons", cursorTheme))
	if isRegular(legacyDefault) && fileLineMatches(legacyDefault, "^"+regexp.QuoteMeta(inheritanceLine)+"$") &&
		isRegular(xdgDefault) && !isSymlink(xdgDefault) && fileLineMatches(xdgDefault, "^"+regexp.QuoteMeta(inheritanceLine)+"$") &&
		isDir(cursorAssets) && !isSymlink(cursorAssets) {
		v.pass("cursor defaults inherit %s and Flatpak-facing assets are materialized", cursorTheme)
	} else {
		v.fail("cursor default inheritance or materialized assets are incomplete for %s", cursorTheme)
	}
}

func (v *verifier) checkFlatpakOverridesWritable() {
	overridesDir := v.path(".local/share/flatpak/overrides")
	if !isDir(overridesDir) {
		v.fail("%s is missing", overridesDir)
		return
	}
	entries, err := os.ReadDir(overridesDir)
	if err != nil {
		v.fail("cannot read %s", overridesDir)
		return
	}
	issue := false
	for _, entry := range entries {
		p := filepath.Join(overridesDir, entry.Name())
		if p == v.path(".local/share/flatpak/overrides/global") {
			continue
		}
		if entry.Type().IsRegular() && isSymlink(p) {
			v.fail("%s should remain app-managed, not Nix-managed", p)
			issue = true
		}
	}
	if !issue {
		v.pass("Flatpak app-specific overrides remain activation-managed and writable")
	}
}

func (v *verifier) checkUserGroups() {
	user := os.Getenv("USER")
	for _, group := range v.userGroups {
		if !groupExists(group) {
			v.fail("required user group `%s` is missing", group)
			continue
		}
		if userInGroup(user, group) {
			v.pass("%s is in required user group `%s`", user, group)
		} else {
			v.fail("%s is not in required user group `%s`", user, group)
		}
	}
}

func (v *verifier) checkDownloadManager() {
	autostart := readFile(v.path(".config/autostart/misterdownloadmanager.desktop"))
	if strings.Contains(autostart, "Exec="+v.path(".nix-profile/bin/misterdownloadmanager")+" /startup\n") &&
		!fileContainsRegex(autostart, `(?m)^Hidden=true$`) &&
		strings.Contains(readFile(v.path(".config/mango/config.conf")), "bind=SUPER,d,spawn,misterdownloadmanager") {
		v.pass("Mister Download Manager uses its native tray startup and window activation")
	} else {
		v.fail("Mister Download Manager autostart or Mango binding is incomplete")
	}

	// Zen and Firefox share Mozilla's per-user host directory. The application
	// owns this writable manifest; activation refreshes its store path on switch.
	var manifest struct {
		Name              string   `json:"name"`
		Type              string   `json:"type"`
		Path              string   `json:"path"`
		AllowedExtensions []string `json:"allowed_extensions"`
	}
	data := readFile(v.path(".mozilla/native-messaging-hosts/com.misterdownloadmanager.host.json"))
	err := json.Unmarshal([]byte(data), &manifest)
	info, statErr := os.Stat(manifest.Path)
	if err == nil && manifest.Name == "com.misterdownloadmanager.host" && manifest.Type == "stdio" &&
		strings.HasPrefix(manifest.Path, "/nix/store/") &&
		strings.Contains(filepath.Base(manifest.Path), "misterdownloadmanager-nmhost") &&
		stringInSlice("integration@misterdownloadmanager.com", manifest.AllowedExtensions) &&
		statErr == nil && info.Mode().IsRegular() && info.Mode().Perm()&0111 != 0 {
		v.pass("Zen/Firefox native messaging points to an executable Nix-managed MDM host")
	} else {
		v.fail("Zen/Firefox MDM native messaging manifest is missing, invalid, or names an unavailable helper")
	}
}

func (v *verifier) checkDesktopRuntime() {
	if v.has("desktopXdg") {
		if strings.TrimSpace(commandOutput("xdg-mime", "query", "default", "text/plain")) == "org.kde.kate.desktop" {
			v.pass("Kate is the effective text/plain default")
		} else {
			v.fail("Kate is not the effective text/plain default")
		}

		arkIsDefault := true
		for _, mimeType := range []string{
			"application/zip",
			"application/x-7z-compressed",
			"application/vnd.rar",
			"application/x-tar",
			"application/gzip",
		} {
			if strings.TrimSpace(commandOutput("xdg-mime", "query", "default", mimeType)) != "org.kde.ark.desktop" {
				arkIsDefault = false
				break
			}
		}
		if arkIsDefault {
			v.pass("Ark is the effective default for common archive formats")
		} else {
			v.fail("Ark is not the effective default for every common archive format")
		}
	}

	if v.has("gui") {
		copyqAutostart := readFile(v.path(".config/autostart/ahdg-copyq.desktop"))
		mangoConfig := readFile(v.path(".config/mango/dms.conf"))
		mangoMainConfig := readFile(v.path(".config/mango/config.conf"))
		mangoSessionStart := readFile(v.path(".local/bin/ahdg-mango-session-start"))
		copyqService := commandOutput("systemctl", "--user", "cat", "copyq.service")
		disableDmsClipboardService := commandOutput("systemctl", "--user", "cat", "ahdg-disable-dms-clipboard.service")
		dmsService := commandOutput("systemctl", "--user", "cat", "dms.service")
		mangoTarget := commandOutput("systemctl", "--user", "cat", "mango-session.target")
		if strings.Contains(copyqAutostart, "Exec=/nix/store/") &&
			fileContainsRegex(copyqAutostart, `(?m)^Hidden=true$`) &&
			regexp.MustCompile(`(?m)^ExecStart=/nix/store/.*/bin/copyq$`).MatchString(copyqService) &&
			strings.Contains(copyqService, "WantedBy=mango-session.target") &&
			strings.Contains(disableDmsClipboardService, "Disable DMS clipboard tracking") &&
			strings.Contains(disableDmsClipboardService, "WantedBy=mango-session.target") &&
			strings.Contains(dmsService, "ExecStart=/usr/bin/dms run --session") &&
			strings.Contains(dmsService, "Restart=always") &&
			strings.Contains(dmsService, "X-SwitchMethod=keep-old") &&
			strings.Contains(mangoSessionStart, "/mango/scripts/session-start.sh") &&
			strings.Contains(dmsService, "PartOf=mango-session.target") &&
			strings.Contains(mangoConfig, "ahdg-mango-session-start") &&
			strings.Contains(mangoSessionStart, "--autostart --environment X-Mango") &&
			strings.Contains(copyqService, "QT_QPA_PLATFORMTHEME=kde") &&
			strings.Contains(copyqService, "QT_QPA_PLATFORMTHEME_QT6=kde") &&
			strings.Contains(copyqService, "QT_PLUGIN_PATH=/nix/store/") &&
			regexp.MustCompile(`(?m)^bind=Ctrl,grave,spawn,`+regexp.QuoteMeta(v.path(".local/bin/copyq-toggle"))+`$`).MatchString(mangoMainConfig) &&
			!strings.Contains(mangoTarget, "xdg-desktop-autostart.target") {
			v.pass("CopyQ owns Mango clipboard history as a restartable session service while DMS clipboard tracking stays disabled")
		} else {
			v.fail("managed CopyQ service, DMS shell service, or the Mango dex runner is incomplete")
		}
		v.checkDownloadManager()

		userEnvironment := commandOutput("systemctl", "--user", "show-environment")
		if regexp.MustCompile(`(?m)^XDG_MENU_PREFIX=plasma-$`).MatchString(userEnvironment) &&
			regexp.MustCompile(`(?m)^XDG_CONFIG_DIRS=/nix/store/.*/etc/xdg:/etc/xdg$`).MatchString(userEnvironment) {
			v.pass("systemd user environment selects the Nix Plasma application menu")
		} else {
			v.fail("systemd user environment does not select the Nix Plasma application menu")
		}
		inputMethodEnvironment := []string{
			`INPUT_METHOD=fcitx`,
			`GLFW_IM_MODULE=ibus`,
			`QT_IM_MODULE=fcitx`,
			`QT_IM_MODULES=(wayland;fcitx|\$'wayland;fcitx')`,
			`SDL_IM_MODULE=fcitx`,
			`XMODIFIERS=@im=fcitx`,
		}
		inputMethodEnvironmentComplete := true
		for _, expectedPattern := range inputMethodEnvironment {
			if !regexp.MustCompile(`(?m)^` + expectedPattern + `$`).MatchString(userEnvironment) {
				inputMethodEnvironmentComplete = false
				break
			}
		}
		gtkInputMethodUnset := !regexp.MustCompile(`(?m)^GTK_IM_MODULE=`).MatchString(userEnvironment)
		if inputMethodEnvironmentComplete && gtkInputMethodUnset {
			v.pass("systemd user environment exports the complete managed fcitx policy")
		} else {
			v.fail("systemd user environment is missing part of the managed fcitx policy")
		}
		failedUserUnits := strings.TrimSpace(commandOutput("systemctl", "--user", "--failed", "--no-legend", "--plain"))
		if failedUserUnits == "" {
			v.pass("systemd user manager has no failed units")
		} else {
			v.fail("systemd user manager has failed units: %s", strings.ReplaceAll(failedUserUnits, "\n", "; "))
		}
		dolphinUnit := commandOutput("systemctl", "--user", "cat", "plasma-dolphin.service")
		dolphinPath := regexp.MustCompile(`(?m)^Environment=PATH=/nix/store/.*/bin:/usr/local/bin:/usr/bin$`)
		if dolphinUnit != "" && strings.Contains(dolphinUnit, ".config/ahdg/theme/session.env") && dolphinPath.MatchString(dolphinUnit) {
			v.pass("Dolphin FileManager1 daemon uses the Nix KDE runtime and can dispatch portal requests")
		} else {
			v.fail("Dolphin FileManager1 daemon is not fully Nix-owned or cannot resolve its portal launcher")
		}
		dolphinLauncher, dolphinErr := exec.LookPath("dolphin")
		dolphinLauncherText := readFile(dolphinLauncher)
		pluginPathMatch := regexp.MustCompile(`(?m)^export QT_PLUGIN_PATH=([^:\n]+)`).FindStringSubmatch(dolphinLauncherText)
		if dolphinErr == nil && len(pluginPathMatch) == 2 &&
			strings.Contains(dolphinLauncherText, "export QT_QPA_PLATFORMTHEME=kde") &&
			strings.Contains(dolphinLauncherText, "export QT_QPA_PLATFORMTHEME_QT6=kde") &&
			isRegular(filepath.Join(pluginPathMatch[1], "platformthemes", "KDEPlasmaPlatformTheme6.so")) &&
			isRegular(filepath.Join(pluginPathMatch[1], "styles", "darkly6.so")) &&
			isRegular(filepath.Join(pluginPathMatch[1], "styles", "breeze6.so")) {
			v.pass("Dolphin can load the Nix KDE platform theme and Darkly/Breeze styles")
		} else {
			v.fail("Dolphin is missing the Nix KDE platform theme or Darkly/Breeze styles")
		}
		kdedUnit := commandOutput("systemctl", "--user", "cat", "plasma-kded6.service")
		if kdedUnit != "" && strings.Contains(kdedUnit, "XDG_MENU_PREFIX=plasma-") && strings.Contains(kdedUnit, "/nix/store/") &&
			regexp.MustCompile(`(?m)^Exe=/nix/store/.*/bin/(\.kded6-wrapped|kded6)$`).MatchString(commandOutput("busctl", "--user", "status", "org.kde.kded6")) {
			v.pass("KDED uses the Nix KDE runtime and Plasma application menu")
		} else {
			v.fail("KDED is not fully Nix-owned")
		}
		polkitUnit := commandOutput("systemctl", "--user", "cat", "plasma-polkit-agent.service")
		if polkitUnit != "" && strings.Contains(polkitUnit, "/nix/store/") {
			v.pass("KDE PolicyKit agent uses the Nix runtime")
		} else {
			v.fail("KDE PolicyKit agent is not Nix-owned")
		}
		if regexp.MustCompile(`(?m)^Exe=/usr/bin/fcitx5$`).MatchString(commandOutput("busctl", "--user", "status", "org.fcitx.Fcitx5")) {
			v.pass("fcitx runtime ownership is back on the system fcitx5 binary")
		} else {
			v.fail("fcitx runtime is not currently owned by the system fcitx5 binary")
		}
		if commandOK("mango", "-p", "-c", v.path(".config/mango/config.conf")) {
			v.pass("Mango config validates against the installed compositor")
		} else {
			v.fail("Mango config does not validate against the installed compositor")
		}
	}

	if v.has("ghostty") {
		if strings.TrimSpace(firstLine(v.path(".config/xdg-terminals.list"))) == "com.mitchellh.ghostty.desktop" {
			v.pass("Ghostty is the first XDG terminal preference")
		} else {
			v.fail("Ghostty is not the primary XDG terminal preference")
		}
		if commandOK("infocmp", "-x", "ghostty") {
			v.pass("ghostty terminfo is available")
		} else {
			v.fail("ghostty terminfo is missing")
		}
		v.checkGhosttySmoke()
	}

	if v.has("graphics") {
		if commandExists("nixGLMesa") {
			v.pass("nixGLMesa wrapper is installed")
		} else {
			v.fail("nixGLMesa wrapper is missing")
		}
	}

	if v.has("portal") {
		if regexp.MustCompile(`(?m)^NIX_XDG_DESKTOP_PORTAL_DIR=`).MatchString(commandOutput("systemctl", "--user", "show-environment")) {
			v.pass("systemd user environment exports the portal directory")
		} else {
			v.fail("systemd user environment is missing NIX_XDG_DESKTOP_PORTAL_DIR")
		}
		kdePortalUnit := commandOutput("systemctl", "--user", "cat", "plasma-xdg-desktop-portal-kde.service")
		kwalletUnit := commandOutput("systemctl", "--user", "cat", "kwalletd6.service")
		if kdePortalUnit != "" && strings.Contains(kdePortalUnit, ".config/ahdg/theme/session.env") && strings.Contains(kdePortalUnit, "/nix/store/") {
			v.pass("KDE portal backend uses the nixGL-bridged Nix runtime")
		} else {
			v.fail("KDE portal backend is not fully Nix-owned")
		}
		for _, unit := range []string{
			"xdg-desktop-portal.service",
			"xdg-document-portal.service",
			"xdg-permission-store.service",
			"xdg-desktop-portal-gtk.service",
			"xdg-desktop-portal-wlr.service",
		} {
			unitText := commandOutput("systemctl", "--user", "cat", unit)
			if unitText != "" && strings.Contains(unitText, "/nix/store/") {
				v.pass("%s uses the Nix runtime", unit)
			} else {
				v.fail("%s is not Nix-owned", unit)
			}
		}
		if fileLineMatches(v.path(".config/xdg-desktop-portal/portals.conf"), `^org\.freedesktop\.impl\.portal\.Settings=darkman;gtk;kde;\*$`) {
			v.pass("portal Settings prefers darkman for system color-scheme")
		} else if fileLineMatches(v.path(".config/xdg-desktop-portal/portals.conf"), `^org\.freedesktop\.impl\.portal\.Settings=gtk;kde;\*$`) {
			v.pass("portal Settings falls back to GTK/KDE when darkman auto-switching is disabled")
		} else {
			v.fail("portal Settings backend order is unexpected")
		}
		if fileLineMatches(v.path(".config/xdg-desktop-portal/portals.conf"), `^org\.freedesktop\.impl\.portal\.Secret=kwallet;\*$`) {
			v.pass("portal Secret prefers KWallet")
		} else {
			v.fail("portal Secret does not prefer KWallet")
		}
		if kwalletUnit != "" && strings.Contains(kwalletUnit, "ExecStart=") && strings.Contains(kwalletUnit, "kwalletd6") && strings.Contains(kwalletUnit, "/nix/store/") {
			v.pass("kwalletd6 user unit uses the Nix runtime")
		} else {
			v.fail("kwalletd6 user unit is not Nix-owned")
		}
		if regexp.MustCompile(`interface org\.freedesktop\.portal\.Secret`).MatchString(commandOutput("gdbus", "introspect", "--session", "--dest", "org.freedesktop.portal.Desktop", "--object-path", "/org/freedesktop/portal/desktop")) {
			v.pass("xdg-desktop-portal exposes the Secret interface")
		} else {
			v.fail("xdg-desktop-portal is missing the Secret interface")
		}
	}
}

func (v *verifier) checkGhosttySmoke() {
	stdoutPath := filepath.Join(os.TempDir(), "verify-deployment.ghostty.stdout")
	stderrPath := filepath.Join(os.TempDir(), "verify-deployment.ghostty.stderr")
	stdoutFile, stdoutErr := os.Create(stdoutPath)
	stderrFile, stderrErr := os.Create(stderrPath)
	if stdoutErr != nil || stderrErr != nil {
		v.fail("cannot create ghostty smoke test logs")
		return
	}
	defer stdoutFile.Close()
	defer stderrFile.Close()

	cmd := exec.Command("timeout", "5s", "ghostty")
	cmd.Stdout = stdoutFile
	cmd.Stderr = stderrFile
	err := cmd.Run()
	_ = stdoutFile.Close()
	_ = stderrFile.Close()
	if err == nil {
		v.pass("ghostty exited cleanly during smoke test")
	} else if exitErr, ok := err.(*exec.ExitError); ok && exitErr.ExitCode() != 124 {
		v.fail("ghostty smoke test exited non-zero; inspect %s", stderrPath)
	}

	stderr := readFile(stderrPath)
	if !regexp.MustCompile(`failed to make GL context current|创建 EGL 显示失败`).MatchString(stderr) {
		v.pass("ghostty no longer shows EGL/OpenGL initialization failures")
	} else {
		v.fail("ghostty still shows GL/EGL initialization errors; inspect %s", stderrPath)
	}
}
