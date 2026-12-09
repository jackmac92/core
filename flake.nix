{
  description = "s: filesystem-tree script dispatcher";

  inputs.nixpkgs.url = "github:nixos/nixpkgs/release-26.11";

  outputs =
    { self, nixpkgs }:
    let
      systems = [
        "x86_64-linux"
        "aarch64-linux"
        "x86_64-darwin"
        "aarch64-darwin"
      ];
      forAll = f: nixpkgs.lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});
    in
    {
      packages = forAll (pkgs: {
        default = pkgs.stdenvNoCC.mkDerivation {
          pname = "s-scripts";
          version = self.shortRev or self.dirtyShortRev or "dev";
          src = self;
          nativeBuildInputs = [ pkgs.makeWrapper ];
          dontBuild = true;
          installPhase = ''
            install -Dm755 bin/s $out/bin/s
            install -Dm644 completion/_s $out/share/zsh/site-functions/_s
            mkdir -p $out/share/s-scripts
            cp -r stable $out/share/s-scripts/stable
            patchShebangs $out/bin/s
            # suffix: user's own tools win; these only guarantee run tracking works
            wrapProgram $out/bin/s --suffix PATH : ${
              pkgs.lib.makeBinPath [
                pkgs.sqlite
                pkgs.jo
                pkgs.sqlite-utils
                pkgs.util-linux
                pkgs.direnv
              ]
            }
          '';
          meta.mainProgram = "s";
        };
      });

      homeManagerModules.default =
        { pkgs, ... }:
        {
          home.packages = [ self.packages.${pkgs.stdenv.hostPlatform.system}.default ];
        };
    };
}
