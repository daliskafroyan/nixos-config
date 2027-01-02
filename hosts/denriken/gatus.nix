# Gatus: status page and uptime checks for what runs on denriken.
#
#   internet :443 → Caddy (Let's Encrypt cert) → gatus 127.0.0.1:8081
#
# DNS: Cloudflare, an A record status.yoran.dev → the VPS address, proxy OFF.
# Checks run from this box against the public URLs, so they also catch DNS,
# Caddy and certificate problems, not only dead services.
# No alerting yet: add `alerting` (ntfy, Telegram, ...) plus `alerts` on the
# endpoints once a channel exists.
{ ... }:
let
  domain = "status.yoran.dev";
  port = 8081;
  # Shared by every endpoint: answer fast, and keep the cert valid for 3 days.
  conditions = [
    "[STATUS] == 200"
    "[RESPONSE_TIME] < 1500"
    "[CERTIFICATE_EXPIRATION] > 72h"
  ];
  # Keep the status page public without leaking target hostnames or endpoints.
  ui = {
    hide-hostname = true;
    hide-url = true;
  };
in
{
  services.gatus = {
    enable = true;
    settings = {
      web = {
        address = "127.0.0.1";
        inherit port;
      };
      storage = {
        type = "sqlite";
        path = "/var/lib/gatus/data.db";
      };
      endpoints = [
        {
          name = "Headscale";
          group = "denriken";
          url = "https://hs.yoran.dev/health";
          interval = "1m";
          inherit conditions ui;
        }
        {
          name = "Vaultwarden";
          group = "denriken";
          url = "https://vw.yoran.dev/alive";
          interval = "1m";
          inherit conditions ui;
        }
      ];
    };
  };

  services.caddy.virtualHosts.${domain}.extraConfig = ''
    reverse_proxy 127.0.0.1:${toString port}
  '';
}
