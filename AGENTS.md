# AGENTS.md

Personal standalone home-manager flake for Arch Linux (no NixOS) with a native terminal dev environment (fish, tmux, NvChad, OpenCode bundle). The former Fornax flake now lives here as `modules/term`; the old `Axenide/Fornax` repo is archived — do not reintroduce it as an input or submodule.

Global agent rules live in `opencode/AGENTS.md`, inherited via `opencode/opencode.jsonc` (`"instructions": ["./AGENTS.md"]`); do not duplicate them here. Note this root `AGENTS.md` is repo instructions only — it is **not** the file copied to `~/.config/opencode/AGENTS.md`.

## Profiles and verification

- `home-manager switch --flake .#full` (bare `--flake .` also works: selects `"<user>@<host>"`) and `home-manager switch --flake .#term`.
- `home-manager switch --flake .#nixmux` is the same `term` module set adapted for the Termux/Nixmux proot on the phone (aarch64-linux, HM username `adriano`, home `/home`; the proot OS user stays `nixmux`); it adds `modules/nixmux.nix` via `extraModules`.
- Architecture is selected by attribute suffix (`term-x86_64-linux`, `full-aarch64-linux`, …); unsuffixed `term`/`full` default to `x86_64-linux`. Pure flake eval cannot auto-detect the system (`builtins.currentSystem` is stripped), so do not try to make `#term` auto-detect.
- Trap: today `#full` and `#term` build the **same** module set. `mkHome` accepts `extraModules`, but neither `desktopFor` nor `termFor` passes any, and its `hostname` argument is unused in the body — host files only drive attribute alias names (`full`/`"<user>"`/`"<user>@<host>"`, `term`, plus `"<user>@<host>"` only when `hosts/term.nix` sets a hostname). Desktop extras would go through `extraModules` in `desktopFor`.
- Shared modules must never hardcode a username or system; use `config.home.homeDirectory` and `$HOME`. Concrete `username`/`hostname` live only in `hosts/<device>.nix`.
- No CI, test suite, or pre-commit hook. Correctness loop is Nix evaluation:
  - `nix flake check --no-build` — eval check across all outputs (cheap; add `--all-systems` to include aarch64).
  - `home-manager build --flake .#full` / `.#term` — real instantiation per profile.
  - `nix develop` — shell with `toolingPackages` (formatters/linters); use it when editing the flake.
  - After Lua edits: `stylua --check <changed>` (config: `nvim/nvchad-starter/.stylua.toml`).
  - After fish/tmux/Slim config edits: `home-manager switch` and smoke-test.

## Wiring

