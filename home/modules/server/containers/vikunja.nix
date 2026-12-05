{
  config,
  lib,
  ...
}: let
  quadlet = import ../quadlet.nix {inherit config lib;};
in {
  sops.secrets."vikunja-domain" = {};

  homelab.containerDirs = [
    "${config.home.homeDirectory}/containers/vikunja/db"
    "${config.home.homeDirectory}/containers/vikunja/files"
  ];

  sops.templates = quadlet.mkQuadlet {
    name = "vikunja";
    description = "Vikunja container";
    image = "docker.io/vikunja/vikunja:2.8.0";
    userNS = "keep-id:uid=1000,gid=0";
    ports = ["127.0.0.1:61000:3456"];
    environment = [
      "VIKUNJA_DATABASE_PATH=/db/vikunja.db"
      "VIKUNJA_SERVICE_PUBLICURL=${config.sops.placeholder."vikunja-domain"}"
    ];
    volumes = [
      "%h/containers/vikunja/files:/app/vikunja/files"
      "%h/containers/vikunja/db:/db"
    ];
    restart = "always";
  };
}
