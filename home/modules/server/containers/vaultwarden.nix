{
  config,
  lib,
  ...
}: let
  quadlet = import ../quadlet.nix {inherit config lib;};
in {
  homelab.containerDirs = ["${config.home.homeDirectory}/containers/vaultwarden"];

  sops.secrets."vaultwarden-domain" = {};

  sops.templates = quadlet.mkQuadlet {
    name = "vaultwarden";
    description = "Vaultwarden";
    image = "docker.io/vaultwarden/server:1.37.5-alpine";
    volumes = ["%h/containers/vaultwarden:/data:Z"];
    ports = ["127.0.0.1:51001:80"];
    environment = [
      "DOMAIN=${config.sops.placeholder."vaultwarden-domain"}"
      "SIGNUPS_ALLOWED=false"
    ];
    restart = "on-failure";
  };
}
