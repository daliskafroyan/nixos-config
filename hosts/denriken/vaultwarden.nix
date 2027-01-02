# Vaultwarden: Bitwarden-compatible password server (also stores TOTP seeds).
#
#   internet :443 → Caddy (Let's Encrypt cert) → vaultwarden 127.0.0.1:8222
#
# DNS: Cloudflare, an A record vw.yoran.dev → the VPS address. Proxy may be ON or
# OFF; Caddy gets its cert either way when OFF, so start with OFF.
# Registration is closed (SIGNUPS_ALLOWED = false) and no admin panel is
# exposed (no ADMIN_TOKEN).
# Backups: a local rollback copy in /var/backup/vaultwarden plus daily
# age-encrypted off-VPS bundles in /var/backup/denriken (see ./backup.nix),
# pulled by nixos into ~/Documents/Backups/denriken and replicated via Syncthing.
{ ... }:
let
  domain = "vw.yoran.dev";
  url = "https://${domain}";
  port = 8222;
in
{
  services.vaultwarden = {
    enable = true;
    dbBackend = "sqlite";
    backupDir = "/var/backup/vaultwarden";
    config = {
      DOMAIN = url;
      ROCKET_ADDRESS = "127.0.0.1";
      ROCKET_PORT = port;
      SIGNUPS_ALLOWED = false;
      INVITATIONS_ALLOWED = false;
      SHOW_PASSWORD_HINT = false;
    };
  };

  services.caddy.virtualHosts.${domain}.extraConfig = ''
    reverse_proxy 127.0.0.1:${toString port}
  '';
}
