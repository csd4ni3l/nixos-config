{self, ...}: {
  flake.nixosModules.VPSBoot = {
    imports = [self.nixosModules.vm-boot];

    # NOTE: ipset and TCPMSS targets the Pangolin firewall rules need.
    config.boot.kernelModules = [
      "xt_TCPMSS"
      "ip_set"
      "ip_set_hash_ip"
      "ip_set_hash_net"
      "ip_set_hash_ipport"
      "ip_set_hash_netport"
      "ip_set_hash_ipmac"
      "ip_set_bitmap_ip"
      "ip_set_bitmap_port"
      "xt_set"
    ];
  };
}
