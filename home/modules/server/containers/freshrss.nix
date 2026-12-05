{
  config,
  lib,
  ...
}: let
  quadlet = import ../quadlet.nix {inherit config lib;};
in {
  homelab.containerDirs = [
    "${config.home.homeDirectory}/containers/freshrss/data"
    "${config.home.homeDirectory}/containers/freshrss/db"
    "${config.home.homeDirectory}/containers/freshrss/extensions"
  ];

  sops.secrets."freshrss-postgres-password" = {};

  sops.templates = quadlet.mkQuadlet {
    name = "freshrss-postgres";
    description = "FreshRSS Postgres";
    image = "docker.io/postgres:16.16-alpine";
    userNS = "keep-id";
    network = "freshrss.network";
    volumes = ["%h/containers/freshrss/db:/var/lib/postgresql/data:Z"];
    environment = [
      "POSTGRES_DB=freshrss"
      "POSTGRES_USER=freshrss"
      "POSTGRES_PASSWORD=${config.sops.placeholder."freshrss-postgres-password"}"
    ];
    restart = "always";
  };

  home.file =
    quadlet.mkNetworkFile {
      name = "freshrss";
    }
    // quadlet.mkQuadletFile {
      name = "freshrss";
      description = "FreshRSS container";
      image = "lscr.io/linuxserver/freshrss:1.31.0";
      userNS = "keep-id:uid=1001,gid=100";
      user = "0:0";
      network = "freshrss.network";
      ports = ["127.0.0.1:58001:80"];
      environment = [
        "PUID=1001"
        "PGID=100"
        "TZ=Europe/Budapest"
        "CRON_MIN=1,31"
      ];
      volumes = [
        "%h/containers/freshrss/data:/config/www/freshrss/data:Z"
        "%h/containers/freshrss/extensions:/config/www/freshrss/extensions:Z"
      ];
      restart = "always";
    };
}
