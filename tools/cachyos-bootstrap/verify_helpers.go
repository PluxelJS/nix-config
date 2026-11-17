package main

import (
	"os"
	"os/exec"
	"path/filepath"
	"regexp"
	"strings"
)

func (v *verifier) checkSymlink(rel string) {
	p := v.path(rel)
	if isSymlink(p) {
		v.pass("%s is managed by Home Manager", p)
	} else {
		v.fail("%s is not a Home Manager symlink", p)
	}
}

func (v *verifier) checkFile(rel string) {
	p := v.path(rel)
	if isRegular(p) {
		v.pass("%s exists", p)
	} else {
		v.fail("%s is missing", p)
	}
}

func (v *verifier) checkRegularPath(rel, okFormat, failFormat string) {
	p := v.path(rel)
	if isRegular(p) && !isSymlink(p) {
		v.pass(okFormat, p)
	} else {
		v.fail(failFormat, p)
	}
}

func (v *verifier) checkMaterializedPath(rel string) {
	p := v.path(rel)
	info, err := os.Lstat(p)
	if err == nil && (info.Mode().IsRegular() || info.IsDir()) {
		v.pass("%s is materialized for Flatpak", p)
	} else {
		v.fail("%s should be a regular file or directory for Flatpak compatibility", p)
	}
}

func (v *verifier) checkWritableRegularFile(rel string) {
	p := v.path(rel)
	if isRegular(p) && !isSymlink(p) && isWritable(p) {
		v.pass("%s is a writable regular file", p)
	} else {
		v.fail("%s must be a writable regular file", p)
	}
}

func commandOutput(name string, args ...string) string {
	out, err := exec.Command(name, args...).CombinedOutput()
	if err != nil {
		return ""
	}
	return string(out)
}

func pathExists(path string) bool {
	_, err := os.Lstat(path)
	return err == nil
}

func isSymlink(path string) bool {
	info, err := os.Lstat(path)
	return err == nil && info.Mode()&os.ModeSymlink != 0
}

func isRegular(path string) bool {
	info, err := os.Stat(path)
	return err == nil && info.Mode().IsRegular()
}

func isDir(path string) bool {
	info, err := os.Stat(path)
	return err == nil && info.IsDir()
}

func isWritable(path string) bool {
	f, err := os.OpenFile(path, os.O_WRONLY|os.O_APPEND, 0)
	if err != nil {
		return false
	}
	_ = f.Close()
	return true
}

func hasSymlinkGlob(dir, pattern string) bool {
	matches, err := filepath.Glob(filepath.Join(dir, pattern))
	if err != nil {
		return false
	}
	for _, match := range matches {
		if isSymlink(match) {
			return true
		}
	}
	return false
}

func evalSymlink(path string) string {
	resolved, err := filepath.EvalSymlinks(path)
	if err != nil {
		return ""
	}
	return resolved
}

func readFile(path string) string {
	data, err := os.ReadFile(path)
	if err != nil {
		return ""
	}
	return string(data)
}

func firstLine(path string) string {
	text := readFile(path)
	line, _, _ := strings.Cut(text, "\n")
	return strings.TrimSpace(line)
}

func fileLineMatches(path, pattern string) bool {
	re, err := regexp.Compile(pattern)
	if err != nil {
		return false
	}
	for _, line := range strings.Split(readFile(path), "\n") {
		if re.MatchString(strings.TrimSpace(line)) {
			return true
		}
	}
	return false
}

func fileContainsRegex(textOrPath, pattern string) bool {
	text := textOrPath
	if pathExists(textOrPath) {
		text = readFile(textOrPath)
	}
	re, err := regexp.Compile(pattern)
	return err == nil && re.MatchString(text)
}

func kdeViewBackground(path string) string {
	inView := false
	for _, line := range strings.Split(readFile(path), "\n") {
		line = strings.TrimSpace(line)
		if line == "[Colors:View]" {
			inView = true
			continue
		}
		if strings.HasPrefix(line, "[") {
			inView = false
		}
		if inView {
			key, value, ok := strings.Cut(line, "=")
			if ok && key == "BackgroundNormal" {
				return value
			}
		}
	}
	return ""
}
