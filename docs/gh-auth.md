# Git OAuth and GitHub CLI

Home Manager declares Git's HTTPS helper chain in `home/modules/git.nix`:

| Profile | Storage helper | Login helper |
| --- | --- | --- |
| Desktop GUI | Patched `git-credential-libsecret`, using the desktop Secret Service/KWallet | `git-credential-oauth` browser flow |
| Shell/container | Git memory cache, timeout 2,592,000 seconds (30 days) | OAuth device flow |

The chain resets inherited helpers, reads storage first, then requests OAuth
when needed. Helpers use absolute Nix store paths so sandbox Git can call
them. Desktop credentials survive reboots if the wallet is available and
unlocked. The memory cache is lost on daemon exit or reboot. Neither policy
extends a provider's token lifetime; expiry, revocation and organization
rules still apply. Refresh tokens can renew access when the provider supports
them.

## Use HTTPS

Authenticated fetch/push opens login on first use and then reuses storage.
For an existing SSH remote:

```bash
git remote set-url origin https://github.com/OWNER/REPO.git
```

Remote URLs remain checkout-local. Custom GitLab/Gitea/Forgejo hosts may need
the helper's upstream OAuth application setup.

Git author identity stays in writable `~/.gitconfig`; managed policy is
included from `~/.config/git/config`. Configure name/email per account.

## GitHub CLI

`gh` has separate API authentication and writable state in `~/.config/gh/`:

```bash
gh auth login --web --git-protocol https
gh auth status
```

Home Manager sets HTTPS clone defaults. Avoid `gh auth setup-git` and
`git credential-oauth configure`: they add a second local helper policy.

## Migration and diagnostics

Activation removes known old bare `libsecret`/`oauth` helpers and former
GitHub/Gist `gh auth git-credential` entries from regular `~/.gitconfig`,
backing it up once as `~/.gitconfig.pre-nix-oauth.bak`. Identity, custom
helpers, includes and wallet contents are preserved. Custom local helpers can
still alter the effective chain.

```bash
git config --show-origin --get-all credential.helper
git config --show-origin --get-regexp '^credential\..*helper$'
```

If a separately installed `nix profile` entry conflicts with the managed
OAuth executable, remove that duplicate package before switching. Removing
the package does not remove stored credentials.

The local wallet patch keeps reads, writes and erases on the same Secret
Service. Without it, Flatpak libsecret can write to an app-private backend
while later reads use the shared wallet, causing repeated login prompts.
Private-backend tokens are not automatically imported; a new login writes
to the shared wallet.

Code Studio and managed JetBrains IDEs use host Git/GitHub configuration and
wallet access. Restart Code Studio after mount changes or an atomic host
`.gitconfig` replacement. See [IDE integration](ide-integration.md).

`tests/git-wallet-flatpak-test.py` verifies approval, a second process reading
the credential, host/sandbox reuse, rejection and expired-token handoff. Set
`CODESTUDIO_TEST_INSTANCE` to a running instance and
`CODESTUDIO_TEST_ENV_PID` to its editor host PID. The test uses fake tokens
and unique `.invalid` hosts, then removes its entries. Keep credential-fill
output and verbose auth traces private because they can contain tokens.
