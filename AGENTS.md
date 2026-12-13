# AGENTS.md

This repo is a personal home-manager flake for Arch Linux (standalone, no NixOS). It contains a native terminal dev environment — fish, tmux, NvChad, lazygit, lazysql, yazi, starship, zoxide, fastfetch, ffmpeg, cava, bitwarden-cli, btop, git/gh, plus the OpenCode CLI config bundle (presets, AGENTS.md, skills) — formerly the separate Fornax flake, now migrated here as a home-manager module. The old `Axenide/Fornax` repo is archived and no longer used; do not reintroduce it as a submodule or input.

Global agent rules (commit style, branch safety, comments policy, language) live in `opencode/AGENTS.md` and are inherited automatically through `opencode/opencode.jsonc` (`"instructions": ["./AGENTS.md"]`). Do not duplicate them here.

## Profiles

- `home-manager switch --flake .#full` (or bare `--flake .`, which selects `homeConfigurations."<user>@<host>"` / `"<user>"`) — terminal environment plus desktop extras.
- `home-manager switch --flake .#term` — terminal environment only, for TTY-only devices.

Both are built by `mkHome` in `flake.nix` from a per-device parameter file (`hosts/desktop.nix`, `hosts/term.nix`: `username`, `hostname`). Architecture is selected by attribute suffix (`term-x86_64-linux`, `term-aarch64-linux`, likewise `full-*`); the unsuffixed `term`/`full` default to `x86_64-linux`. A single auto-detecting `#term` is not possible in pure flake evaluation (`builtins.currentSystem` is impure and stripped unless `--impure` is passed). Shared modules never hardcode a username or system; they use `config.home.homeDirectory` and `$HOME`.

## Build & Run

- `nix flake check --no-build` — type/eval check across all outputs (preferred; cheap).
- `home-manager build --flake .#full` / `.#term` — real instantiation test for each profile.
- `nix develop` — dev shell with the formatters/linters from `toolingPackages` (stylua, alejandra, shfmt, black, isort, pyright, gopls, nixd, nodejs, prettier, …). Use this when editing the flake itself.
- `nix flake update` — bumps all inputs. Revalidate afterwards: the pinned OpenCode CLI version in `modules/term/packages.nix` and the cliamp `outputHash` in `flake.nix` are version-sensitive.

## Layout

- `flake.nix` — inputs and outputs. `mkHome { username, system, hostname, homeDirectory, stateVersion, extraModules }` builds a `homeManagerConfiguration` from `modules/term` plus optional extras. Also defines `packages.<system>.{nvchad,cliamp,blender-mcp}` (nvchad is the default package), `devShells.default` (the `toolingPackages` set), and the per-system term derivations (`nvchadFor`, `cliampFor`, `blenderMcpFor`) passed to the modules as `termPkgs`.
- `hosts/<device>.nix` — the only place concrete `username`/`hostname` values live, one file per device. Architecture comes from the configuration attribute suffix in `flake.nix` (`desktopFor`/`termFor`), not from these files. `full` is exposed as `full`, `"<user>"` and `"<user>@<host>"`; `term` as `term` (plus `"<user>@<host>"` when its host file sets a hostname).
- `modules/term/` — the terminal module, split by concern:
  - `fish.nix` — `programs.fish` (shell init, colors, aliases, inline functions incl. the Bitwarden secrets workflow) and `programs.starship`.
  - `tmux.nix` — `programs.tmux`; `tmux/tmux.conf` + `tmux/minimal.conf` are concatenated into `extraConfig`.
  - `nvim.nix` — the `installNvChad` activation hook.
  - `opencode.nix` — agent-skills wiring (local `skills/` + pinned `cloudflare-skills`), the OpenCode XDG bundle derivation, and the `syncOpencodeConfig` hook.
  - `packages.nix` — `home.packages` (extra/tooling packages, pinned bun, OpenCode CLI binary, nvchad/cliamp/blender-mcp), session variables and paths, btop XDG config.
  - `activation.nix` — `refreshTmux`, `setupNpm`, `setupCliamp` hooks.
