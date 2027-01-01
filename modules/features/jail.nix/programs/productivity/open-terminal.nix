{self, ...}: {
  flake.nixosModules.OpenTerminal = {
    pkgs,
    config,
    inputs,
    ...
  }: let
    jail = import ../../lib/_jail.nix {inherit pkgs inputs;};
    open-terminal = self.packages.${pkgs.system}.open-terminal;
    jailed =
      jail.mkSandboxed open-terminal "open-terminal"
      (with jail.combinators; [
        common-access
        network
        ssh-agent
        nix-daemon
        (fwd-env "OPEN_TERMINAL_API_KEY")
        # NOTE: no chrome or xfce inside the jail, so the endpoints stay off
        (set-env "OPEN_TERMINAL_ENABLE_BROWSER" "false")
        (set-env "OPEN_TERMINAL_ENABLE_DESKTOP" "false")
        (set-env "OPEN_TERMINAL_START_DIR" "Projects")
        # NOTE: as a systemd user unit it gets the default systemd PATH, not the session
        # PATH, so the profiles common-access binds are unreachable without this
        (set-env "PATH" "/etc/profiles/per-user/${config.nixcfgs.username}/bin:/run/current-system/sw/bin")

        # app state
        (rw-bind (noescape "~/.config/open-terminal") (noescape "~/.config/open-terminal"))
        (rw-bind (noescape "~/.local/share/open-terminal") (noescape "~/.local/share/open-terminal"))
        (rw-bind (noescape "~/.local/state/open-terminal") (noescape "~/.local/state/open-terminal"))
        (rw-bind (noescape "~/.open-terminal") (noescape "~/.open-terminal"))

        # data allowlist
        (rw-bind (noescape "~/Games") (noescape "~/Games"))
        (rw-bind (noescape "~/Music") (noescape "~/Music"))
        (rw-bind (noescape "~/Projects") (noescape "~/Projects"))
        (try-rw-bind (noescape "/run/media") (noescape "/run/media"))

        # git identity and shell behaviour, read only
        (try-ro-bind (noescape "~/.gitconfig") (noescape "~/.gitconfig"))
        (try-ro-bind (noescape "~/.config/git") (noescape "~/.config/git"))
        (try-ro-bind (noescape "~/.config/zsh") (noescape "~/.config/zsh"))
        (try-ro-bind (noescape "~/.zshenv") (noescape "~/.zshenv")) # NOTE: required for non-standard zsh config path

        # language toolchains, same set zed gets
        (rw-bind (noescape "~/.cache/ccache") (noescape "~/.cache/ccache"))
        (rw-bind (noescape "~/.cache/uv") (noescape "~/.cache/uv"))
        (rw-bind (noescape "~/.cargo") (noescape "~/.cargo"))
        (rw-bind (noescape "~/.local/share/uv") (noescape "~/.local/share/uv"))
        (rw-bind (noescape "~/.rustup") (noescape "~/.rustup"))
      ]);
  in {
    nixcfgs.jail_dirs = [
      ".cache/ccache"
      ".cache/uv"
      ".cargo"
      ".config/open-terminal"
      ".local/share/open-terminal"
      ".local/share/uv"
      ".local/state/open-terminal"
      ".open-terminal"
      ".rustup"
      "Games"
    ];

    sops.secrets."open-terminal-apikey" = {};

    sops.templates."open-terminal-env" = {
      content = ''
        OPEN_TERMINAL_API_KEY=${config.sops.placeholder."open-terminal-apikey"}
      '';
      owner = config.nixcfgs.username;
      mode = "0400";
    };

    # NOTE: binds 0.0.0.0, the firewall only admits 8010 through tailscale0
    networking.firewall.interfaces."tailscale0".allowedTCPPorts = [8010];

    systemd.user.services.open-terminal = {
      description = "open-terminal agent terminal (jailed)";
      wantedBy = ["default.target"];
      after = ["network.target"];
      serviceConfig = {
        ExecStart = "${jailed}/bin/open-terminal run --host 0.0.0.0 --port 8010";
        Restart = "on-failure";
        RestartSec = "5s";
        EnvironmentFile = config.sops.templates."open-terminal-env".path;
      };
    };
  };
}
