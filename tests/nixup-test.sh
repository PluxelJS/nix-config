#!/usr/bin/env bash
set -euo pipefail

repo_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
nixup="$repo_root/home/files/bin/nixup"
test_root="$(mktemp -d)"
trap 'rm -rf -- "$test_root"' EXIT

fail() {
  echo "FAIL: $*" >&2
  exit 1
}

usage_spec="$("$nixup" --usage)"
[[ "$usage_spec" == *'flag "--latest"'* ]] || fail "--usage did not expose --latest"
[[ "$usage_spec" == *'flag "--check"'* ]] || fail "--usage did not expose --check"

git_init() {
  git -c init.defaultBranch=main init "$1" >/dev/null
  git -C "$1" config user.name Test
  git -C "$1" config user.email test@example.invalid
}

seed="$test_root/seed"
remote="$test_root/remote.git"
work="$test_root/work"
home="$test_root/home"
mkdir -p "$home/.config/ahdg"
git_init "$seed"

cat >"$seed/setup" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "$*" >"$HOME/setup-args"
EOF
chmod +x "$seed/setup"
echo initial >"$seed/flake.lock"
mkdir -p "$seed/tools"
cat >"$seed/tools/update-sources.py" <<'EOF'
import os, subprocess, sys
from pathlib import Path
assert sys.argv[1:] == ['--flake']
if os.environ.get('FAIL_SOURCE_UPDATE'):
    raise SystemExit('simulated asset failure')
subprocess.run(['nix', 'flake', 'update'], check=True)
Path('sources.json').write_text('updated assets\n')
EOF
echo initial >"$seed/sources.json"
git -C "$seed" add setup flake.lock sources.json tools
git -C "$seed" commit -m initial >/dev/null
git clone --bare "$seed" "$remote" >/dev/null 2>&1
git clone "$remote" "$work" >/dev/null 2>&1
git -C "$work" config user.name Test
git -C "$work" config user.email test@example.invalid

echo shell >"$home/.config/ahdg/profile"
echo updated >"$seed/flake.lock"
cp "$repo_root/profiles.json" "$seed/profiles.json"
git -C "$seed" add profiles.json
git -C "$seed" commit -am update >/dev/null
git -C "$seed" push "$remote" main >/dev/null

before="$(git -C "$work" rev-parse HEAD)"
check_output="$(HOME="$home" XDG_CONFIG_HOME="$home/.config" AHDG_NIX_REPO="$work" "$nixup" --check)"
after_check="$(git -C "$work" rev-parse HEAD)"
[[ "$before" == "$after_check" ]] || fail "--check changed HEAD"
[[ "$check_output" == *"Available Nix config updates"* ]] || fail "--check did not report update"

HOME="$home" XDG_CONFIG_HOME="$home/.config" AHDG_NIX_REPO="$work" "$nixup" >/dev/null
[[ "$(git -C "$work" rev-parse HEAD)" == "$(git -C "$seed" rev-parse HEAD)" ]] || fail "nixup did not fast-forward"
[[ "$(<"$work/flake.lock")" == updated ]] || fail "nixup did not update flake.lock"
[[ "$(<"$home/setup-args")" == "--profile shell" ]] || fail "nixup did not preserve active profile"

fake_bin="$test_root/bin"
mkdir -p "$fake_bin"
cat >"$fake_bin/nix" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
if [[ "${1:-}" == flake && "${2:-}" == update ]]; then
  printf 'latest\n' >flake.lock
  exit 0
fi
printf '%s\n' "$*" >"$HOME/nix-args"
EOF
chmod +x "$fake_bin/nix"
python3 - "$seed/profiles.json" <<'PY'
import json, sys
from pathlib import Path
path = Path(sys.argv[1])
profiles = json.loads(path.read_text())
profiles['shell']['flake'] = 'refreshed-shell'
path.write_text(json.dumps(profiles) + '\n')
PY
git -C "$seed" commit -am 'rename shell output' >/dev/null
git -C "$seed" push "$remote" main >/dev/null
PATH="$fake_bin:$PATH" HOME="$home" XDG_CONFIG_HOME="$home/.config" AHDG_NIX_REPO="$work" "$nixup" --home >/dev/null
[[ "$(<"$home/nix-args")" == *"#refreshed-shell"* ]] || fail "--home resolved the profile before updating the checkout"
rm -f "$home/nix-args"
rm -f "$home/setup-args"
if FAIL_SOURCE_UPDATE=1 PATH="$fake_bin:$PATH" HOME="$home" XDG_CONFIG_HOME="$home/.config" AHDG_NIX_REPO="$work" "$nixup" --latest >/dev/null 2>&1; then
  fail "--latest ignored an asset update failure"
