# .axanor - Axenide's athanor

Personal home-manager configuration for Arch Linux, with a native terminal
development environment (formerly the separate **Fornax** flake, now migrated
into this repo as `modules/term`; the old Fornax repo is archived).

The terminal environment includes:

- fish + starship, tmux
- NvChad (nvim), lazygit, lazysql, yazi
- zoxide, fastfetch, cava, ffmpeg, btop
- cliamp, bitwarden-cli, git/gh
- OpenCode CLI + bundled config, presets and skills

## Install

Two profiles, built by `mkHome` in `flake.nix` from per-device parameter
files in `hosts/`:

```bash
# Full setup (terminal + desktop extras). Bare `--flake .` also works:
# home-manager selects homeConfigurations."<user>@<host>".
home-manager switch --flake .#full

# Terminal only, e.g. TTY-only devices:
home-manager switch --flake .#term
# On ARM devices use the arch-suffixed attribute instead:
# home-manager switch --flake .#term-aarch64-linux
```

On every switch:

- `~/.config/opencode/{opencode.jsonc, oh-my-opencode-slim.jsonc, AGENTS.md}` is overwritten from this repo (source of truth).
- `~/.config/opencode/skills/` is populated by `agent-skills-nix` from `skills/` plus the pinned Cloudflare skills input.
- `~/.config/nvim` is replaced from the freshly built NvChad package.
- `~/.config/cliamp/config.toml` is reset to the writable copy from this repo.
- If a tmux server is alive, `default-shell` + global `SHELL` are updated to the new fish and the config is re-sourced — non-destructive, your panes stay.

## Cliamp plugins

On switch, Home Manager installs and approves missing Axworker and YouTube
Music WASM plugins. It builds Axworker and uses the YouTube Music artifact
from `Axenide/provider-ytmusic`, both from the repositories in `flake.lock`.
Existing WASM installs and their trust settings are left alone. Restart
Cliamp to load new plugins.

Cliamp 3 ignores the old Axworker Lua plugin. The WASM version still uses
`AXWORKER_URL` and `AXWORKER_SECRET`. For Google OAuth, export `YT_CLIENT_ID`
and `YT_CLIENT_SECRET` in the environment that launches Cliamp. A secret
already saved with `cliamp setup ytmusic` takes precedence.

## Working on this config

```bash
nix flake check --no-build   # eval check across all outputs
nix develop                  # stylua, alejandra, shfmt, black, pyright, gopls, nixd, …
```
