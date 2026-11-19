package main

import (
	"context"
	"fmt"
	"os"
	"os/exec"
	"path/filepath"
	"regexp"
	"strings"
	"time"

	"github.com/pelletier/go-toml/v2"
)

func mangoDefaultBinding(path, key string) string {
	var config struct {
		Bind struct {
			Default map[string]any `toml:"default"`
		} `toml:"bind"`
	}
	if err := toml.Unmarshal([]byte(readFile(path)), &config); err != nil {
		return ""
	}
	value, _ := config.Bind.Default[key].(string)
	return value
}

func validateMangoConfig(path string) error {
	ctx, cancel := context.WithTimeout(context.Background(), 15*time.Second)
	defer cancel()
	out, err := exec.CommandContext(ctx, "mango", "-p", "-c", path).CombinedOutput()
	plain := regexp.MustCompile(`\x1b\[[0-9;]*m`).ReplaceAllString(string(out), "")
	if err != nil {
		return fmt.Errorf("%w: %s", err, strings.TrimSpace(plain))
	}
	if strings.Contains(plain, "[ERROR]") || strings.Contains(plain, "[WARN]") {
		return fmt.Errorf("%s", strings.TrimSpace(plain))
	}
	return nil
}

func (v *verifier) checkMangoSession() {
	signature := os.Getenv("MANGO_INSTANCE_SIGNATURE")
	pid := regexp.MustCompile(`^mango-([0-9]+)\.sock$`).FindStringSubmatch(filepath.Base(signature))
	if len(pid) != 2 {
		return
	}
	executable, err := exec.LookPath("mango")
	if err != nil {
		return
	}
	installed, installedErr := os.Stat(executable)
	running, runningErr := os.Stat(filepath.Join("/proc", pid[1], "exe"))
	if installedErr == nil && runningErr == nil && !os.SameFile(installed, running) {
		v.warn("Mango was upgraded; log out and back in to replace the old compositor")
	}
	for _, unit := range []string{"mango-session.target", "dms.service"} {
		if commandOK("systemctl", "--user", "--quiet", "is-active", unit) {
			v.pass("Mango session unit %s is active", unit)
		} else {
			v.fail("Mango session unit %s is inactive; inspect journalctl --user -t mango-autostart", unit)
		}
	}
}