- `flake.nix` — inputs/outputs. `mkHome { username, system, hostname, homeDirectory, stateVersion, extraModules, nixpkgsOverlays, termPkgsOverlays, homePackagesFilter }` builds a `homeManagerConfiguration` from `./modules/term` plus extras. Per-system derivations `nvchadFor`/`cliampFor`/`blenderMcpFor` are passed to modules as `termPkgs` via `extraSpecialArgs`; `packages.<system>.default` is nvchad.
- `lib/default.nix` — pure config imported as `{ lib }`: `configPaths`, `extraPackages`, `toolingPackages`, `tmuxPlugins`, `nvchadConfig`, `secretsFile`.
- `modules/term/` (imported by `default.nix`) — `fish.nix` (`programs.fish` shellInit/aliases/secrets workflow, `programs.starship`), `tmux.nix` (`extraConfig` shim `source-file`s the live `tmux/tmux.conf` + `tmux/minimal.conf` from the repo), `nvim.nix`, `opencode.nix`, `packages.nix` (`home.packages`, session vars/paths, btop `xdg.configFile`), `activation.nix`.
- `modules/nixmux.nix` — Nixmux-only adaptations on top of `term` (imported via `extraModules` by `nixmuxFor` in `flake.nix`): hand-written `.bashrc`/`.bash_profile` with starship-bash init instead of HM's bash module (Nixmux logs in with bash, not fish; the HM bash module would pull `bash-interactive`, which clashes with the base profile's bash), `USER=adriano` session variable (HM activation refuses to run as the proot `nixmux` user) and `home.backupFileExtension` (pre-HM files like `.bash_profile` get backed up instead of clobbered), `PULSE_SERVER` + `~/.asoundrc` ALSA→PulseAudio bridge to Termux, `xdg-user-dirs` for the fish `shellInit`, `python3Minimal` for `ax-update` (not in the base profile; full `python3` would compile CPython under proot), and an `xdg-open` shim (plus `BROWSER`) that SSHes to the Termux `sshd` to run `termux-open-url` (binder intents fail under proot, so cliamp OAuth cannot open the browser directly), `coreutils` filtered out of `home.packages` (the nixmux base profile already ships it and HM's combined profile would clash on `bin/[`), and proot workarounds (no fish completions generation; `fastmcp`/`fastmcp-slim`/`mcp-nixos` install checks disabled via the `nixmuxOverlay` in `flake.nix`, applied through `mkHome`'s `nixpkgsOverlays`/`termPkgsOverlays` (the latter also covers the `nvchad` closure, which carries its own `mcp-nixos`/`fastmcp`), because their pytest suites crash/fail under proot).
- Trivial text config (JSON/JSONC, TOML, fish functions, btop) lives in the repo and reaches `$HOME` as out-of-store symlinks (`mkOutOfStoreSymlink` to `${config.home.homeDirectory}/.axanor/...`), so edits apply without a switch. Tmux reaches the same goal through the `source-file` shim because home-manager always generates `~/.config/tmux/tmux.conf` itself.
- `cliamp/config.toml` is deliberately **not** `xdg.configFile`: cliamp rewrites it in place, which fails against a read-only store symlink.
- Root `.gitignore` ignores only `/result` (the `home-manager build` symlink). Do not commit Nix store paths.

## Source of truth on every switch — edit the repo, not the live files

`~/.config/opencode/{opencode.jsonc, oh-my-opencode-slim.jsonc, AGENTS.md}`, `~/.config/starship.toml`, `~/.config/btop/btop.conf` and the `fish/functions/*.fish` files are out-of-store symlinks into this repo — editing the repo file is immediately live, no switch needed (the `removeStrayOpencodeJson` hook only deletes a stray `opencode.json`).

All remaining hooks are `entryAfter ["linkGeneration"]`:

- agent-skills — materializes `skills/` (all local skills) plus the pinned `cloudflare`/`wrangler`/`workers-best-practices` from the `cloudflare-skills` input into `~/.config/opencode/skills/`.
- `installNvChad` — `rm -rf ~/.config/nvim` and replaces it from the nvchad package built from `nvim/nvchad-starter/`. Edit the starter, not `~/.config/nvim`.
- `setupCliamp` — overwrites `~/.config/cliamp/config.toml` with the repo copy as a writable file, resetting runtime state on every switch.
- `installCliampPlugins` — installs and trusts the Axworker and forked YouTube Music WASM plugins when missing, without replacing existing installs.
- `refreshTmux` — if a tmux server is alive, updates `default-shell` + global `SHELL` to the new fish and re-sources the config; existing panes are untouched.
- `setupNpm` — writes `~/.npmrc` pinning prefix to `~/.cache/npm/global`, required for `npm i -g` under Nix's read-only nodejs.

## Adding things

- **Tool**: add the nixpkgs package to `extraPackages` in `lib/default.nix` (wired into `home.packages` by `modules/term/packages.nix`). If it must also be in the dev shell and inside nvim, put it in `toolingPackages` instead — `extraPackages` already includes `toolingPackages`.
- **Fish function**: add `fish/functions/<name>.fish` in the repo and register it in the `xdg.configFile."fish/functions/<name>.fish"` symlinks at the end of `modules/term/fish.nix` — it is live immediately, no switch needed. Only functions that must interpolate store paths (currently `cliamp-setup-*`) stay inline in `programs.fish.functions`.
- **Skill**: drop `skills/<name>/SKILL.md` with frontmatter `name` matching the directory name; it auto-flows via agent-skills. Do not copy `skills/bubbletea-go-tui-builder/` as a template — it has no frontmatter.
- **Slim preset**: edit `opencode/oh-my-opencode-slim.jsonc`; the active preset is its top-level `"preset"` field (presets/models change often — read the file rather than trusting any list).

