# SOR-2KVJZ3 real-node PoC scripts

End-to-end proof-of-concept for Sorona report **SOR-2KVJZ3**
(Chainlink node program): the unauthenticated LOOP pprof proxy
(`GET /plugins/:name/debug/pprof/*profile`) forwards caller-supplied
`seconds` unbounded and buffers the whole trace with `io.ReadAll`,
so one unauthenticated long-trace request OOM-kills the node.
Main-process pprof (`/v2/debug/pprof/*`) is behind authv2 — the contrast
is part of the evidence.

## What runs

- `../.github/workflows/real-node-poc.yml` (workflow_dispatch, one job):
  checks out **unmodified** upstream `smartcontractkit/chainlink` at
  pinned commit `d54089668b03fbb5a48b55778f6244e9b7b1867a` (the exact
  commit the filed report was verified against), builds the node,
  installs only the EVM LOOP plugin (`chainlink-evm`) via loopinstall,
  starts the node against a **public Sepolia RPC** with a local Postgres
  service container, then runs the attack and records everything.
- `wait-ready.sh` — waits for the node + EVM plugin registration
  (`/discovery`, fallback `evm-11155111`), verifies the pprof proxy
  answers unauthenticated.
- `attack.sh` — T1 (unauthenticated pprof 200), T1b (main pprof 401),
  T2 (10s trace: size + growth), T3 (uncapped 60s trace: rate + peak),
  calibration (RLIMIT_AS halfway between baseline and uncapped peak —
  same method as the mock harness), T4 (capped 60s trace(s) until the
  node dies; records exit code + Go OOM log lines).
- `rss-sample.py` — 0.1s VmRSS/VmSize sampler (`/proc/<pid>/status`).
- `record-video.sh` — Xvfb + xterm + ffmpeg screen capture of the
  attack terminal; falls back to text-only if the toolchain is missing.
- `config.toml` / `secrets.toml` — node config. **All credentials are
  test-only** (`poc-test-only`); the RPC is a public Sepolia endpoint;
  no mainnet, no real funds, loopback only, no external target.

## Safety

This is security research on a local test node in CI. It is not mining,
staking, or any funds movement. Nothing here touches anyone else's node
or any mainnet chain.

## Artifacts produced (uploaded by the workflow)

`poc-summary.md`, `attack.log`, `node.log`, `discovery.json`,
`t1-goroutine.txt`, `t1b-main-pprof-*.txt`, `trace-t2/t3/t4-*.bin`,
`rss-t2/t3/t4.csv` + `.peak`, `node.exit`, `video-poc.mp4`.
