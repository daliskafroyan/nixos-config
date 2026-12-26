# Why Docker Published Ports Bypass `networking.firewall`

- **Date:** 2026-12-26
- **Tags:** #learning #linux #networking #nftables #docker #security

## Symptom
`networking.firewall.enable = true` was active on `nixos` with zero public TCP ports allowed, yet `docker compose` containers (`-p 8090:80`, `-p 3308:3306`) were reachable by any peer on the same Wi-Fi/LAN.

## Root Cause (Netfilter Packet Flow)
NixOS's `nixos-fw` filters packets entering the **`INPUT`** hook (traffic destined for a local host process).

When Docker publishes `-p 8090:80` without an explicit bind IP:
1. In **`PREROUTING` (`dstnat`)** — which runs *before* the routing decision that splits `INPUT` vs `FORWARD` — Docker rewrites destination `HOST_IP:8090` to `172.20.0.x:80`.
2. Because `172.20.0.x` is on `br-*` rather than a host local IP, the kernel routes the packet through the **`FORWARD`** chain instead of **`INPUT`**.
3. `nixos-fw` in `INPUT` is never consulted, and Docker's own `DOCKER` chain in `FORWARD` explicitly `ACCEPT`s traffic to published container ports.

```text
Incoming packet (LAN -> laptop:8090)
  └── PREROUTING (Docker DNAT: -> 172.20.0.2:80)
        └── Routing decision: not local IP -> takes FORWARD, skips INPUT (nixos-fw)!
              └── FORWARD (Docker rule: ACCEPT) -> Container!
```

## Takeaway
- Always set `virtualisation.docker.daemon.settings.ip = "127.0.0.1"` on workstations so `-p 8090:80` generates a DNAT rule restricted to `-d 127.0.0.1/32`.
- Verify live exposure with **both** `ss -tulnp` and `docker ps` / `sudo nft list ruleset` — host firewall config alone does not tell the whole story when container engines manage NAT.
