{self, ...}: {
  flake.nixosModules.FreeHand = {
    pkgs,
    inputs,
    ...
  }: let
    jail = import ../../lib/_jail.nix {inherit pkgs inputs;};
  in {
    nixcfgs.jail_dirs = [".freehand"];

    environment.systemPackages = [
      (jail.mkSandboxed self.packages.${pkgs.system}.freehand "freehand" (with jail.combinators; [
        common-access
        network
        ssh-agent
        nix-daemon
        mount-cwd
        (ro-bind "${pkgs.coreutils}/bin/env" "/usr/bin/env")
        (rw-bind (noescape "~/.freehand") (noescape "~/.freehand"))
      ]))
    ];
  };
}
