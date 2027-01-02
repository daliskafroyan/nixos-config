# Why HTTP/2 Keep-Alive Dropped Gatus Latency from 25 ms to 1 ms

- **Date:** 2026-12-26
- **Tags:** #learning #networking #tls #http2 #monitoring #gatus #caddy

## Symptom
Immediately after upgrading `denriken` from NixOS 25.11 to 26.11 (`gatus 5.38.0`, `caddy 2.11.9`, Go `1.27`), Gatus's 24-hour response-time chart for `hs.example.com/health` and `vw.example.com/alive` dropped vertically from a flat **~25 ms** to **~1 ms**.

## Root Cause (Measured with `curl -w`)
Running back-to-back probes directly on `denriken` separated connection setup from proxy/app processing:
- **Cold connection:** DNS (`~19.9 ms` uncached, `0 ms` via `nscd`) + TCP hairpin (`0.3 ms`) + **TLS 1.3 handshake (`~24.0 ms`)** + Caddy → backend TTFB (`~1.0 ms`) = **~25 ms** (with cached DNS).
- **Reused HTTP/2 connection:** DNS (`0 ms`) + TCP (`0 ms`) + TLS (`0 ms`) + Caddy → backend TTFB (`1.0–1.2 ms`) = **~1 ms**.

On 26.11, Gatus's HTTP/2 transport retains idle connections longer than the `interval = "1m"` check period, so every check after the first reuses the open TLS/HTTP2 stream to local Caddy.

## Takeaway
- A `24 ms` floor on localhost/same-box HTTPS probes is almost always **asymmetric TLS handshake crypto**, not slow application or SQLite performance.
- **Monitoring trade-off:** Warm HTTP/2 connections reduce CPU churn and still verify HTTP `200` + peer certificate expiry, *but* they do not re-exercise external DNS resolution on every tick until the connection recycles (use `client.disable-keep-alive = true` only on probes specifically meant to test DNS + fresh handshakes).
