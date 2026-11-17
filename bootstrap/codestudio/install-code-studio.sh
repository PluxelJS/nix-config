#!/usr/bin/env bash
set -euo pipefail

repo_root="${1:-$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)}"
script_dir="$repo_root/bootstrap/codestudio"
manifest="$script_dir/io.github.trumank.CodeStudio.yml"
build_dir="${XDG_CACHE_HOME:-$HOME/.cache}/ahdg-code-studio-flatpak-build"
state_dir="${XDG_CACHE_HOME:-$HOME/.cache}/ahdg-code-studio-flatpak-state"
repo_dir="${XDG_DATA_HOME:-$HOME/.local/share}/ahdg/flatpak-repos/code-studio"
remote_name="ahdg-code-studio"

if [[ ! -f "$manifest" ]]; then
  echo "run from the repository root" >&2
  exit 1
fi

for dependency in flatpak flatpak-builder python3; do
  if ! command -v "$dependency" >/dev/null 2>&1; then
    echo "$dependency is required" >&2
    exit 1
  fi
done

# Read app/runtime references from the builder's parsed manifest so upgrades
# cannot install an old SDK while building against a different branch.
manifest_json="$(flatpak-builder --show-manifest "$manifest")"
manifest_refs="$(python3 -c '
import json, sys
manifest = json.load(sys.stdin)
branch = manifest["runtime-version"]
print("\t".join((manifest["id"], manifest["sdk"] + "//" + branch,
                 manifest["runtime"] + "//" + branch)))
' <<< "$manifest_json")"
IFS=$'\t' read -r app_id sdk_ref app_runtime_ref <<< "$manifest_refs"

for runtime_ref in "$sdk_ref" "$app_runtime_ref"; do
  if ! flatpak --user info "$runtime_ref" >/dev/null 2>&1 &&
     ! flatpak --system info "$runtime_ref" >/dev/null 2>&1; then
    flatpak --user install -y flathub "$runtime_ref"
  fi
done

mkdir -p "$(dirname "$repo_dir")"
# Avoid rofiles-fuse mount failures on repeated local rebuilds. The normal
# copy-based cache works without depending on the user's FUSE mount state.
# Keep builder state outside the checkout so path: flakes do not copy its cache.
flatpak-builder --state-dir="$state_dir" --disable-rofiles-fuse --force-clean --repo="$repo_dir" "$build_dir" "$manifest"
flatpak --user remote-add --if-not-exists --no-gpg-verify --no-enumerate "$remote_name" "file://$repo_dir"

installed_origin="$({
  flatpak --user list --app --columns=application,origin 2>/dev/null || true
} | awk -F '\t' -v app="$app_id" '$1 == app { print $2; exit }')"

if [[ -n "$installed_origin" && "$installed_origin" != "$remote_name" ]]; then
  # Flatpak refuses --or-update across remotes. --reinstall switches the
  # package origin without deleting its app-private home or user data.
  flatpak --user install -y --reinstall "$remote_name" "$app_id"
else
  flatpak --user install -y --or-update "$remote_name" "$app_id"
fi

update-desktop-database "$HOME/.local/share/applications" >/dev/null 2>&1 || true

echo "Installed $app_id"
