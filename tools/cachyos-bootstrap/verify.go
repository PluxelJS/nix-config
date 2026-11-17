package main

import (
	"fmt"
	"os"
	"path/filepath"
	"strings"
)

type verifyOptions struct {
	profile string
	verbose bool
}

type verifier struct {
	home        string
	profile     string
	baseProfile string
	features    map[string]bool
	userGroups  []string
	flatpaks    map[string]bool
	verbose     bool
	passes      int
	warnings    int
	failures    int
}

func (a app) runVerify(opts verifyOptions) error {
	v, err := newVerifier(a.cfg, opts)
	if err != nil {
		return err
	}
	v.run()
	if v.failures > 0 {
		return fmt.Errorf("verification finished: %d passed, %d warnings, %d failed", v.passes, v.warnings, v.failures)
	}
	fmt.Printf("Verification checks passed: %d (%d warnings).\n", v.passes, v.warnings)
	return nil
}

func newVerifier(cfg config, opts verifyOptions) (*verifier, error) {
	home, err := os.UserHomeDir()
	if err != nil {
		return nil, err
	}

	deployment, deployedBase := deployedProfile(home)
	base := opts.profile
	if base == "" {
		base = deployedBase
	}
	profileCfg, ok := cfg.Profiles[base]
	if !ok {
		return nil, fmt.Errorf("unsupported base profile: %s", base)
	}
	profile := base
	if base == deployedBase {
		profile = deployment
	}

	featuresPath := filepath.Join(home, ".config", "ahdg", "enabled-features")
	features := map[string]bool{}
	flatpaks := map[string]bool{}
	if data, err := os.ReadFile(featuresPath); err == nil && base == deployedBase {
		features = linesAsSet(string(data))
	} else {
		for _, feature := range profileCfg.Features {
			features[feature] = true
		}
	}
	for _, appID := range append(cfg.Flatpaks[base], cfg.LocalFlatpaks[base]...) {
		flatpaks[appID] = true
	}

	return &verifier{
		home:        home,
		profile:     profile,
		baseProfile: base,
		features:    features,
		userGroups:  cfg.UserGroups[base],
		flatpaks:    flatpaks,
		verbose:     opts.verbose,
	}, nil
}

func (v *verifier) run() {
	v.checkSymlink(".zshenv")
	v.checkSymlink(".config/zsh/.zshenv")
	v.checkSymlink(".config/zsh/.zshrc")
	v.checkSymlink(".config/starship/starship.toml")
	v.checkSymlink(".config/atuin/config.toml")
	v.checkFile(".config/ahdg/profile")

	if strings.TrimSpace(readFile(filepath.Join(v.home, ".config", "ahdg", "profile"))) == v.profile {
		v.pass("runtime profile marker matches %s", v.profile)
	} else {
		v.fail("runtime profile marker does not match %s", v.profile)
	}
	v.checkUserGroups()
	if v.baseProfile == "desktop" {
		v.checkAtop()
	}

	if v.has("ghostty") {
		v.checkSymlink(".config/ghostty/config")
		v.checkSymlink(".config/xdg-terminals.list")
	}
	if v.has("fastfetch") {
		v.checkSymlink(".config/fastfetch/config.jsonc")
	}
	if v.has("desktopXdg") {
		v.checkWritableRegularFile(".config/mimeapps.list")
		v.checkRegularPath(".local/share/applications/mimeapps.list", "%s is a materialized MIME policy fallback", "%s should be a regular MIME policy fallback")
		v.checkSymlink(".config/user-dirs.dirs")
		v.checkSymlink(".config/user-dirs.locale")
	}
	if v.has("gui") {
		v.checkGUIFiles()
		v.checkMutableKDEConfig()
		v.checkRimeStaticPayload()
	}
	if v.has("portal") {
		v.checkSymlink(".config/xdg-desktop-portal/portals.conf")
	}
	if v.has("flatpak") {
		v.checkSymlink(".local/share/flatpak/overrides/global")
	}
	if v.has("fonts") {
		v.checkFonts()
	}

	v.checkWritableRegularFile(".gitconfig")

	if v.has("fonts") {
		v.checkRegularPath(".config/fontconfig/fonts.conf", "%s is materialized for Flatpak", "%s should be a regular file for Flatpak compatibility")
		if !hasSymlinkGlob(filepath.Join(v.home, ".config", "fontconfig", "conf.d"), "*-hm-*.conf") {
			v.pass("%s snippets are materialized for Flatpak", filepath.Join(v.home, ".config", "fontconfig", "conf.d"))
		} else {
			v.fail("%s snippets should not be store symlinks for Flatpak compatibility", filepath.Join(v.home, ".config", "fontconfig", "conf.d"))
		}
	}

	if v.has("gui") {
		v.checkMaterializedGUI()
		v.checkPointerCursor()
	}
	if v.has("localsend") {
		v.checkLocalSend()
	}

	if v.has("themeRuntime") {
		p := v.path(".config/ghostty/config-dankcolors")
		if isRegular(p) && !isSymlink(p) && isWritable(p) {
			v.pass("%s is writable for DMS", p)
		} else {
			v.fail("%s must be a writable regular file", p)
		}
	}

	if v.has("fastfetch") {
		v.checkFile(".config/fastfetch/assets/1544x1544_circle.png")
	}

	v.checkInteractiveShell()
	v.checkFlatpakApps()
	v.checkDesktopRuntime()
}

func (v *verifier) has(feature string) bool {
	return v.features[feature]
}

func (v *verifier) path(rel string) string {
	return filepath.Join(v.home, rel)
}

func (v *verifier) pass(format string, args ...any) {
	v.passes++
	if v.verbose {
		fmt.Printf("[ok] "+format+"\n", args...)
	}
}

func (v *verifier) fail(format string, args ...any) {
	fmt.Printf("[fail] "+format+"\n", args...)
	v.failures++
}

func (v *verifier) warn(format string, args ...any) {
	fmt.Printf("[warn] "+format+"\n", args...)
	v.warnings++
}
