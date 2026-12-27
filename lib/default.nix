{lib}: let
  inherit (builtins) readFile;

  toolingPackages = pkgs: let
    # Pin LLVM 21: nixd 2.9.4 fails to build against LLVM 23; drop this once the locked nixpkgs includes the upstream pin.
    nixd21 = (pkgs.callPackage (pkgs.path + "/pkgs/development/tools/language-servers/nixd/default.nix") {
      llvmPackages = pkgs.llvmPackages_21;
    }).nixd;
  in
    with pkgs; [
      alejandra
      black
      curl
      gnumake
      go_latest
      imagemagick
      isort
      nixd21
      mcp-nixos
      nodejs
      prettier
      python3Packages.debugpy
      pyright
      gopls
      kdePackages.qtdeclarative
      shfmt
      stylua
      tree-sitter
      vscode-langservers-extracted
      yarn
    ];
in {
  configPaths = {
    tmux = ./. + "/../tmux/tmux.conf";
    tmuxMinimal = ./. + "/../tmux/minimal.conf";
    btop = ./. + "/../btop/btop.conf";
    cliamp = ./. + "/../cliamp/config.toml";
  };

  secretsFile = "$HOME/.local/share/secrets/fish.fish";

  extraPackages = pkgs:
    [
      pkgs.fish
      pkgs.tmux
      pkgs.neovim
      pkgs.zoxide
      pkgs.fastfetch
      pkgs.lazygit
      pkgs.lazysql
      pkgs.cava
      pkgs.bitwarden-cli
      pkgs.jq
      pkgs.yazi
      pkgs.git
      pkgs.gh
      pkgs.btop
      pkgs.coreutils
      pkgs.mcp-nixos
      pkgs.wrangler
    ]
    ++ (toolingPackages pkgs);

  tmuxPlugins = pkgs:
    with pkgs.tmuxPlugins; [
      sensible
      yank
      vim-tmux-navigator
    ];

  nvchadConfig = pkgs: {
    lazy-lock = readFile (./. + "/../nvim/nvchad-starter/lazy-lock.json");
    extraPackages = toolingPackages pkgs;
  };

  inherit toolingPackages;
}
