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
      nixosModules.default = import ./modules/bifrost.nix;

      # Dev shell
      devShells.${system}.default = pkgs.mkShell {
        name = "bifrost";

        buildInputs = with pkgs; [
          # Wine for running MuEmu
          wineWowPackages.stable
          winetricks

          # Database
          mariadb

          # Tools
          jq
          envsubst
        ];

        shellHook = ''
          echo "⚡ Bifrost - MuOnline 0.97k Server"
          echo ""
          echo "  wine GameServer.exe   - Run game server"
          echo "  wine ConnectServer.exe - Run connect server"
          echo ""
        '';
      };

      # Packages
      packages.${system} = {
        # TODO: Package MuEmu binaries
      };
    };
}
