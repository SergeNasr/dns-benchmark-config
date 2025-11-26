# DNS Benchmark Config

Test DNS server latencies and configure macOS to use the fastest DNS servers with automatic fallback.

## Prerequisites

- macOS
- `dig` (built-in)
- `networksetup` (built-in)
- `just` (install via `brew install just`)

## Usage

**Benchmark DNS servers:**
```bash
just benchmark
```

Tests Google DNS (8.8.8.8), Cloudflare DNS (1.1.1.1), and your router's DNS, then displays latency results.

**Configure DNS servers:**
```bash
just configure
```

Runs benchmark, then configures Wi-Fi DNS servers in order: fastest DNS (primary), other public DNS (secondary), router DNS (tertiary). Requires sudo. Backs up current settings to `~/.dns_backup_*.txt`.

