{
  description = "vetro";
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-utils.url = "github:numtide/flake-utils";
  };

  outputs =
    {
      nixpkgs,
      flake-utils,
      ...
    }:
    flake-utils.lib.eachDefaultSystem (
      system:
      let
        pkgs = import nixpkgs {
          inherit system;
        };
        packages = [
          pkgs.lefthook
          pkgs.zig
          pkgs.zls
          pkgs.webkitgtk_4_1
          pkgs.pkg-config
        ];
      in
      {
        devShells.default = pkgs.mkShell {
          inherit packages;
          shellHook = ''
            export NIX_CFLAGS_COMPILE="$NIX_CFLAGS_COMPILE $(PKG_CONFIG_ALLOW_SYSTEM_CFLAGS=1 pkg-config --cflags-only-I webkit2gtk-4.1 | sed 's/-I/-isystem /g')"
            lefthook install
            echo -e "\033[1;32m✔ vetro environment active.\033[0m"
          '';
        };
      }
    );
}
