{
  pkgs,
  ...
}: {
  home.backupFileExtension = "pre-hm";

  home.packages = [pkgs.xdg-user-dirs];

  home.sessionVariables = {
    LESSHISTFILE = "-";
    PULSE_SERVER = "tcp:127.0.0.1:4713";
    USER = "adriano";
  };

  home.file.".asoundrc".text = "pcm.!default {\n  type pulse\n}\n\nctl.!default {\n  type pulse\n}\n";

  programs.bash = {
    enable = true;
    shellAliases = {
      df = "df -h";
      diff = "diff --color=auto";
      du = "du -h";
      free = "free -h";
      grep = "grep --color=auto";
      l = "ls -CF";
      la = "ls -A";
      ll = "ls -lah";
      ls = "ls --color=auto --group-directories-first";
      mkdir = "mkdir -pv";
      mv = "mv -i";
      q = "exit";
      rm = "rm -i";
    };
    initExtra = ''
      export PAGER="''${PAGER:-less}"
    '';
  };

  programs.fish.generateCompletions = false;

  programs.starship.enableBashIntegration = true;
}
