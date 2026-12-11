{
  config,
  lib,
  ...
}: let
  quadlet = import ../quadlet.nix {inherit config lib;};
in {
  homelab.containerDirs = ["${config.home.homeDirectory}/containers/openwebui"];

  home.file = quadlet.mkQuadletFile {
    name = "openwebui";
    description = "OpenWebUI container";
    image = "docker.io/openwebui/open-webui:0.14.0";
    ports = ["127.0.0.1:64001:8080"];
    volumes = ["%h/containers/openwebui:/app/backend/data:Z"];
    restart = "always";
  };
}
