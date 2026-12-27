{...}: {
  flake.nixosModules.desktop = {
    pkgs,
    inputs,
    lib,
    config,
    ...
  }: {
    imports = [
      inputs.dux-greeter.nixosModules.default
    ];

    xdg.portal.extraPortals =
      [pkgs.xdg-desktop-portal-gtk]
      ++ lib.optional config.programs.niri.enable pkgs.xdg-desktop-portal-gnome;
    xdg.portal.enable = true;
    xdg.portal.config.common.default = "*";

    boot.initrd.kernelModules = lib.optionals (!config.nixcfgs.nvidia) ["amdgpu"];

    # NOTE: disable unneeded speech-dispatcher
    services.speechd.enable = lib.mkForce false;

    programs.dms-greeter = {
      enable = config.nixcfgs.dms_greeter;
      compositor.name = "niri";
      compositor.customConfig = ''
        hotkey-overlay {
          skip-at-startup
        }
        input {
          keyboard {
            xkb {
              layout "hu"
            }
          }
        }
        cursor {
          xcursor-theme "Bibata-Modern-Ice"
          xcursor-size 24
        }
      '';
      configHome = "/home/${config.nixcfgs.username}";
    };

    fonts.packages = with pkgs; [
      nerd-fonts.jetbrains-mono
      noto-fonts
      noto-fonts-cjk-sans
      noto-fonts-color-emoji
      inter
      liberation_ttf
    ];

    environment.systemPackages =
      (
        with pkgs;
          [
            gvfs
            ffmpeg
            glib
            libmtp
            usbutils
            lshw
            pciutils
            wl-mirror
            openvpn
          ]
          ++ lib.optionals config.programs.niri.enable [xwayland-satellite]
      )
      ++ lib.optionals config.nixcfgs.desktop_extras [
        pkgs.nautilus
        pkgs.file-roller
        pkgs.loupe # image viewer
        pkgs.pavucontrol
      ];

    # Fix expected SSL cert file path from tools like uv's python
    environment.etc.certfile = {
      source = "/etc/ssl/certs/ca-bundle.crt";
      target = "ssl/cert.pem";
    };

    programs.niri.enable = true;

    systemd.user.services = lib.mkIf config.programs.niri.enable {
      niri.enableDefaultPath = false;
    };

    services = {
      logind.settings = {
        Login = {
          HandleLidSwitch = "ignore";
          HandleLidSwitchExternalPower = "ignore";
        };
      };
      gnome.gnome-keyring.enable = true;
      upower.enable = true;
      gvfs.enable = true;
      pipewire = {
        enable = true;
        alsa.enable = true;
        alsa.support32Bit = true;
        pulse.enable = true;
        wireplumber = {
          enable = true;
          extraConfig."10-bluez" = {
            "monitor.bluez.properties" = {
              "bluez5.enable-hw-volume" = false;
            };
          };
        };
      };
      udisks2 = {
        # NOTE: I need udisks2 for mounting MTP & SMB. I have other hardening methods as well as USBGuard so this should be safe.
        enable = true;
        settings = {
          "udisks2.conf" = {
            defaults = {
              automount = true;
              automount-on-insert = true;
            };
          };
        };
      };
      fwupd.enable = true;
    };

    hardware = {
      enableRedistributableFirmware = true;
      graphics = {
        enable = true;
        enable32Bit = true;
      };
    };
  };
}
