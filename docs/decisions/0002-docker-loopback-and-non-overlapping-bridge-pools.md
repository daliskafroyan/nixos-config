# 0002: Docker Loopback Binding, Dedicated Bridge Pools, and No Multicast DNS

- **Date:** 2026-12-26
- **Hosts:** `nixos`
- **Status:** Active
- **Tags:** #security #networking #docker #firewall #vpn
- **Revisit when:** Isolating work repositories, VPN, and databases inside a dedicated `containers.work` (`systemd-nspawn`) or `microvm.nix` guest

## Context
During a live socket audit on `nixos`, local Docker Compose containers (`wordpress` on `:8090` and `wordpress-db` on `:3308`) were listening on `0.0.0.0`/`[::]` and reachable from untrusted LANs despite `networking.firewall.enable = true`. In addition, Docker had allocated eight `/16` bridge networks (`172.17.0.0/16`–`172.24.0.0/16`) directly adjacent to corporate VPN subnets (`staging.example.com`), and `systemd-resolved` was listening on `0.0.0.0:5355` (LLMNR) and `:5353` (mDNS).

## Decision
1. Set `virtualisation.docker.daemon.settings.ip = "127.0.0.1"` in `modules/system.nix` so `-p HOST:CONTAINER` binds loopback unless `0.0.0.0:` is explicitly specified.
2. Set `default-address-pools` to `192.168.240.0/20` with `/24` slices (16 networks of 254 containers each), freeing all of `172.16.0.0/12` for work VPN routes.
3. Disable `LLMNR` and `MulticastDNS` in `services.resolved.settings.Resolve` while keeping `systemd-resolved` active for Tailscale split DNS.

## Alternatives Considered
- **`virtualisation.docker.daemon.settings.iptables = false`:** Stops Docker from bypassing `nixos-fw`, but breaks outbound container NAT unless custom nftables masquerade rules are maintained by hand.
- **Rootless Podman:** Eliminates the root `docker` group privilege escalation path too; kept Docker for compatibility with existing `pr-agent` and work Compose setups.
