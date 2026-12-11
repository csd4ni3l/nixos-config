{
  config,
  lib,
  ...
}: let
  quadlet = import ../quadlet.nix {inherit config lib;};
in {
  sops.secrets."newt-pangolin-endpoint" = {};
  sops.secrets."newt-id" = {};
  sops.secrets."newt-secret" = {};

  sops.templates = quadlet.mkQuadlet {
    name = "pangolin-site";
    description = "Pangolin Site";
    image = "docker.io/fosrl/pangolin-cli:0.24.2";
    network = "host";
    environment = [
      "PANGOLIN_ENDPOINT=${config.sops.placeholder."newt-pangolin-endpoint"}"
      "SITE_ID=${config.sops.placeholder."newt-id"}"
      "SITE_SECRET=${config.sops.placeholder."newt-secret"}"
      "HEALTH_FILE=/tmp/healthy"
    ];
    health = {
      cmd = "test -f /tmp/healthy";
      interval = "30s";
      startPeriod = "30s";
      timeout = "5s";
    };
    restart = "always";
  };
}