- `lib/default.nix` — pure config: `configPaths`, `extraPackages`, `toolingPackages`, `tmuxPlugins`, `nvchadConfig`, `secretsFile`.
- `tmux/tmux.conf` + `tmux/minimal.conf` — tmux configuration (see tmux notes below).
- `nvim/nvchad-starter/` — vendored NvChad v2.5 starter, locally customized. Theme: `wallsync` (`lua/chadrc.lua`).
- `btop/btop.conf` — symlinked to `~/.config/btop/btop.conf` via `xdg.configFile`.
- `cliamp/config.toml` — NOT managed by `xdg.configFile`: cliamp rewrites it in place, which fails against a read-only store symlink. The `setupCliamp` hook copies it as a regular writable file on every switch (resetting runtime state to the repo value).
- `opencode/` — OpenCode CLI config bundle: `opencode.jsonc` (host config, MCP servers, plugin), `oh-my-opencode-slim.jsonc` (presets `openai`, `openai-luna`, `openai-astra`, `opencode-free`; active preset `openai`), `AGENTS.md` (global rules), own `.gitignore`.
- `skills/` — local OpenCode skills (`rust-gtk4-expert`), materialized to `~/.config/opencode/skills/` on every switch via `agent-skills-nix`. Remote skills come from the pinned `cloudflare-skills` input (`cloudflare`, `wrangler`, `workers-best-practices`).
- Root `.gitignore` only ignores `result` / `result-*` (Nix build symlinks). Don't add generated Nix store paths to commits.

## Flake Inputs

- `nixpkgs` (`nixpkgs-unstable`) — package source.
- `home-manager` — builds both profiles.
- `nix4nvchad` — builds `packages.<system>.nvchad` from the vendored starter.
- `agent-skills` (`github:Kyure-A/agent-skills-nix`) — discovers, selects and syncs skills into agent targets.
- `llm-agents` (`github:numtide/llm-agents.nix`) — source of the OpenCode CLI binary (auto-bumped daily; the version actually installed is pinned in `modules/term/packages.nix`).
- `cliamp` — source of `packages.<system>.cliamp`, built with Go 1.27 and a pinned module hash in `flake.nix`.
- `cloudflare-skills` (`github:cloudflare/skills`, non-flake) — Cloudflare skills source.
- `blender-mcp` (`git+https://projects.blender.org/lab/blender_mcp`, non-flake) — Blender MCP server binary.

## Activation Hooks

All hooks are `entryAfter ["linkGeneration"]` so they run after symlinks are in place:

- `refreshTmux` — if a tmux server is alive, updates `default-shell` + global `SHELL` to the new fish and re-sources `~/.config/tmux/tmux.conf`. Existing panes are untouched.
- `syncOpencodeConfig` — overwrites `~/.config/opencode/{opencode.jsonc, oh-my-opencode-slim.jsonc, AGENTS.md}` from the repo on every switch. The repo is the source of truth; local edits there are wiped. Anything else under `~/.config/opencode/` (e.g. `skills/`, `commands/`) is left alone.
- `setupNpm` — pins `~/.npmrc` prefix/global-prefix to `~/.cache/npm/global`, required for `npm i -g` under Nix's read-only `nodejs`.
- `setupCliamp` — overwrites `~/.config/cliamp/config.toml` from the repo on every switch (see Layout).
- `installNvChad` — replaces `~/.config/nvim` with the config from the freshly built nvchad package on every switch. Local edits are discarded; use home-manager generations to roll back.

## Adding a Tool / Function / Skill

**Tool** (CLI binary in the home environment):

1. Add the nixpkgs package to `extraPackages` in `lib/default.nix` — wired into `home.packages` by `modules/term/packages.nix`.
2. Dev tooling that should also be available inside nvim goes in `toolingPackages` (reused by `extraPackages` and `nvchadConfig.extraPackages`).

**Fish function**: add it inline in `programs.fish.functions` in `modules/term/fish.nix`. No `xdg.configFile` registration needed — home-manager writes them to `~/.config/fish/functions/` directly.

**Skill**: drop a directory under `skills/<name>/` with a `SKILL.md` (frontmatter `name` must match the directory name). It auto-flows into `~/.config/opencode/skills/` via `agent-skills-nix`.

**Slim preset**: edit `opencode/oh-my-opencode-slim.jsonc` (repo is source of truth; the live file gets overwritten on switch).

## Secrets Workflow

Fish functions in `modules/term/fish.nix`. Storage: `~/.local/share/secrets/fish.fish` (chmod 600 after restore). All vault-touching commands start from `bw-auth`, which checks `bw status` (NOT `bw login --check`, which succeeds with a stale session): unauthenticated/failed → `bw logout` + `bw login --raw`; locked → `bw unlock --raw` (fallback to fresh login); then a guarded `bw sync`. Item lookups always go through `bw-item-id <name>` (exact-name filter) then `bw get item <id>` — never `bw get item <name>`, which substring-matches (e.g. `fish-secrets-backup` when asked for `fish-secrets`).

