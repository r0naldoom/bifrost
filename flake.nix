{
  description = "Bifrost - MuOnline 0.97k Server on NixOS with Wine";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
  };

  outputs = { self, nixpkgs }:
    let
      system = "x86_64-linux";
      pkgs = nixpkgs.legacyPackages.${system};
    in
    {
      # NixOS module for running Bifrost as a service
      nixosModules = {
        default = { ... }: {
          imports = [
            ./modules/bifrost.nix
            ./modules/database.nix
          ];
        };

        # Individual modules for flexibility
        bifrost = import ./modules/bifrost.nix;
        database = import ./modules/database.nix;
      };

      # Dev shell for manual testing
      devShells.${system}.default = pkgs.mkShell {
        name = "bifrost";

        buildInputs = with pkgs; [
          # Wine for running MuEmu
          wineWowPackages.stable
          winetricks

          # Database
          mariadb

          # Headless display
          xorg.xorgserver
          xvfb-run

          # Tools
          jq
          gnused
          netcat-gnu
        ];

        shellHook = ''
          export WINEPREFIX="$PWD/.wine"
          export WINEARCH=win32
          export WINEDEBUG="-all"

          echo "Bifrost - MuOnline 0.97k Server"
          echo ""
          echo "Quick Start:"
          echo "  1. Initialize Wine prefix:"
          echo "     ./scripts/init-wineprefix.sh .wine"
          echo ""
          echo "  2. Start MariaDB (in another terminal):"
          echo "     mysqld --datadir=$PWD/.mysql"
          echo ""
          echo "  3. Run servers manually:"
          echo "     cd blueprint/MuServer/MySQL/DataServer && wine DataServer.exe"
          echo "     cd blueprint/MuServer/MySQL/JoinServer && wine JoinServer.exe"
          echo "     cd blueprint/MuServer/ConnectServer && wine ConnectServer.exe"
          echo "     cd blueprint/MuServer/GameServer && wine GameServer.exe"
          echo ""
          echo "For headless mode, prefix with: xvfb-run -a"
          echo ""
        '';
      };

      # Example NixOS configuration
      nixosConfigurations.example = nixpkgs.lib.nixosSystem {
        inherit system;
        modules = [
          self.nixosModules.default
          ({ ... }: {
            services.bifrost = {
              enable = true;
              serverName = "Bifrost Example";
              serverFiles = ./blueprint/MuServer;
              database.passwordFile = "/etc/bifrost/db-password";
              rates = {
                experience = 100;
                drop = 50;
                zen = 100;
              };
            };

            # Minimal system config for example
            boot.loader.grub.device = "nodev";
            fileSystems."/" = { device = "/dev/sda1"; fsType = "ext4"; };
          })
        ];
      };
    };
}
