{
  config,
  lib,
  ...
}: let
  quadlet = import ../quadlet.nix {inherit config lib;};
in {
  homelab.containerDirs = ["${config.home.homeDirectory}/containers/forgejo/data" "${config.home.homeDirectory}/containers/forgejo/config"];

  sops.secrets = {
    "forgejo-domain" = {};
    "forgejo-lfs-jwt-secret" = {};
    "forgejo-internal-token" = {};
    "forgejo-oauth2-secret" = {};
  };

  sops.templates = quadlet.mkQuadlet {
    name = "forgejo";
    description = "Forgejo container";
    image = "codeberg.org/forgejo/forgejo:16.0.7-rootless";
    userNS = "keep-id:uid=1000,gid=1000";
    ports = ["127.0.0.1:59001:3000"];
    volumes = [
      "%h/containers/forgejo/data:/var/lib/gitea:Z"
      "%h/containers/forgejo/config:/etc/gitea:Z"
      "/etc/localtime:/etc/localtime:ro"
    ];
    environment = [
      "GITEA_APP_INI=/etc/gitea/app.ini"
      "FORGEJO____APP_NAME=csd4ni3l Git"
      "FORGEJO____APP_SLOGAN=Beyond coding. We Forge."
      "FORGEJO____RUN_USER=git"
      "FORGEJO____RUN_MODE=prod"

      "FORGEJO__database__DB_TYPE=sqlite3"
      "FORGEJO__database__PATH=/var/lib/gitea/forgejo.db"

      "FORGEJO__server__SSH_DOMAIN=${config.sops.placeholder."forgejo-domain"}"
      "FORGEJO__server__DOMAIN=${config.sops.placeholder."forgejo-domain"}"
      "FORGEJO__server__HTTP_PORT=3000"
      "FORGEJO__server__ROOT_URL=https://${config.sops.placeholder."forgejo-domain"}"
      "FORGEJO__server__SSH_PORT=22"
      "FORGEJO__server__LFS_START_SERVER=true"
      "FORGEJO__server__LFS_JWT_SECRET=${config.sops.placeholder."forgejo-lfs-jwt-secret"}"
      "FORGEJO__server__OFFLINE_MODE=true"
      "FORGEJO__server__DISABLE_SSH=true"

      "FORGEJO__service__REGISTER_EMAIL_CONFIRM=false"
      "FORGEJO__service__ENABLE_NOTIFY_MAIL=false"
      "FORGEJO__service__DISABLE_REGISTRATION=true"
      "FORGEJO__service__ALLOW_ONLY_EXTERNAL_REGISTRATION=false"
      "FORGEJO__service__ENABLE_CAPTCHA=true"
      "FORGEJO__service__REQUIRE_SIGNIN_VIEW=false"
      "FORGEJO__service__DEFAULT_KEEP_EMAIL_PRIVATE=true"
      "FORGEJO__service__DEFAULT_ALLOW_CREATE_ORGANIZATION=true"
      "FORGEJO__service__DEFAULT_ENABLE_TIMETRACKING=true"
      "FORGEJO__service__NO_REPLY_ADDRESS=noreply.localhost"

      "FORGEJO__security__INSTALL_LOCK=true"
      "FORGEJO__security__INTERNAL_TOKEN=${config.sops.placeholder."forgejo-internal-token"}"
      "FORGEJO__security__PASSWORD_HASH_ALGO=pbkdf2_hi"

      "FORGEJO__oauth2__JWT_SECRET=${config.sops.placeholder."forgejo-oauth2-secret"}"
      "FORGEJO__oauth2__ENABLED=false"

      "FORGEJO__openid__ENABLE_OPENID_SIGNIN=false"
      "FORGEJO__openid__ENABLE_OPENID_SIGNUP=false"

      "FORGEJO__packages__ENABLED=true"
      "FORGEJO__mailer__ENABLED=false"
    ];
    restart = "always";
  };
}
