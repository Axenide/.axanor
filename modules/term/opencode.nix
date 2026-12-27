{
  config,
  lib,
  agentSkills,
  cloudflareSkills,
  ...
}: {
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

  xdg.configFile = {
    "opencode/opencode.jsonc" = {
      source = config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/.axanor/opencode/opencode.jsonc";
      force = true;
    };
    "opencode/AGENTS.md" = {
      source = config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/.axanor/opencode/AGENTS.md";
      force = true;
    };
    "opencode/oh-my-opencode-slim.jsonc" = {
      source = config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/.axanor/opencode/oh-my-opencode-slim.jsonc";
      force = true;
    };
  };

  home.activation.removeStrayOpencodeJson = lib.hm.dag.entryAfter ["linkGeneration"] ''
    rm -f "$HOME/.config/opencode/opencode.json"
  '';
}
