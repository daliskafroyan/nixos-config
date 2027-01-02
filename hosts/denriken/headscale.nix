# Headscale: our own Tailscale control server. Devices keep the normal
# tailscale client and log in with --login-server ${url}.
#
#   internet :443 → Caddy (Let's Encrypt cert) → headscale 127.0.0.1:8080
#
# DNS: Cloudflare, an A record hs.yoran.dev → the VPS address, proxy OFF (grey
# cloud): headscale needs the direct connection. Changing the domain means
# logging every device in again.
#
# Relays (DERP) are Tailscale's public ones for now; traffic stays end-to-end
# encrypted either way.
#
# Day to day, on denriken:
#   sudo headscale users list
#   sudo headscale preauthkeys create --user <id> --expiration 1h
#   sudo headscale nodes list
#
# Tagging servers (e.g. gaikiken) on join so they cannot initiate SSH back into
# client devices:
#   sudo tailscale up --login-server=https://hs.yoran.dev --advertise-tags=tag:server ...
{ config, pkgs, ... }:
let
  domain = "hs.yoran.dev";
  url = "https://${domain}";
  port = 8080;
  aclPolicy = pkgs.writeText "headscale-acl.hujson" (
    builtins.toJSON {
      tagOwners = {
        "tag:server" = [ "yoran@" ];
      };
      acls = [
        # Personal devices reach peer SSH, HTTP/HTTPS/Jellyfin, and Syncthing,
        # plus all ports on tagged servers.
        {
          action = "accept";
          src = [ "yoran@" ];
          dst = [
            "yoran@:22,80,443,8096,22000"
            "tag:server:*"
          ];
        }
        # Tagged servers may only initiate Syncthing transport back to clients.
        {
          action = "accept";
          src = [ "tag:server" ];
          dst = [ "yoran@:22000" ];
        }
      ];
    }
  );
in
{
  services.headscale = {
    enable = true;
    address = "127.0.0.1";
    inherit port;
    settings = {
      server_url = url;
      policy = {
        mode = "file";
        path = aclPolicy;
      };
      dns = {
        magic_dns = true;
        # Names become <device>.tailnet.internal. Must not contain server_url's domain.
        base_domain = "tailnet.internal";
        override_local_dns = true;
        nameservers.global = [
          "1.1.1.1"
          "9.9.9.9"
        ];
      };
    };
  };

  services.caddy = {
    enable = true;
    virtualHosts.${domain}.extraConfig = ''
      reverse_proxy 127.0.0.1:${toString port}
    '';
  };

  # 80 for the ACME challenge and the redirect, 443 for the clients.
  networking.firewall.allowedTCPPorts = [
    80
    443
  ];

  # The headscale CLI talks to the server over its unix socket.
  environment.systemPackages = [ config.services.headscale.package ];
}
