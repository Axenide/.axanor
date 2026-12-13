{
  pkgs,
  lib,
  agentSkills,
  cloudflareSkills,
  ...
}: let
  opencodeXdg = pkgs.runCommand "axenide-opencode-xdg" {} ''
    mkdir -p $out/opencode
    cp -rL ${../../opencode/opencode.jsonc} $out/opencode/opencode.jsonc
    cp -rL ${../../opencode/AGENTS.md} $out/opencode/AGENTS.md
    cp -rL ${../../opencode/oh-my-opencode-slim.jsonc} $out/opencode/oh-my-opencode-slim.jsonc
    chmod -R u+w $out
  '';
in {
  imports = [agentSkills.homeManagerModules.default];

  programs.agent-skills = {
    enable = true;
    sources = {
      local.path = ../../skills;
      cloudflare = {
        path = cloudflareSkills;
        subdir = "skills";
      };
    };
    skills.enableAll = ["local"];
    skills.enable = ["cloudflare" "wrangler" "workers-best-practices"];
    targets.opencode.enable = true;
  };

  home.activation.syncOpencodeConfig = lib.hm.dag.entryAfter ["linkGeneration"] ''
    mkdir -p "$HOME/.config/opencode"
    chmod -R u+w "$HOME/.config/opencode" 2>/dev/null || true
    rm -rf "$HOME/.config/opencode/opencode.json" "$HOME/.config/opencode/opencode.jsonc" "$HOME/.config/opencode/AGENTS.md"
    cp -rL ${opencodeXdg}/opencode/. "$HOME/.config/opencode/"
    chmod -R u+w "$HOME/.config/opencode"
  '';
}
