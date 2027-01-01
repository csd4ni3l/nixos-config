{self, ...}: {
  flake.nixosModules.RigInference = {config, ...}: let
    proxyExtra = ''
      if ($inference_auth_ok = 0) {
        return 401;
      }
      proxy_set_header Authorization "";
      proxy_buffering off;
      proxy_request_buffering off;
      proxy_read_timeout 3600s;
      proxy_send_timeout 3600s;
      client_max_body_size 0;
    '';

    llamaInferenceLocation = {
      proxyPass = "http://127.0.0.1:8190";
      extraConfig = ''
        ${proxyExtra}
        proxy_http_version 1.1;
        proxy_set_header Connection "close";
        proxy_set_header X-Rig-Backend llama;
      '';
    };

    comfyPromptLocation = {
      proxyPass = "http://127.0.0.1:8190";
      extraConfig = ''
        ${proxyExtra}
        proxy_http_version 1.1;
        proxy_set_header Connection "close";
        proxy_set_header X-Rig-Backend comfyui;
      '';
    };
  in {
    sops.secrets."inference-token" = {
      owner = "root";
      group = "root";
      mode = "0400";
    };

    sops.templates."nginx-inference-auth" = {
      path = "/run/secrets/rendered/nginx-inference-auth.conf";
      restartUnits = ["nginx.service"];
      content = ''
        map $http_authorization $inference_auth_ok {
          default 0;
          "Bearer ${config.sops.placeholder."inference-token"}" 1;
        }
      '';
    };

    services.nginx = {
      enable = true;
      appendHttpConfig = "include /run/secrets/rendered/nginx-inference-auth.conf;";
      virtualHosts = {
        rig-llama = {
          listen = [
            {
              addr = "0.0.0.0";
              port = 11435;
            }
          ];
          locations = {
            "~ ^/(v1/(chat/completions|completions|embeddings|responses)|completion|embedding|infill)$" = llamaInferenceLocation;
            "/" = {
              proxyPass = "http://127.0.0.1:11434";
              extraConfig = proxyExtra;
            };
          };
        };
        rig-comfyui = {
          listen = [
            {
              addr = "0.0.0.0";
              port = 8189;
            }
          ];
          locations = {
            "= /prompt" = comfyPromptLocation;
            "= /api/prompt" = comfyPromptLocation;
            "/" = {
              proxyPass = "http://127.0.0.1:8188";
              proxyWebsockets = true;
              extraConfig = proxyExtra;
            };
          };
        };
        rig-ai = {
          listen = [
            {
              addr = "0.0.0.0";
              port = 8191;
            }
          ];
          locations."/" = {
            proxyPass = "http://127.0.0.1:8190";
            extraConfig = ''
              if ($inference_auth_ok = 0) {
                return 401;
              }
              proxy_set_header Authorization "";
              proxy_set_header X-Rig-Backend "";
              proxy_buffering off;
              proxy_request_buffering off;
              proxy_read_timeout 180s;
              proxy_send_timeout 180s;
              limit_except POST {
                deny all;
              }
            '';
          };
        };
      };
    };

    networking.firewall.extraCommands = ''
      for net in 10.0.0.0/8 172.16.0.0/12 192.168.0.0/16; do
        iptables -w -A nixos-fw -p tcp -s "$net" --dport 11435 -j nixos-fw-accept
        iptables -w -A nixos-fw -p tcp -s "$net" --dport 8189 -j nixos-fw-accept
        iptables -w -A nixos-fw -p tcp -s "$net" --dport 8191 -j nixos-fw-accept
        iptables -w -A nixos-fw -p tcp -s "$net" --dport 8971 -j nixos-fw-accept
      done
    '';
  };
}
