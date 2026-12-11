{
  config,
  lib,
  ...
}: let
  quadlet = import ../quadlet.nix {inherit config lib;};
in {
  home.file = quadlet.mkQuadletFile {
    name = "privatebin";
    description = "PrivateBin";
    image = "docker.io/privatebin/nginx-fpm-alpine:2.1.1-alpine3.25";
    ports = ["127.0.0.1:52001:8080"];
    tmpfs = ["/srv/data:size=256m,mode=1777"];
    restart = "on-failure";
  };
}
