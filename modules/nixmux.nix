{
  pkgs,
  ...
}: {
  home.backupFileExtension = "pre-hm";

  programs.fish.generateCompletions = false;

  home.packages = [
    pkgs.bash-completion
    pkgs.openssh
    pkgs.python3Minimal
    pkgs.xdg-user-dirs
  ];

  home.sessionPath = ["$HOME/.local/bin"];

  home.sessionVariables = {
    BROWSER = "/home/.local/bin/xdg-open";
    LESSHISTFILE = "-";
    PULSE_SERVER = "tcp:127.0.0.1:4713";
    USER = "adriano";
  };

  home.file.".local/bin/xdg-open" = {
    executable = true;
    text = ''
      #!/bin/sh
      url="$1"
      [ -n "$url" ] || exit 1
      ssh -p 8022 -o BatchMode=yes -o ConnectTimeout=5 -o StrictHostKeyChecking=accept-new -i "$HOME/.ssh/id_ed25519" u0_a397@localhost termux-open-url "$url" 2>/dev/null || printf '%s\n' "$url" >&2
    '';
  };

  home.file.".asoundrc".text = "pcm.!default {\n  type pulse\n}\n\nctl.!default {\n  type pulse\n}\n";

  home.file.".bash_profile".text = ''
    [ -f "$HOME/.bashrc" ] && . "$HOME/.bashrc"
  '';

  home.file.".bashrc".text = ''
    alias df='df -h'
    alias diff='diff --color=auto'
    alias du='du -h'
    alias free='free -h'
    alias grep='grep --color=auto'
    alias l='ls -CF'
    alias la='ls -A'
    alias ll='ls -lah'
    alias ls='ls --color=auto --group-directories-first'
    alias mkdir='mkdir -pv'
    alias mv='mv -i'
    alias q='exit'
    alias rm='rm -i'
    export PAGER="''${PAGER:-less}"
    if [[ ! -v BASH_COMPLETION_VERSINFO ]]; then
      . "${pkgs.bash-completion}/etc/profile.d/bash_completion.sh"
    fi
    [ -f "$HOME/.nix-profile/etc/profile.d/hm-session-vars.sh" ] && . "$HOME/.nix-profile/etc/profile.d/hm-session-vars.sh"
    command -v starship >/dev/null 2>&1 && eval "$(starship init bash --print-full-init)"
  '';
}
