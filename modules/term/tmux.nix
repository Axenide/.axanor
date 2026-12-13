{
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
    extraConfig =
      builtins.readFile termCfg.configPaths.tmux
      + "\n"
      + builtins.readFile termCfg.configPaths.tmuxMinimal
      + "\nset-option -g renumber-windows on\n";
    plugins = termCfg.tmuxPlugins pkgs;
  };
}
