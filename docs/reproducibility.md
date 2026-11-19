# Reproducibility and rollback

The repository recreates the declared environment on x86_64 CachyOS/Arch.
The locks cover the Nix closure and custom downloads. Host repositories,
Flatpak remotes, mise installations and application state have separate
lifecycles.

## Locked inputs

| Input | Lock | What is preserved |
| --- | --- | --- |
| nixpkgs, Home Manager, nixGL, agenix, dev-runtime | `flake.lock` | Git revisions and NAR hashes, including transitive inputs |
| Custom application archives and Rime resources | `sources.json` | File hashes, concrete release asset IDs or Git revisions |
| Code Studio editor and Zsh archives | Flatpak manifest URL and SHA-256 | Exact archive contents; SDK branch selects a rolling Flatpak runtime |
| Native config, scripts and custom font | Git commit | Repository contents |

ChatGPT currently provides a mutable `latest` URL. The hash detects changed
bytes, but an old lock needs a retained store output or binary cache after
upstream replaces that file. Release assets can also disappear; hashes verify
content, not future availability.

Build the current user's full Nix closure with:

```bash
nix build --impure path:.#homeConfigurations.current.activationPackage
```

Home Manager `home.stateVersion` controls compatibility defaults and migration
behavior. It is not a package version request; do not bump it to update apps.

## Wanxiang resources

`wanxiang-base` resolves a stable release to its asset ID and hash.
`wanxiang-grammar` discovers the zh-Hans model through `LTS` and locks the
concrete asset ID. Nix combines these with the repository's schema patches,
default config and phrases, then creates `.nix-resource-manifest.sha256`.

Activation refreshes the static payload and preserves Rime build output,
sync state, installation metadata and user dictionaries. `setup --verify`
checks the manifest and the selected grammar. The large grammar is downloaded
instead of committed; retain its fixed-output derivation in a binary cache if
reproduction must survive upstream removal.

## Rolling inputs and local state

Host/AUR packages follow their current repositories. Flathub apps follow
their remotes; the Code Studio SDK follows its declared branch. Mise owns
writable tool requests and installs. Pin project tool versions and commit
`mise.lock` where needed. Container images and enabled services belong to the
dev-runtime workspace and are not updated by changing `flake.lock`. Mark Shot
downloads its OCR models and inference runtime on first use; those files are
local application data, outside the locked Nix closure.

These are local state and need separate backups:

- Git identity, OAuth credentials, wallet contents and GitHub CLI accounts.
- dev-runtime workspace, service secrets, databases and Podman data.
- Rime user dictionaries and sync data.
- Flatpak application homes, browser profiles, IDE history and device pairing.

Nix rollback restores the retained generation's packages and managed policy.
It does not roll back mise, host/Flatpak upgrades, wallet state or databases,
and cannot undo database schema migrations. Removing old generations removes
their rollback roots. See [operations](operations.md#backups-and-cleanup).
