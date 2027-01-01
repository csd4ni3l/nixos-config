{
  config,
  lib,
  pkgs,
  ...
}: let
  quadlet = import ../quadlet.nix {inherit config lib;};

  model = pkgs.fetchurl {
    url = "https://raw.githubusercontent.com/oritromax/YOLOv9-onnx/f03beb4d42a8a135329c6c0392c47e089409c0f8/yolov9-s-320.onnx";
    hash = "sha256-1WR3Alzit00hzQTkhFSpg9RN9KrkQ+b0ri2S0n6rPmc=";
  };

  configFile = pkgs.writeText "frigate-config.yml" ''
    mqtt:
      enabled: false

    tls:
      enabled: false

    detectors:
      onnx:
        type: onnx
        device: GPU

    model:
      path: /config/model_cache/yolov9-s-320.onnx
      labelmap_path: /labelmap/coco-80.txt
      width: 320
      height: 320
      input_tensor: nchw
      input_dtype: float
      input_pixel_format: rgb
      model_type: yolo-generic

    record:
      enabled: true
      continuous:
        days: 3
      motion:
        days: 7
      alerts:
        retain:
          days: 30
          mode: all
      detections:
        retain:
          days: 30
          mode: all

    snapshots:
      enabled: true
      retain:
        default: 30

    objects:
      track:
        - person
        - car
        - dog
        - cat

    cameras:
      wyze:
        enabled: true
        ffmpeg:
          inputs:
            - path: rtsp://wyzebridge:8554/{FRIGATE_WYZE_CAMERA}
              roles:
                - detect
                - record
        detect:
          enabled: true
          width: 1280
          height: 720
          fps: 5
  '';
in {
  homelab.containerDirs = [
    "${config.home.homeDirectory}/containers/frigate/config"
    "${config.home.homeDirectory}/containers/frigate/config/model_cache"
    "${config.home.homeDirectory}/containers/frigate/media"
  ];

  sops.secrets."wyzebridge-camera-name" = {};

  sops.templates = quadlet.mkQuadlet {
    name = "frigate";
    description = "Frigate NVR";
    image = "ghcr.io/blakeblackshear/frigate:0.18.4-tensorrt";
    network = "wyzebridge.network";
    ports = ["127.0.0.1:8971:8971"];
    volumes = [
      "%h/containers/frigate/config:/config:Z"
      "%h/containers/frigate/media:/media/frigate:Z"
      "${configFile}:/config/config.yml:ro"
      "${model}:/config/model_cache/yolov9-s-320.onnx:ro"
    ];
    podmanArgs = ["--device nvidia.com/gpu=all"];
    environment = [
      "FRIGATE_WYZE_CAMERA=${config.sops.placeholder."wyzebridge-camera-name"}"
    ];
    tmpfs = ["/tmp/cache:size=1g"];
    shmSize = "512m";
  };
}
