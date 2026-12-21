{ nixocaine, ... }:
{
  oxygen =
    {
      lib,
      pkgs,
      config,
      modulesPath,
      ...
    }:
    {
      imports = [ nixocaine.nixosModules.default ];

      disabledModules = [
        "${modulesPath}/services/networking/iocaine.nix"
      ];

      nixpkgs.overlays = [
        (final: prev: {
          ai-robots-txt =
            let

              version = "1.52";
            in
            final.fetchFromGitHub {
              name = "ai.robots.txt-${version}";
              owner = "ai-robots-txt";
              repo = "ai.robots.txt";
              tag = "v${version}";
              hash = "sha256-jgLm8qvmAIkVAZBGgUNUJrwX+Z4Y/OLTD/mlS71Ha2g=";
            };
        })
      ];

      systemd.sockets.iocaine = {
        description = "iocaine main listening socket";

        wantedBy = [ "sockets.target" ];
        before = [ "sockets.target" ];

        socketConfig = {
          ListenStream = "@iocaine";
          Accept = false;
          FileDescriptorName = "main";
        };
      };

      systemd.services.iocaine = {
        requires = [ "iocaine.socket" ];

        serviceConfig = {
          RestrictAddressFamilies = lib.mkForce [ "AF_UNIX" ];
          IPAddressDeny = [ "any" ];
          PrivateNetwork = true;
        };
      };

      services.iocaine = {
        enable = true;

        package = pkgs.iocaine.overrideAttrs (prev: {
          # nixpkgs recently made it so some popular crates (like `zstd-sys`) are linked against nixpkgs versions,
          # instead of statically rebuilding a vendored version of the C library.
          # but nixocaine package for iocaine didn't deal with that yet.
          # that's why i'm manually adding `pkgs.zstd`.
          buildInputs = prev.buildInputs ++ [ pkgs.zstd ];
        });

        config =
          let
            corpus = builtins.map (p: "${pkgs.callPackage p { }}") (
              lib.filesystem.listFilesRecursive ./iocaine-corpus
            );
          in
          {
            initial-seed-file = "/run/current-system/boot.json";
            server.main = {
              bind = "sd-listen:main";
              mode = "http";
              use.handler-from = "nsoe";
            };

            handler.default.config = {
              ai-robots-txt-path = "${pkgs.ai-robots-txt}/robots.json";

              sources = {
                wordlists = [ "${pkgs.miscfiles}/share/web2" ];
                training-corpus = corpus;
              };
            };
            handler.nsoe = {
              path = "${pkgs.nam-shub-of-enki}";
              config = {
                inherits = "default";

                checks.ai-robots-txt.path = "${pkgs.ai-robots-txt}/robots.json";
                checks.cookie-monster.forgejo-hosts = [ "turning.computers.gay" ];
                checks.cookie-monster.fediverse-hosts = [ "gaysex.cloud" ];

                sources = {
                  wordlists = [ "${pkgs.miscfiles}/share/web2" ];
                  training-corpus = corpus;
                };
              };
            };
          };
      };
    };
}
