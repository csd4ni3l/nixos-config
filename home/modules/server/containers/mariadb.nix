{
  config,
  lib,
  ...
}: let
  quadlet = import ../quadlet.nix {inherit config lib;};
in {
  homelab.containerDirs = ["${config.home.homeDirectory}/containers/mariadb"];

  sops.secrets."mariadb-root-password" = {};

  sops.templates = quadlet.mkQuadlet {
    name = "mariadb";
    description = "MariaDB database server";
    image = "lscr.io/linuxserver/mariadb:11.8.10";
    userNS = "keep-id:uid=1001,gid=100";
    wants = ["network-online.target"];
    environment = [
      "TZ=Europe/Budapest"
      "PUID=1001"
      "PGID=100"
      "MYSQL_ROOT_PASSWORD=${config.sops.placeholder."mariadb-root-password"}"
    ];
    volumes = ["${config.home.homeDirectory}/containers/mariadb:/config:Z"];
    ports = ["3306:3306"];
    restart = "always";
  };
}
