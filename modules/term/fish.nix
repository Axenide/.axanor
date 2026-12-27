{
  config,
  lib,
  termPkgs,
  ...
}: {
  programs.fish = {
    enable = true;

    shellInit = ''
      xdg-user-dirs-update
      set -l _secrets_file ~/.local/share/secrets/fish.fish
      if test -e $_secrets_file
        source $_secrets_file
      end
    '';

    interactiveShellInit = ''
      set -U fish_greeting
      zoxide init fish | source

      set --global fish_color_autosuggestion 555 brblack
      set --global fish_color_cancel -r
      set --global fish_color_command blue
      set --global fish_color_comment red
      set --global fish_color_cwd green
      set --global fish_color_cwd_root red
      set --global fish_color_end green
      set --global fish_color_error brred
      set --global fish_color_escape brcyan
      set --global fish_color_history_current --bold
      set --global fish_color_host normal
      set --global fish_color_host_remote yellow
      set --global fish_color_normal normal
      set --global fish_color_operator brcyan
      set --global fish_color_param cyan
      set --global fish_color_quote yellow
      set --global fish_color_redirection cyan --bold
      set --global fish_color_search_match white --background=brblack
      set --global fish_color_selection white --bold --background=brblack
      set --global fish_color_status red
      set --global fish_color_user brgreen
      set --global fish_color_valid_path --underline
      set --global fish_pager_color_completion normal
      set --global fish_pager_color_completion_description B3A06D yellow -i
      set --global fish_pager_color_prefix normal --bold --underline
      set --global fish_pager_color_progress brwhite --background=cyan
      set --global fish_pager_color_selected_background -r
    '';

    shellAliases = {
      anifetch = "kitty +kitten icat -n --place 100x8@0x0 --align left ${../../assets/adrien.gif} | fastfetch -c minimal --logo-width 25 --raw -";
      cavax = "TERM=st-256color cava";
    };

    functions = {
      cliamp-setup-axworker = ''
        ${termPkgs.cliamp}/bin/cliamp plugins install ${termPkgs.axworker}/axworker.wasm
      '';

      cliamp-setup-ytmusic = ''
        ${termPkgs.cliamp}/bin/cliamp plugins install ${termPkgs.ytmusicWasm}
      '';
    };
  };

  programs.starship = {
    enable = true;
    enableFishIntegration = true;
  };

  xdg.configFile."starship.toml".source = config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/.axanor/starship/starship.toml";
  xdg.configFile."fish/functions/ax-update.fish".source = config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/.axanor/fish/functions/ax-update.fish";
  xdg.configFile."fish/functions/bw-auth.fish".source = config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/.axanor/fish/functions/bw-auth.fish";
  xdg.configFile."fish/functions/bw-item-id.fish".source = config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/.axanor/fish/functions/bw-item-id.fish";
  xdg.configFile."fish/functions/clean-secrets.fish".source = config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/.axanor/fish/functions/clean-secrets.fish";
  xdg.configFile."fish/functions/drconv.fish".source = config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/.axanor/fish/functions/drconv.fish";
  xdg.configFile."fish/functions/restore-backup-secrets.fish".source = config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/.axanor/fish/functions/restore-backup-secrets.fish";
  xdg.configFile."fish/functions/restore-secrets.fish".source = config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/.axanor/fish/functions/restore-secrets.fish";
  xdg.configFile."fish/functions/shred-secrets.fish".source = config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/.axanor/fish/functions/shred-secrets.fish";
  xdg.configFile."fish/functions/update-secrets.fish".source = config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/.axanor/fish/functions/update-secrets.fish";
  xdg.configFile."fish/functions/vcompat.fish".source = config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/.axanor/fish/functions/vcompat.fish";
  xdg.configFile."fish/functions/vcompatlb.fish".source = config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/.axanor/fish/functions/vcompatlb.fish";
}
