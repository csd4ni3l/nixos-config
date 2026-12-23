{...}: {
  systems = ["x86_64-linux"];
  perSystem = {pkgs, ...}: {
    packages.dmemcg-booster = pkgs.callPackage ../pkgs/dmemcg-booster {};
    packages.pelican-wings = pkgs.callPackage ../pkgs/wings {};
    packages.fluxer-canary = pkgs.callPackage ../pkgs/fluxer-canary {};
    packages."geforce-infinity" = pkgs.callPackage ../pkgs/geforce-infinity {};
    packages.proton-drive-cli = pkgs.callPackage ../pkgs/proton-drive-cli {};
    packages.ladybird = pkgs.callPackage ../pkgs/ladybird {};
    packages.freehand = pkgs.callPackage ../pkgs/freehand {};
    packages.open-terminal = pkgs.callPackage ../pkgs/open-terminal {};

    packages.craft-wordcraft = pkgs.callPackage ../pkgs/craft/wordcraft.nix {};
    packages.craft-deckcraft = pkgs.callPackage ../pkgs/craft/deckcraft.nix {};
    packages.craft-gridcraft = pkgs.callPackage ../pkgs/craft/gridcraft.nix {};
    packages.craft-pdfcraft = pkgs.callPackage ../pkgs/craft/pdfcraft.nix {};
    packages.craft-vectorcraft = pkgs.callPackage ../pkgs/craft/vectorcraft.nix {};
    packages.craft-photocraft = pkgs.callPackage ../pkgs/craft/photocraft.nix {};
  };
}
