package main

import (
	"os"
	"path/filepath"
	"testing"
)

func testProfileMarkers(t *testing.T, deployment, base, features string) string {
	t.Helper()
	home := t.TempDir()
	t.Setenv("HOME", home)
	markerDir := filepath.Join(home, ".config", "ahdg")
	if err := os.MkdirAll(markerDir, 0o755); err != nil {
		t.Fatal(err)
	}
	for name, value := range map[string]string{
		"profile": deployment, "base-profile": base, "enabled-features": features,
	} {
		if err := os.WriteFile(filepath.Join(markerDir, name), []byte(value), 0o644); err != nil {
			t.Fatal(err)
		}
	}
	return home
}

func testProfileConfig() config {
	return config{
		Profiles: map[string]profileConfig{
			"desktop": {Flake: "current", Features: []string{"gui", "flatpak", "fonts"}},
			"shell":   {Flake: "current-shell", Features: []string{"fonts"}},
		},
		UserGroups: map[string][]string{"desktop": {"openrazer"}},
		Flatpaks:   map[string][]string{"desktop": {"org.telegram.desktop"}},
	}
}

func TestCustomDeploymentKeepsBaseProfileRequirements(t *testing.T) {
	testProfileMarkers(t, "desktop-custom\n", "desktop\n", "gui\nflatpak\n")
	v, err := newVerifier(testProfileConfig(), verifyOptions{})
	if err != nil {
		t.Fatal(err)
	}
	if v.profile != "desktop-custom" || v.baseProfile != "desktop" {
		t.Fatalf("resolved deployment/base = %q/%q", v.profile, v.baseProfile)
	}
	if !v.flatpaks["org.telegram.desktop"] || len(v.userGroups) != 1 {
		t.Fatal("custom desktop lost its base Flatpak or group requirements")
	}
	if v.has("fonts") || !v.has("gui") {
		t.Fatalf("active feature overrides not preserved: %v", v.features)
	}
}

func TestExplicitProfileDoesNotInheritOtherDeploymentFeatures(t *testing.T) {
	testProfileMarkers(t, "desktop\n", "desktop\n", "gui\nflatpak\nfonts\n")
	v, err := newVerifier(testProfileConfig(), verifyOptions{profile: "shell"})
	if err != nil {
		t.Fatal(err)
	}
	if v.profile != "shell" || !v.has("fonts") || v.has("gui") || v.has("flatpak") {
		t.Fatalf("shell verification inherited the desktop deployment: %#v", v)
	}
}

func TestExplicitBaseProfilePreservesActiveFeatureOverrides(t *testing.T) {
	testProfileMarkers(t, "shell-minimal\n", "shell\n", "")
	v, err := newVerifier(testProfileConfig(), verifyOptions{profile: "shell"})
	if err != nil {
		t.Fatal(err)
	}
	if v.profile != "shell-minimal" || v.has("fonts") {
		t.Fatalf("explicit base profile discarded active feature overrides: %#v", v)
	}
}

func TestMaintenanceDefaultsUseBaseProfile(t *testing.T) {
	testProfileMarkers(t, "desktop-custom\n", "desktop\n", "gui\n")
	a := app{cfg: testProfileConfig()}
	deps := depOptions{}
	a.fillDefaultDepProfile(&deps)
	if deps.profile != "desktop" || deps.profileExplicit {
		t.Fatalf("dependency defaults = %#v", deps)
	}
	flatpaks := flatpakOptions{}
	a.fillDefaultFlatpakProfile(&flatpaks)
	if flatpaks.profile != "desktop" {
		t.Fatalf("Flatpak defaults = %#v", flatpaks)
	}

	deps = depOptions{profile: "shell"}
	a.fillDefaultDepProfile(&deps)
	if deps.profile != "shell" || !deps.profileExplicit {
		t.Fatalf("explicit dependency profile = %#v", deps)
	}
}

func TestUnknownProfileRejectedEvenWithFeatureMarker(t *testing.T) {
	testProfileMarkers(t, "desktop\n", "desktop\n", "gui\n")
	a := app{cfg: testProfileConfig()}
	if _, err := a.featuresFor("typo", false); err == nil {
		t.Fatal("unknown profile accepted because a feature marker exists")
	}
	if _, err := newVerifier(a.cfg, verifyOptions{profile: "typo"}); err == nil {
		t.Fatal("unknown verification profile accepted")
	}
}

func TestLoadConfigUsesSharedProfiles(t *testing.T) {
	root := t.TempDir()
	if err := os.Mkdir(filepath.Join(root, "bootstrap"), 0o755); err != nil {
		t.Fatal(err)
	}
	configPath := filepath.Join(root, "bootstrap", "cachyos.toml")
	if err := os.WriteFile(configPath, []byte("[packages]\nbase = ['zsh']\n"), 0o644); err != nil {
		t.Fatal(err)
	}
	if _, err := loadConfig(configPath); err == nil {
		t.Fatal("missing shared profiles were accepted")
	}
	if err := os.WriteFile(filepath.Join(root, "profiles.json"), []byte(`{"shell":{"flake":"current-shell","features":["fonts"]}}`), 0o644); err != nil {
		t.Fatal(err)
	}
	cfg, err := loadConfig(configPath)
	if err != nil {
		t.Fatal(err)
	}
	if cfg.Profiles["shell"].Flake != "current-shell" || !stringInSlice("fonts", cfg.Profiles["shell"].Features) {
		t.Fatalf("shared profile not loaded: %#v", cfg.Profiles)
	}
	if err := validateConfig(cfg); err != nil {
		t.Fatal(err)
	}
}

func TestRegularPathCheckRejectsDirectory(t *testing.T) {
	v := &verifier{home: t.TempDir()}
	if err := os.Mkdir(v.path("config"), 0o755); err != nil {
		t.Fatal(err)
	}
	v.checkRegularPath("config", "%s is a file", "%s must be a file")
	if v.failures != 1 || v.passes != 0 {
		t.Fatal("a directory passed the regular file check")
	}
}

func TestMaterializedPathsAcceptFilesAndDirectoriesButRejectLinks(t *testing.T) {
	home := t.TempDir()
	if err := os.WriteFile(filepath.Join(home, "file"), []byte("resource"), 0o644); err != nil {
		t.Fatal(err)
	}
	if err := os.Mkdir(filepath.Join(home, "directory"), 0o755); err != nil {
		t.Fatal(err)
	}
	for link, target := range map[string]string{
		"file-link": "file", "directory-link": "directory", "broken-link": "missing",
	} {
		if err := os.Symlink(target, filepath.Join(home, link)); err != nil {
			t.Fatal(err)
		}
	}
	for _, name := range []string{"file", "directory", "file-link", "directory-link", "broken-link", "missing"} {
		t.Run(name, func(t *testing.T) {
			v := &verifier{home: home}
			v.checkMaterializedPath(name)
			valid := name == "file" || name == "directory"
			if (v.passes == 1) != valid || (v.failures == 1) == valid {
				t.Fatalf("materialized %s: passes=%d failures=%d", name, v.passes, v.failures)
			}
		})
	}
}