- `restore-secrets` — downloads the `fish-secrets` Bitwarden item to the local file.
- `update-secrets` — uploads the local file to `fish-secrets`, after first backing up the previous vault value to `fish-secrets-backup` and verifying the upload (`bw sync` + re-fetch + `cmp`). One confirmation before any vault write; temp files are `shred -u`'d. Requires `jq`.
- `restore-backup-secrets` — recovery path: downloads `fish-secrets-backup` locally (no vault writes), showing a diff against the current local file.
- `clean-secrets` — `rm` + `rmdir`.
- `shred-secrets` — `shred -u -v -z -n 3` + `rmdir`.

## Neovim

NvChad v2.5 (`nvim/nvchad-starter/init.lua` pins `branch = "v2.5"`). Format Lua with stylua per `nvim/nvchad-starter/.stylua.toml`: column 120, 2-space indent, `Unix` line endings, double quotes preferred, `call_parentheses = "None"`. Theme: `wallsync` (`lua/chadrc.lua`); the generated theme file is written by the WallSync plugin to `~/.local/share/nvim/lazy/base46/lua/base46/themes/wallsync.lua`.

## tmux

- Prefix is `C-Space`, not the default `C-b` (`tmux/tmux.conf`).
- `vim-tmux-navigator` (C-hjkl) is loaded conditionally on both `$TMUX_PLUGIN_DIR/share/tmux-plugins/...` (nixpkgs layout) and `~/.tmux/plugins/...` (Home Manager flat layout). Do not collapse those two `if-shell` checks; commit `1068e9b` was a fix for this exact path. (That commit is in the archived Fornax repo's history; the config itself lives here now.)
- Plugins via `tmuxPlugins` in `lib/default.nix`: `sensible`, `yank`, `vim-tmux-navigator`.
- `allow-passthrough on` is required for yazi.

## OpenCode Sub-bundle

`opencode/opencode.jsonc` enables remote MCP servers `context7`, `deepwiki`, `gitmcp`, `excalidraw`, the five Cloudflare ones (first use of the account-scoped ones triggers OAuth via `opencode mcp auth cloudflare`), plus local `nixos` and `blender`. It also loads the browser annotation plugin and `oh-my-opencode-slim@latest`. `permission: "allow"` (all tool calls auto-approved — be careful), `lsp: true`, `instructions: ["./AGENTS.md"]`.

Presets in `oh-my-opencode-slim.jsonc` (active: `openai`):

- `openai` — sol/luna mix (orchestrator, oracle and fixer on `gpt-6.2-sol`).
- `openai-luna` — everything on `gpt-6-luna` (formerly `openai-small`).
- `openai-astra` — everything on `gpt-6.3-astra`.
- `opencode-free` — free models (`muse-ember-1.1-free`, `deepseek-v4.1-flash-free`), extends `openai`.

Slim requires OpenCode 2.4.3 or newer; `modules/term/packages.nix` pins the CLI to 2.4.6 using official platform tarballs and their hashes. To bump, change `opencode2Version` there and regenerate both hashes (`nix-prefetch-url` on the npm tarballs for linux-x64 / linux-arm64). Bump the `llm-agents` input separately with `nix flake update llm-agents` (its bot tracks upstream daily) — but the installed binary stays at the pinned version until the pin is bumped.

Materialization: the `syncOpencodeConfig` hook copies `opencode.jsonc`, `oh-my-opencode-slim.jsonc` and `AGENTS.md` from a derivation built in `modules/term/opencode.nix`; `agent-skills` materializes `skills/` via its own hook. The `opencode` binary is installed at `~/.nix-profile/bin/opencode` via `home.packages`, retaining its Nix runtime wrappers.

## Verify After Edits

There is no CI, no test suite, and no pre-commit hook. The correctness loop is Nix evaluation:

- `nix flake check --no-build` — type/eval check across all outputs (preferred; cheap).
- `home-manager build --flake .#full` and `.#term` — real instantiation tests.
- After Lua edits, run `stylua --check <changed>` (config at `nvim/nvchad-starter/.stylua.toml`).
- After fish/tmux/Slim config edits, do a `home-manager switch` and smoke-test (the `refreshTmux` hook keeps panes alive).

## Bumping the Pinned Bun

Bun is pinned in `modules/term/packages.nix` via `fetchurl` against the official GitHub release zip. To bump, change `bunVersion` and regenerate both `sha256` with `nix-prefetch-url` (linux-x64 and linux-aarch64 zips).

## Known Non-portable Bits

User-specific assumptions that will fail on a fresh machine. Do not "fix" them for portability unless asked.

- `fish/config.fish` (live config, not in this repo) — `conda-on` hardcodes `/home/adriano/.local/share/miniforge3/bin/conda`.
- `fish/aliases.fish` (live config) — `anifetch` references `~/.adrien.gif`.
- `fish/config.fish` (live config) — assumes `~/.cache/.bun/bin`, `~/.bun/bin`, and `~/.local/share/go/bin` exist on PATH.
