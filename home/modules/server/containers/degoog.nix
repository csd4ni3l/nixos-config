{
  config,
  lib,
  ...
}: let
  quadlet = import ../quadlet.nix {inherit config lib;};
in {
  homelab.containerDirs = ["${config.home.homeDirectory}/containers/degoog"];

  sops.secrets."degoog-settings-password" = {};

  sops.templates = quadlet.mkQuadlet {
    name = "degoog";
    description = "Degoog selfhosted search aggregator";
    image = "ghcr.io/degoog-org/degoog:1.2.0";
    wants = ["network-online.target"];
    environment = [
      "TZ=Europe/Budapest"
      "PUID=0"
      "PGID=0"
      "DEGOOG_SETTINGS_PASSWORDS=${config.sops.placeholder."degoog-settings-password"}"
    ];
    volumes = ["${config.home.homeDirectory}/containers/degoog:/app/data:Z"];
    ports = ["127.0.0.1:65001:4444"];
    restart = "always";
  };
}
