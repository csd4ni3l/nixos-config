{self, ...}: {
  flake.nixosModules.nvidia = {
    config,
    lib,
    pkgs,
    ...
  }: {
    config = lib.mkIf config.nixcfgs.nvidia {
      services.xserver.videoDrivers = ["nvidia"];

      hardware = {
        graphics = {
          enable = true;
          enable32Bit = true;
        };

        nvidia = {
          # NOTE: Ampere is supported by the open kernel modules.
          open = true;
          modesetting.enable = true;
          nvidiaSettings = false;
          nvidiaPersistenced = true;

          moduleParams.nvidia.NVreg_UsePageAttributeTable = 1;
        };

        nvidia-container-toolkit.enable = true;
      };

      environment.systemPackages = [pkgs.nvtop];
    };
  };
}