fi
[[ ! -e "$home/nix-args" ]] || fail "--latest switched after an asset update failure"
PATH="$fake_bin:$PATH" HOME="$home" XDG_CONFIG_HOME="$home/.config" AHDG_NIX_REPO="$work" "$nixup" --latest >/dev/null
[[ "$(<"$work/flake.lock")" == latest ]] || fail "--latest did not update flake inputs"
[[ "$(<"$work/sources.json")" == 'updated assets' ]] || fail "--latest did not update desktop assets"
[[ ! -e "$home/setup-args" ]] || fail "--latest unexpectedly ran setup"
[[ "$(<"$home/nix-args")" == *"#refreshed-shell"* ]] || fail "--latest did not switch the active profile"

echo dirty >>"$work/flake.lock"
if HOME="$home" XDG_CONFIG_HOME="$home/.config" AHDG_NIX_REPO="$work" "$nixup" >"$test_root/dirty.out" 2>&1; then
  fail "nixup accepted a dirty checkout"
fi
grep -q "local changes detected" "$test_root/dirty.out" || fail "dirty checkout error was unclear"

dirty_check="$(HOME="$home" XDG_CONFIG_HOME="$home/.config" AHDG_NIX_REPO="$work" "$nixup" --check)"
[[ "$dirty_check" == *"Local changes currently block nixup"* ]] || fail "--check did not report dirty blocker"

git -C "$work" checkout -b local-test >/dev/null
git -C "$work" remote remove origin
local_before="$(git -C "$work" status --porcelain)"
lock_before="$(cat "$work/flake.lock")"
PATH="$fake_bin:$PATH" HOME="$home" XDG_CONFIG_HOME="$home/.config" AHDG_NIX_REPO="$work" "$nixup" --local >/dev/null
[[ "$(<"$home/nix-args")" == *"switch --flake path:$work#refreshed-shell"* ]] || fail "--local did not switch the workspace path and active profile"
[[ "$(git -C "$work" status --porcelain)" == "$local_before" ]] || fail "--local changed the checkout"
[[ "$(cat "$work/flake.lock")" == "$lock_before" ]] || fail "--local changed flake.lock"
[[ ! -e "$home/setup-args" ]] || fail "--local unexpectedly ran setup"

echo shell-minimal >"$home/.config/ahdg/profile"
PATH="$fake_bin:$PATH" HOME="$home" XDG_CONFIG_HOME="$home/.config" AHDG_NIX_REPO="$work" "$nixup" --local >/dev/null
[[ "$(<"$home/nix-args")" == *"#refreshed-shell"* ]] || fail "--local did not preserve a legacy custom profile"

echo desktop-custom >"$home/.config/ahdg/profile"
echo container >"$home/.config/ahdg/base-profile"
PATH="$fake_bin:$PATH" HOME="$home" XDG_CONFIG_HOME="$home/.config" AHDG_NIX_REPO="$work" "$nixup" --local >/dev/null
[[ "$(<"$home/nix-args")" == *"#current-container"* ]] || fail "--local did not prefer the base-profile marker"

worktree="$test_root/worktree"
git -C "$work" worktree add -b worktree-test "$worktree" >/dev/null
PATH="$fake_bin:$PATH" HOME="$home" XDG_CONFIG_HOME="$home/.config" AHDG_NIX_REPO="$worktree" "$nixup" --local >/dev/null
[[ "$(<"$home/nix-args")" == *"switch --flake path:$worktree#current-container"* ]] || fail "--local rejected a Git worktree"

echo "nixup integration tests passed"
