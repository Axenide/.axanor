{
  pkgs,
  lib,
  termPkgs,
  ...
}: let
  termCfg = import ../../lib {inherit lib;};
in {
  home.activation.refreshTmux = lib.hm.dag.entryAfter ["linkGeneration"] ''
    if ${pkgs.tmux}/bin/tmux info >/dev/null 2>&1; then
      ${pkgs.tmux}/bin/tmux set-option -g default-shell ${pkgs.fish}/bin/fish
      ${pkgs.tmux}/bin/tmux setenv -g SHELL ${pkgs.fish}/bin/fish
      ${pkgs.tmux}/bin/tmux source-file "$HOME/.config/tmux/tmux.conf" >/dev/null 2>&1 || true
    fi
  '';

  home.activation.setupNpm = lib.hm.dag.entryAfter ["linkGeneration"] ''
              mkdir -p "$HOME/.cache/npm/global"
              rm -f "$HOME/.npmrc"
              cat > "$HOME/.npmrc" << EOF
    prefix=$HOME/.cache/npm/global
    global-prefix=$HOME/.cache/npm/global
    EOF
  '';

  home.activation.setupCliamp = lib.hm.dag.entryAfter ["linkGeneration"] ''
    mkdir -p "$HOME/.config/cliamp"
    rm -f "$HOME/.config/cliamp/config.toml"
    cp ${termCfg.configPaths.cliamp} "$HOME/.config/cliamp/config.toml"
    chmod u+w "$HOME/.config/cliamp/config.toml"
  '';

  home.activation.installCliampPlugins = lib.hm.dag.entryAfter ["setupCliamp"] ''
    cliampPluginDir="''${CLIAMP_CONFIG_DIR:-''${XDG_CONFIG_HOME:-$HOME/.config}/cliamp}/plugins"
    for wasm in "${termPkgs.axworker}/axworker.wasm" "${termPkgs.ytmusicWasm}"; do
      installed="$cliampPluginDir/''${wasm##*/}"
      if [[ ! -e "$installed" && ! -L "$installed" ]]; then
        run ${termPkgs.cliamp}/bin/cliamp plugins install --yes "$wasm"
      fi
    done
  '';
}
