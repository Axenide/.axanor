{
  config,
  pkgs,
  lib,
  termPkgs,
  llmAgents,
  ...
}: let
  termCfg = import ../../lib {inherit lib;};
  opencode2Version = "2.4.6";
  opencode2Target = builtins.getAttr pkgs.stdenv.hostPlatform.system {
    x86_64-linux = {
      platform = "linux-x64";
      hash = "sha256-fqG7Mk8rmVOu8MR3/TTDIFn3PC6S7srAifkkNpFXTJU=";
    };
    aarch64-linux = {
      platform = "linux-arm64";
      hash = "sha256-qJHvz9oZG2kvJFbylafYpQgVYrg7ZEbCPYclsatNofk=";
    };
  };
  opencode2Pkg = (llmAgents.packages.${pkgs.stdenv.hostPlatform.system}.opencode2).overrideAttrs (_: {
    version = opencode2Version;
    src = pkgs.fetchurl {
      url = "https://registry.npmjs.org/@opencode/cli-${opencode2Target.platform}/-/cli-${opencode2Target.platform}-${opencode2Version}.tgz";
      hash = opencode2Target.hash;
    };
  });
  opencodePkg = pkgs.runCommand "opencode" {} ''
    mkdir -p $out/bin
    ln -s ${opencode2Pkg}/bin/opencode2 $out/bin/opencode
  '';

  bunVersion = "1.3.14";
  bunSrcs = {
    x86_64-linux = pkgs.fetchurl {
      url = "https://github.com/oven-sh/bun/releases/download/bun-v${bunVersion}/bun-linux-x64.zip";
      sha256 = "951ee2aee855f08595aeec6225226a298d3fea83a3dcd6465c09cbccdf7e848f";
    };
    aarch64-linux = pkgs.fetchurl {
      url = "https://github.com/oven-sh/bun/releases/download/bun-v${bunVersion}/bun-linux-aarch64.zip";
      sha256 = "a27ffb63a8310375836e0d6f668ae17fa8d8d18b88c37c821c65331973a19a3b";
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
  home.packages = termCfg.extraPackages pkgs ++ [bunPkg termPkgs.nvchad opencodePkg termPkgs.cliamp termPkgs.blenderMcp];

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
    "btop/btop.conf".source = termCfg.configPaths.btop;
    "home-manager".source = config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/.axanor";
  };
}
