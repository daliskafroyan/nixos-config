# 0001: Self-Hosted Headscale and Vaultwarden on `denriken` with Pull Backups

- **Date:** 2026-12-26
- **Hosts:** `denriken`, `nixos`
- **Status:** Active
- **Tags:** #architecture #security #headscale #vaultwarden #backups
- **Revisit when:** Onboarding `gaikiken` or a 4th NixOS host that needs server-side `sops` secrets (evaluate `deploy-rs` magic-rollback or `clan.lol` `vars`)

## Context
We needed a low-latency control plane for private mesh access (`gaikiken` Jellyfin, Syncthing) and self-hosted password/TOTP storage (`vw.example.com`) on a small 2 vCPU / 2 GB RAM / 40 GB SSD VPS in Jakarta (`denriken`), without trusting third-party password clouds or losing all passwords/tailnet keys if the single VPS disk fails.

## Decision
1. **Lean server closure**: `hosts/denriken/` does **not** import `hosts/common/` (no desktop, fonts, `sops-nix`, or Home Manager), keeping evaluation around ~15s and disk usage ~5 GB.
2. **Scoped Headscale ACLs (`hosts/denriken/headscale.nix`)**: Rather than Headscale's default allow-all mesh, `yoran@` peers are limited to `22, 80, 443, 8096, 22000`, and server nodes join as `tag:server` (`yoran@ -> tag:server:*`, while `tag:server` can only initiate `22000` Syncthing back to clients).
3. **Hardened public edge**: Root SSH is disabled (`PermitRootLogin = "no"`), `fail2ban` guards `:22`, Vaultwarden signups are closed (`SIGNUPS_ALLOWED = false`) with no `ADMIN_TOKEN`, and Gatus (`status.example.com`) hides target endpoint URLs (`hide-hostname`, `hide-url`).
4. **Zero-key-on-server 3-2-1 backups (`hosts/denriken/backup.nix`)**: `denriken` snapshots Vaultwarden and Headscale SQLite DBs + `noise_private.key` inside a `0700` RAM tmpfs (`RuntimeDirectory`) and pipes directly through `zstd` + `age -r <public-key>` into `/var/backup/denriken/*.tar.zst.age`. No private key ever touches `denriken`; `nixos` pulls bundles daily via `denriken-backup-pull.timer` into `~/Documents/Backups/denriken/` for automatic Syncthing replication.

## Alternatives Considered
- **Tailscale SaaS + Bitwarden Cloud:** Simpler setup, rejected to keep control plane and TOTP/password vault self-sovereign.
- **Pushing backups from `denriken` to `nixos`/`gaikiken`:** Rejected because giving an internet-facing VPS SSH/write credentials into private devices inverts the trust boundary; pulling `age`-encrypted blobs from `denriken` keeps `denriken` untrusted.
