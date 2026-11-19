package main

import (
	"path/filepath"
	"strings"
)

// Home Manager records a deployment label (for example, desktop-custom) and
// its base profile separately. Host packages and Flatpak lists use the base.
func deployedProfile(home string) (deployment, base string) {
	markerDir := filepath.Join(home, ".config", "ahdg")
	deployment = strings.TrimSpace(readFile(filepath.Join(markerDir, "profile")))
	if deployment == "" {
		deployment = "desktop"
	}
	base = strings.TrimSpace(readFile(filepath.Join(markerDir, "base-profile")))
	if base == "" {
		base = deployment
	}
	return deployment, base
}
