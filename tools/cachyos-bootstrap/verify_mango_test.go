package main

import (
	"os"
	"path/filepath"
	"strings"
	"testing"
)

func TestMangoConfigRejectsDiagnosticsWithSuccessfulExit(t *testing.T) {
	for _, diagnostic := range []string{"", "\033[31m[ERROR]: Unknown keyword\033[0m", "[WARN]: binding conflict"} {
		t.Run(diagnostic, func(t *testing.T) {
			directory := t.TempDir()
			stub := "#!/bin/sh\nprintf '%s\\n' \"$MANGO_DIAGNOSTIC\"\n"
			if err := os.WriteFile(filepath.Join(directory, "mango"), []byte(stub), 0o755); err != nil {
				t.Fatal(err)
			}
			t.Setenv("PATH", directory)
			t.Setenv("MANGO_DIAGNOSTIC", diagnostic)
			err := validateMangoConfig("config.toml")
			if (err != nil) != (diagnostic != "") {
				t.Fatalf("diagnostic %q: error = %v", diagnostic, err)
			}
		})
	}
}

func TestMangoBindingsReadAlongsideLockBindings(t *testing.T) {
	path := filepath.Join(t.TempDir(), "bindings.toml")
	data := "[bind.default]\n'SUPER+d' = 'spawn,misterdownloadmanager'\n" +
		"[bind.default.lock]\n'XF86AudioMute' = 'spawn,dms ipc call audio mute'\n"
	if err := os.WriteFile(path, []byte(data), 0o644); err != nil {
		t.Fatal(err)
	}
	if got := mangoDefaultBinding(path, "SUPER+d"); got != "spawn,misterdownloadmanager" {
		t.Fatalf("binding = %q", got)
	}
}

func TestMangoImportRestoresPortableCopyQBinding(t *testing.T) {
	input := []byte("'Ctrl+grave' = 'spawn," + filepath.Join(os.Getenv("HOME"), ".local/bin/copyq-toggle") + "'\n")
	if got := string(normalizeMangoBindings(input)); !strings.Contains(got, "spawn,@COPYQ_TOGGLE@") {
		t.Fatalf("imported binding = %q", got)
	}
}
