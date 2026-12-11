{
  config,
  lib,
  ...
}: let
  quadlet = import ../quadlet.nix {inherit config lib;};
in {
  homelab.containerDirs = ["${config.home.homeDirectory}/containers/ntfy/data"];

  sops.secrets."ntfy-base-url" = {};

  sops.templates = quadlet.mkQuadlet {
    name = "ntfy";
    description = "ntfy";
    image = "docker.io/binwiederhier/ntfy:v2.38.4";
    exec = "serve";
    ports = ["127.0.0.1:53001:80"];
    volumes = ["%h/containers/ntfy/data:/var/lib/ntfy:Z"];
    environment = [
      "NTFY_BASE_URL=${config.sops.placeholder."ntfy-base-url"}"
      "NTFY_LISTEN_HTTP=:80"
      "NTFY_BEHIND_PROXY=true"
      "NTFY_CACHE_FILE=/var/lib/ntfy/cache.db"
      "NTFY_CACHE_DURATION=12h"
      "TZ=Europe/Budapest"
    ];
    restart = "on-failure";
  };
}
