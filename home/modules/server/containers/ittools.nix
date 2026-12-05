{
  config,
  lib,
  ...
}: let
  quadlet = import ../quadlet.nix {inherit config lib;};
in {
  home.file = quadlet.mkQuadletFile {
    name = "ittools";
    description = "IT Tools container";
    image = "ghcr.io/sharevb/it-tools:2026.11.22";
    ports = ["127.0.0.1:57001:8080"];
    restart = "always";
  };
}
