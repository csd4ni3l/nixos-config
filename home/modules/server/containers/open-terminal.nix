# the terminal itself is unrestricted, but the only host paths inside it are the music dir, its
# own workdir and Mornye's downloads dir, and it has no port published and no route from the
# host, so only openwebui can reach it
{
  config,
  lib,
  pkgs,
  inputs,
  ...
}: let
  quadlet = import ../quadlet.nix {inherit config lib;};

  openTerminalConfig = {
    "open-terminal-config" = {
      path = "${config.home.homeDirectory}/.config/sops-nix/secrets/rendered/open-terminal.toml";
      content = ''
        host = "0.0.0.0"
        port = 8010
        api_key = "${config.sops.placeholder."open-terminal-apikey"}"
      '';
    };
  };

  containerfile = pkgs.writeText "open-terminal-Containerfile" ''
    FROM ghcr.io/open-webui/open-terminal@sha256:cd371210322ed3f8b669896a2b3d0929c9e9985ac0e529f50e50098b813aafd8

    USER root
    ENTRYPOINT []

    RUN apk add --no-cache \
      bash-completion \
      coreutils \
      fd \
      file \
      ffmpeg \
      py3-pip \
      ripgrep \
      rsync \
      sqlite \
      tree \
      unzip \
      xz \
      jq \
      git \
      curl \
      wget

    # NOTE: keep-id maps the deploy uid (1001) in; root-owned .local breaks the log writer
    RUN printf 'export PATH="$HOME/.local/bin:$PATH"\n' > /home/user/.profile \
      && cp /home/user/.profile /home/user/.bashrc \
      && mkdir -p /home/user/.local/bin /home/user/.local/state \
      && chown -R 1001:100 /home/user/.local

    ENV HOME=/home/user
    ENV SHELL=/bin/bash
    WORKDIR /workdir
    CMD ["open-terminal", "run"]
  '';
in {
  homelab.containerDirs = ["${config.home.homeDirectory}/containers/open-terminal/workdir"];

  sops.secrets."open-terminal-apikey" = {};

  home.file.".config/containers/systemd/open-terminal.build".text = ''
    [Unit]
    Description=open-terminal image build
    [Build]
    ImageTag=localhost/open-terminal:latest
    File=${containerfile}
  '';

  # NOTE: the file browser root is a hint for the openwebui sidebar, not a sandbox.
  sops.templates =
    openTerminalConfig
    // quadlet.mkQuadlet {
      name = "open-terminal";
      description = "open-terminal";
      image = "open-terminal.build";
      userNS = "keep-id";
      network = "container:openwebui";
      volumes = [
        "/home/${config.home.username}/.config/sops-nix/secrets/rendered/open-terminal.toml:/etc/open-terminal/config.toml:ro"
        "/home/${config.home.username}/containers/navidrome/music:/music"
        "/home/${config.home.username}/containers/mornye/downloads:/downloads"
        "/home/${config.home.username}/containers/open-terminal/workdir:/workdir"
      ];
      environment = ["OPEN_TERMINAL_FILE_BROWSER_ROOT=/workdir"];
      restart = "on-failure";
      timeoutStartSec = "300";
    };
}
