{
  config,
  pkgs,
  lib,
  ...
}: let
  termCfg = import ../../lib {inherit lib;};
in {
  programs.tmux = {
    enable = true;
    shell = "${pkgs.fish}/bin/fish";
    terminal = "tmux-256color";
    mouse = true;
    baseIndex = 1;
    keyMode = "vi";
    extraConfig = ''
      source-file ${config.home.homeDirectory}/.axanor/tmux/tmux.conf
      source-file ${config.home.homeDirectory}/.axanor/tmux/minimal.conf
      set-option -g renumber-windows on
    '';
    plugins = termCfg.tmuxPlugins pkgs;
  };
}
