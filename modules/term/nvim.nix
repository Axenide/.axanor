{
  lib,
  termPkgs,
  ...
}: {
  home.activation.installNvChad = lib.hm.dag.entryAfter ["linkGeneration"] ''
    rm -rf "$HOME/.config/nvim"
    mkdir -p "$HOME/.config/nvim"
    cp -rL ${termPkgs.nvchad}/config/. "$HOME/.config/nvim/"
    find "$HOME/.config/nvim" -type d -exec chmod 755 {} \;
    find "$HOME/.config/nvim" -type f -exec chmod 664 {} \;
  '';
}
