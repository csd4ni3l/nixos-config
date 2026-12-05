# NOTE: doesn't work yet
{
  config,
  lib,
  ...
}: let
  quadlet = import ../quadlet.nix {inherit config lib;};
in {
  homelab.containerDirs = [
    "${config.home.homeDirectory}/containers/wyzebridge/config"
    "${config.home.homeDirectory}/containers/wyzebridge/media"
  ];

  sops.secrets."wyzebridge-email" = {};
  sops.secrets."wyzebridge-password" = {};
  sops.secrets."wyzebridge-api-id" = {};
  sops.secrets."wyzebridge-api-key" = {};
  sops.secrets."wyzebridge-camera-name" = {};

  sops.templates = quadlet.mkQuadlet {
    name = "wyzebridge";
    description = "WyzeBridge";
    image = "docker.io/idisposablegithub365/wyze-bridge:4.5.0";
    volumes = [
      "%h/containers/wyzebridge/config:/config:Z"
      "%h/containers/wyzebridge/media:/media:Z"
    ];
    ports = [
      "127.0.0.1:50001:5080"
      "127.0.0.1:50002:8554"
      "127.0.0.1:50003:8888"
      "127.0.0.1:50004:8889"
      "127.0.0.1:50005:8189/udp"
    ];
    environment = [
      "WYZE_EMAIL=${config.sops.placeholder."wyzebridge-email"}"
      "WYZE_PASSWORD=${config.sops.placeholder."wyzebridge-password"}"
      "QUALITY_${config.sops.placeholder."wyzebridge-camera-name"}=hd"
      "AUDIO_${config.sops.placeholder."wyzebridge-camera-name"}=true"
      "RECORDING_${config.sops.placeholder."wyzebridge-camera-name"}=true"
      "API_ID=${config.sops.placeholder."wyzebridge-api-id"}"
      "API_KEY=${config.sops.placeholder."wyzebridge-api-key"}"
      "MODEL_OVERRIDES=${config.sops.placeholder."wyzebridge-camera-name"}:is_webrtc=true"
    ];
    restart = "on-failure";
    # NOTE: no [Install] section on purpose, the unit is not enabled.
    install = false;
  };
}
