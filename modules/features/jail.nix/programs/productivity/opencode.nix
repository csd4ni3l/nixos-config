{self, ...}: {
  flake.nixosModules.OpenCode = {
    pkgs,
    inputs,
    ...
  }: let
    jail = import ../../lib/_jail.nix {inherit pkgs inputs;};
  in {
    nixcfgs.jail_dirs = [
      ".cache/ccache"
      ".cache/opencode"
      ".cache/uv"
      ".cargo"
      ".config/opencode"
      ".local/share/opencode"
      ".local/share/uv"
      ".local/state/opencode"
      ".rustup"
      ".wakatime"
      "Games"
    ];

    environment.systemPackages = [
      (jail.mkSandboxed pkgs.opencode "opencode" (with jail.combinators; [
        common-access
        network
        ssh-agent
        nix-daemon
        mount-cwd
        (ro-bind "${pkgs.coreutils}/bin/env" "/usr/bin/env")
        (rw-bind (noescape "~/.cache/opencode") (noescape "~/.cache/opencode"))
        (rw-bind (noescape "~/.config/opencode") (noescape "~/.config/opencode"))
        (rw-bind (noescape "~/.local/share/opencode") (noescape "~/.local/share/opencode"))
        (rw-bind (noescape "~/.local/state/opencode") (noescape "~/.local/state/opencode"))
        (rw-bind (noescape "~/.wakatime") (noescape "~/.wakatime"))
        (try-ro-bind (noescape "~/.wakatime.cfg") (noescape "~/.wakatime.cfg"))
        (try-ro-bind (noescape "~/.config/sops-nix/secrets/rendered/wakatime-cfg") (noescape "~/.config/sops-nix/secrets/rendered/wakatime-cfg"))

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
      ]))
    ];
  };
}