## Secrets workflow (fish.nix)

Storage: `~/.local/share/secrets/fish.fish` (chmod 600 after restore), sourced by `shellInit` if present.

- Always go through `bw-auth` first. It checks `bw status` (never `bw login --check`, which succeeds with a stale session): empty/unauthenticated → `bw logout` + `bw login --raw`; locked → `bw unlock --raw` with fresh-login fallback; then a guarded `bw sync`.
- Item lookups must go through `bw-item-id <name>` (exact-name filter) then `bw get item <id>` — never `bw get item <name>`, which substring-matches (e.g. `fish-secrets-backup` for `fish-secrets`).
- `restore-secrets` downloads `fish-secrets`; `restore-backup-secrets` downloads `fish-secrets-backup` locally only (no vault writes) and diffs against the current local file.
- `update-secrets` backs up the previous vault value to `fish-secrets-backup` (if an item exists), asks one confirmation before any vault write, then verifies by `bw sync` + re-fetch + `cmp` (tolerating a trailing newline added by Bitwarden). Temp files are `shred -u`'d; requires `jq`.
- `clean-secrets` is `rm` + `rmdir`; `shred-secrets` is `shred -u -v -z -n 3` + `rmdir`.

## Neovim and tmux

- `nvim/nvchad-starter/` is a vendored, locally customized NvChad v2.5 starter (`branch = "v2.5"` in `init.lua`), built by `nix4nvchad` with `lazy-lock.json` read in `lib/default.nix`. Theme `wallsync` is set in `lua/chadrc.lua`; its generated theme file under `~/.local/share/nvim/lazy/base46/...` is plugin output — edit `chadrc.lua`, not the generated file.
- tmux prefix is `C-Space`, not `C-b`. `allow-passthrough on` is required for yazi.
- `vim-tmux-navigator` is loaded by two separate `if-shell` checks for the nixpkgs layout (`$TMUX_PLUGIN_DIR/share/tmux-plugins/...`) and the Home Manager flat layout (`~/.tmux/plugins/...`). Do not collapse them into one.

## OpenCode bundle and pinned versions

- `opencode/opencode.jsonc` — remote MCP servers: `context7`, `deepwiki`, `gitmcp`, `excalidraw`, `supabase`, and five Cloudflare ones (`cloudflare`, `cloudflare-docs`, `cloudflare-bindings`, `cloudflare-builds`, `cloudflare-observability`; the account-scoped four carry `"oauth": {}`); local: `nixos` (`mcp-nixos`), `blender` (`blender-mcp` from `termPkgs`), `wayback-machine` (`npx -y mcp-wayback-machine`, passes `WAYBACK_ACCESS_KEY`/`WAYBACK_SECRET_KEY` from the environment). Plugins: browser-annotation and `oh-my-opencode-slim@latest`. `permission: "allow"` auto-approves all tool calls — be careful. `lsp: true`.
- OpenCode CLI is **not** pinned: `llmAgents.packages.<system>.opencode` is used directly in `modules/term/packages.nix` (the `opencode2` npm package and its override/rename wrapper are gone), so `nix flake update` of the `llm-agents` input moves it. `ax-update` warns if `llm-agents#opencode` lags the npm `@opencode/cli` latest.
- Bun is version-pinned independently of `flake.lock`; `ax-update` revalidates it after `nix flake update`:
  - Bun: `bunVersion` + both `sha256`s in `modules/term/packages.nix` (official GitHub release zips; regenerate with `nix-prefetch-url`).
  - cliamp: prebuilt release binary via the `cliampBinAmd64`/`cliampBinArm64` latest-download flake inputs (exact binaries pinned in `flake.lock`, bumped by the `nix flake update` in ax-update; autoPatchelf + the upstream wrapper replicated in `cliampFor`, no Go build). Axworker is built from its own locked input; `cliamp-setup-axworker` installs the resulting WASM with interactive permission approval.
