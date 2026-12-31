{
  config,
  pkgs,
  lib,
  termPkgs,
  llmAgents,
  homePackagesFilter,
  ...
}: let
  termCfg = import ../../lib {inherit lib;};

  bunVersion = "1.5.0";
  bunSrcs = {
    x86_64-linux = pkgs.fetchurl {
      url = "https://github.com/oven-sh/bun/releases/download/bun-v${bunVersion}/bun-linux-x64.zip";
      sha256 = "a88270d43012c3dd0bf41f1977af753851c383b179c889ae1dba822c43533b8e";
    };
    aarch64-linux = pkgs.fetchurl {
      url = "https://github.com/oven-sh/bun/releases/download/bun-v${bunVersion}/bun-linux-aarch64.zip";
      sha256 = "24f0230bcb70747cf48920197a22ba4e057d67636381a3a764b6a77f7062f159";
    };
  };
  bunSrc = bunSrcs.${pkgs.stdenv.hostPlatform.system} or (throw "term: bun: unsupported system ${pkgs.stdenv.hostPlatform.system}");
  bunPkg = pkgs.stdenvNoCC.mkDerivation {
    pname = "bun";
    version = bunVersion;
    src = bunSrc;
    nativeBuildInputs = [pkgs.unzip];
    installPhase = ''
      mkdir -p $out/bin
      bunPath=$(find . -type f -name bun | head -n1)
      install -m755 "$bunPath" $out/bin/bun
    '';
  };
in {
  home.packages = homePackagesFilter (termCfg.extraPackages pkgs ++ [bunPkg termPkgs.nvchad llmAgents.packages.${pkgs.stdenv.hostPlatform.system}.opencode termPkgs.cliamp termPkgs.blenderMcp]);

  home.sessionVariables = {
    TERMINAL = "kitty";
    EDITOR = "nvim";
    NPM_CONFIG_PREFIX = "$HOME/.cache/npm/global";
    BUN_INSTALL = "$HOME/.cache/bun";
  };

  home.sessionPath = [
    "$HOME/.nix-profile/bin"
    "$HOME/.cache/npm/global/bin"
    "$HOME/.cache/bun/bin"
  ];

  xdg.configFile = {
    "btop/btop.conf".source = config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/.axanor/btop/btop.conf";
    "home-manager".source = config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/.axanor";
  };
}
