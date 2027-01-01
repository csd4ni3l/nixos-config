{
  config,
  lib,
  ...
}: let
  quadlet = import ../quadlet.nix {inherit config lib;};
in {
  homelab.containerDirs = [
    "${config.home.homeDirectory}/containers/wyzebridge/config"
  ];

  sops.secrets."wyzebridge-email" = {};
  sops.secrets."wyzebridge-password" = {};
  sops.secrets."wyzebridge-api-id" = {};
  sops.secrets."wyzebridge-api-key" = {};
  # NOTE: normalized stream slug from the bridge, e.g. front_door.
  sops.secrets."wyzebridge-camera-name" = {};

  home.file = quadlet.mkNetworkFile {
    name = "wyzebridge";
  };

  sops.templates = quadlet.mkQuadlet {
    name = "wyzebridge";
    description = "WyzeBridge";
    image = "docker.io/idisposablegithub365/wyze-bridge:5.14.3";
    network = "wyzebridge.network";
    volumes = [
      "%h/containers/wyzebridge/config:/config:Z"
    ];
    ports = [
      "127.0.0.1:50001:5080"
      "127.0.0.1:50002:8554"
    ];
    environment = [
      "WYZE_EMAIL=${config.sops.placeholder."wyzebridge-email"}"
      "WYZE_PASSWORD=${config.sops.placeholder."wyzebridge-password"}"
      "WYZE_API_ID=${config.sops.placeholder."wyzebridge-api-id"}"
      "WYZE_API_KEY=${config.sops.placeholder."wyzebridge-api-key"}"
      "QUALITY=hd"
      "AUDIO=true"
      "RECORD_ALL=false"
    ];
  };
}
