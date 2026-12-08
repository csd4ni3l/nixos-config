{self, ...}: {
  flake.nixosModules.Slick = {
    pkgs,
    inputs,
    ...
  }: let
    jail = import ../../lib/_jail.nix {inherit pkgs inputs;};
    slackNoDesktop = pkgs.slack.overrideAttrs (old: {
      postInstall =
        (old.postInstall or "")
        + ''
          rm -f $out/share/applications/slack.desktop 2>/dev/null || true
          rm -f $out/share/applications/*.desktop 2>/dev/null || true
        '';
    });
    # NOTE: slick pins electron_43 but Slack now bundles Electron 45; drop once upstream syncs the pin.
    slick = pkgs.callPackage "${inputs.slick}/packaging/nix" {
      src = inputs.slick;
      electronPackage = pkgs.electron_45;
    };
  in {
    nixcfgs.jail_dirs = [".cache/slick" ".config/slick"];

    environment.systemPackages = [
      slackNoDesktop
      (jail.mkSandboxed slick "slick" (with jail.combinators; [
        keyring-access
        default
        network
        (rw-bind (noescape "~/.config/slick") (noescape "~/.config/slick"))
        (rw-bind (noescape "~/.cache/slick") (noescape "~/.cache/slick"))
        (try-rw-bind (noescape "~/Downloads") (noescape "~/Downloads"))
      ]))
    ];
  };
}
