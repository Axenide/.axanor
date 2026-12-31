{
  description = ".axanor - Axenide's athanor: home-manager config with a native terminal environment.";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixpkgs-unstable";

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nix4nvchad = {
      url = "github:nix-community/nix4nvchad";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    agent-skills.url = "github:Kyure-A/agent-skills-nix";

    llm-agents = {
      url = "github:numtide/llm-agents.nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    cliampBinAmd64 = {
      url = "https://github.com/bjarneo/cliamp/releases/latest/download/cliamp-linux-amd64";
      flake = false;
    };

    cliampBinArm64 = {
      url = "https://github.com/bjarneo/cliamp/releases/latest/download/cliamp-linux-arm64";
      flake = false;
    };

    axworker = {
      url = "github:Axenide/cliamp-plugin-axworker";
      flake = false;
    };

    ytmusic = {
      url = "github:Axenide/provider-ytmusic";
      flake = false;
    };

    cloudflare-skills = {
      url = "github:cloudflare/skills";
      flake = false;
    };

    blender-mcp = {
      url = "git+https://projects.blender.org/lab/blender_mcp";
      flake = false;
    };
  };

  outputs = {
    self,
    nixpkgs,
    home-manager,
    nix4nvchad,
    agent-skills,
    llm-agents,
    cliampBinAmd64,
    cliampBinArm64,
    axworker,
    ytmusic,
    cloudflare-skills,
    blender-mcp,
    ...
  }: let
    lib = nixpkgs.lib;

    llmAgents = llm-agents;
    agentSkills = agent-skills;
    cloudflareSkills = cloudflare-skills;

    # fastmcp 3.4.7: snapshot test lacks mcp's new `issuer` field and the teardown timing test flakes under load.
    nixpkgsOverlay = final: prev: {
      python3Packages = prev.python3Packages.overrideScope (_final: prevPython: {
        fastmcp = prevPython.fastmcp.overrideAttrs (old: {
          disabledTests = (old.disabledTests or []) ++ [
            "test_storage_data_structure"
            "test_task_teardown_does_not_hang"
          ];
        });
      });
    };

    nixmuxOverlay = _final: prev: {
      mcp-nixos = prev.mcp-nixos.overrideAttrs (_old: {
        doInstallCheck = false;
      });
      python3Packages = prev.python3Packages.overrideScope (_f: p: {
        fastmcp = p.fastmcp.overrideAttrs (_old: {
          doInstallCheck = false;
        });
        fastmcp-slim = p.fastmcp-slim.overrideAttrs (_old: {
          doInstallCheck = false;
        });
      });
    };

    systems = [
      "x86_64-linux"
      "aarch64-linux"
    ];
    forAllSystems = nixpkgs.lib.genAttrs systems;

    nvchadFor = system: extraOverlays: let
      pkgs = import nixpkgs {
        inherit system;
        overlays = [nixpkgsOverlay] ++ extraOverlays;
      };
      termCfg = import ./lib {lib = pkgs.lib;};
    in
      (nix4nvchad.packages.${system}.default.override (termCfg.nvchadConfig pkgs
        // {
          starterRepo = self + "/nvim/nvchad-starter";
        })).overrideAttrs (_: {
        dontWrapQtApps = true;
      });

    cliampFor = system: let
      pkgs = import nixpkgs {inherit system;};
      binSrcs = {
        x86_64-linux = cliampBinAmd64;
        aarch64-linux = cliampBinArm64;
      };
      alsaPluginDir = pkgs.symlinkJoin {
        name = "cliamp-alsa-plugins";
        paths = [
          "${pkgs.alsa-plugins}/lib/alsa-lib"
          "${pkgs.pipewire}/lib/alsa-lib"
        ];
      };
    in
      pkgs.stdenvNoCC.mkDerivation {
        pname = "cliamp";
        version = "latest";
        src = binSrcs.${system} or (throw "cliamp: unsupported system ${system}");
        dontUnpack = true;
        nativeBuildInputs = [
          pkgs.autoPatchelfHook
          pkgs.makeWrapper
        ];
        buildInputs = [pkgs.alsa-lib];
        installPhase = ''
          install -Dm755 "$src" "$out/bin/cliamp"
        '';
        postFixup = ''
          wrapProgram "$out/bin/cliamp" \
            --prefix PATH : ${pkgs.lib.makeBinPath [pkgs.ffmpeg-headless pkgs.yt-dlp]} \
            --set-default ALSA_PLUGIN_DIR ${alsaPluginDir}
        '';
        meta = {
          description = "Retro terminal music player inspired by Winamp";
          homepage = "https://github.com/bjarneo/cliamp";
          license = pkgs.lib.licenses.mit;
          mainProgram = "cliamp";
          platforms = ["x86_64-linux" "aarch64-linux"];
        };
      };

    axworkerFor = system: let
      pkgs = import nixpkgs {inherit system;};
    in
      pkgs.runCommand "cliamp-axworker" {
        nativeBuildInputs = [pkgs.go_1_27 (cliampFor system)];
        GOTOOLCHAIN = "local";
        GOPROXY = "off";
      } ''
        cp -r ${axworker} ./axworker
        chmod u+w ./axworker
        export GOCACHE="$TMPDIR/go-cache"
        cliamp plugins build ./axworker
        cliamp plugins check ./axworker/axworker.wasm
        install -Dm644 ./axworker/axworker.wasm "$out/axworker.wasm"
      '';

    blenderMcpFor = system: extraOverlays: let
      pkgs = import nixpkgs {
        inherit system;
        overlays = extraOverlays;
      };
    in
      pkgs.python3Packages.buildPythonApplication {
        pname = "blender-mcp";
        version = "1.0.2";
        pyproject = true;
        src = blender-mcp + "/mcp";
        build-system = [pkgs.python3Packages.setuptools];
        dependencies = with pkgs.python3Packages; [
          mcp_1
          docutils
          pyyaml
        ];
      };

    termPkgsFor = system: extraOverlays: {
      nvchad = nvchadFor system extraOverlays;
      cliamp = cliampFor system;
      blenderMcp = blenderMcpFor system extraOverlays;
      axworker = axworkerFor system;
      ytmusicWasm = ytmusic + "/ytmusic.wasm";
    };

    mkHome = {
      username,
      system,
      hostname ? null,
      homeDirectory ? "/home/${username}",
      stateVersion ? "26.05",
      extraModules ? [],
      nixpkgsOverlays ? [],
      termPkgsOverlays ? [],
      homePackagesFilter ? (ps: ps),
    }:
      home-manager.lib.homeManagerConfiguration {
        pkgs = import nixpkgs {
          inherit system;
          config.allowUnfree = true;
          overlays = [nixpkgsOverlay] ++ nixpkgsOverlays;
        };
        modules =
          [./modules/term]
          ++ extraModules
          ++ [
            {
              home.username = username;
              home.homeDirectory = homeDirectory;
              home.stateVersion = stateVersion;
              programs.home-manager.enable = true;
            }
          ];
        extraSpecialArgs = {
          termPkgs = termPkgsFor system termPkgsOverlays;
          inherit llmAgents agentSkills cloudflareSkills homePackagesFilter;
        };
      };

    desktopHost = import ./hosts/desktop.nix;
    termHost = import ./hosts/term.nix;
    desktopFor = system:
      mkHome {
        inherit system;
        username = desktopHost.username;
        hostname = desktopHost.hostname;
      };
    termFor = system:
      mkHome {
        inherit system;
        username = termHost.username;
        hostname = termHost.hostname;
      };
    nixmuxHost = import ./hosts/nixmux.nix;
    nixmuxFor = system:
      mkHome {
        inherit system;
        username = nixmuxHost.username;
        hostname = nixmuxHost.hostname;
        homeDirectory = "/home";
        extraModules = [./modules/nixmux.nix];
        nixpkgsOverlays = [nixmuxOverlay];
        termPkgsOverlays = [nixmuxOverlay];
        homePackagesFilter = ps: builtins.filter (p: !builtins.elem (p.pname or "") ["coreutils" "bash" "bash-interactive"]) ps;
      };
    desktopCfg = desktopFor "x86_64-linux";
  in {
    packages = forAllSystems (system: {
      nvchad = nvchadFor system [];
      cliamp = cliampFor system;
      blender-mcp = blenderMcpFor system [];
      axworker = axworkerFor system;
      default = nvchadFor system [];
    });

    devShells = forAllSystems (system: let
      pkgs = import nixpkgs {
        inherit system;
        overlays = [nixpkgsOverlay];
      };
      lib = pkgs.lib;
      termCfg = import ./lib {inherit lib;};
    in {
      default = pkgs.mkShell {
        packages = termCfg.toolingPackages pkgs;
      };
    });

    homeConfigurations =
      {
        full = desktopCfg;
        "${desktopHost.username}" = desktopCfg;
        "${desktopHost.username}@${desktopHost.hostname}" = desktopCfg;
        term = termFor "x86_64-linux";
        nixmux = nixmuxFor "aarch64-linux";
        "nixmux-aarch64-linux" = nixmuxFor "aarch64-linux";
        "${nixmuxHost.username}@${nixmuxHost.hostname}" = nixmuxFor "aarch64-linux";
      }
      // lib.optionalAttrs (termHost.hostname != null) {
        "${termHost.username}@${termHost.hostname}" = termFor "x86_64-linux";
      }
      // builtins.listToAttrs (builtins.concatMap (s: [
          {
            name = "full-${s}";
            value = desktopFor s;
          }
          {
            name = "term-${s}";
            value = termFor s;
          }
        ])
        systems);
  };
}
