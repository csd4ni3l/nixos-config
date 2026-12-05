{
  config,
  lib,
  ...
}: let
  quadlet = import ../quadlet.nix {inherit config lib;};
in {
  home.file = quadlet.mkQuadletFile {
    name = "website";
    description = "Website container";
    image = "git.csd4ni3l.hu/csd4ni3l/website:latest@sha256:55bf1385660f7f6f466d395dfc67090d5c11881eee8ec1dd4d26be66c04a710a";
    ports = ["127.0.0.1:62001:80"];
    restart = "always";
  };
}
