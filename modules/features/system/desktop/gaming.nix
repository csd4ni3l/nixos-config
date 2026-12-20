{self, ...}: {
  flake.nixosModules.gaming = {
    pkgs,
    config,
    lib,
    ...
  }: {
    programs = {
      gamescope.enable = true;
      gamemode.enable = true;
    };

    boot.kernelModules = ["ntsync"];

    environment.systemPackages =
      (with pkgs; [
        dxvk
        mangohud
        vulkan-tools
        wine
        self.packages.${pkgs.system}.dmemcg-booster
      ])
      ++ lib.optionals (!config.nixcfgs.nvidia) [pkgs.amdgpu_top];

    systemd.packages = [self.packages.${pkgs.system}.dmemcg-booster];

    systemd.services.dmemcg-booster-system = {
      overrideStrategy = "asDropin";
      wantedBy = ["multi-user.target"];
    };

    systemd.user.services.dmemcg-booster-user = {
      overrideStrategy = "asDropin";
      wantedBy = ["graphical-session-pre.target"];
    };
  };
}
