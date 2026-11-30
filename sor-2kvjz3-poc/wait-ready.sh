#!/usr/bin/env bash
# Wait until the Chainlink node is up and a LOOP plugin is registered.
# Writes the first registered plugin name to $OUT_DIR/plugin-name.txt
# and a copy of the discovery response to $OUT_DIR/discovery.json.
set -u
NODE_URL="${NODE_URL:-http://127.0.0.1:6688}"
OUT_DIR="${OUT_DIR:-/tmp/poc-out}"
mkdir -p "$OUT_DIR"

echo "[wait-ready] polling $NODE_URL (up to 15 min)..."
deadline=$((SECONDS + 900))
while [ $SECONDS -lt $deadline ]; do
  if [ -f "$OUT_DIR/node.exit" ]; then
    echo "[wait-ready] FAIL: node process exited already (exit code $(cat "$OUT_DIR/node.exit"))"
    tail -60 "$OUT_DIR/node.log" || true
    exit 1
  fi
  code=$(curl -s -o /tmp/discovery.json -w '%{http_code}' --max-time 5 "$NODE_URL/discovery" || echo 000)
  if [ "$code" = "200" ]; then
    echo "[wait-ready] /discovery HTTP 200"
    PLUGIN=$(python3 -c "
import json
try:
    groups = json.load(open('/tmp/discovery.json'))
    names = []
    for g in groups:
        n = g.get('labels', {}).get('__meta_plugin_name')
        if n:
            names.append(n)
    print(' '.join(names))
except Exception:
    pass
" 2>/dev/null)
    if [ -n "$PLUGIN" ]; then
      echo "[wait-ready] registered plugin(s): $PLUGIN"
      echo "$PLUGIN" > "$OUT_DIR/plugin-name.txt"
      FIRST=$(echo "$PLUGIN" | awk '{print $1}')
      pcode=$(curl -s -o "$OUT_DIR/t1-goroutine-sample.txt" -w '%{http_code}' --max-time 10 "$NODE_URL/plugins/$FIRST/debug/pprof/goroutine?debug=0" || echo 000)
      echo "[wait-ready] pprof proxy for $FIRST: HTTP $pcode"
      if [ "$pcode" = "200" ]; then
        echo "[wait-ready] READY: node up, plugin $FIRST registered, pprof proxy answers unauthenticated."
        cp /tmp/discovery.json "$OUT_DIR/discovery.json"
        exit 0
      fi
    else
      echo "[wait-ready] /discovery 200 but no plugin names found yet; retrying..."
    fi
  else
    # Fallback: try the expected EVM plugin name directly (Sepolia chain 11155111).
    pcode=$(curl -s -o /tmp/pprof-fallback.txt -w '%{http_code}' --max-time 5 "$NODE_URL/plugins/evm-11155111/debug/pprof/goroutine?debug=0" || echo 000)
    if [ "$pcode" = "200" ]; then
      echo "[wait-ready] READY via fallback: plugin evm-11155111 answers."
      echo "evm-11155111" > "$OUT_DIR/plugin-name.txt"
      cp /tmp/pprof-fallback.txt "$OUT_DIR/t1-goroutine-sample.txt"
      exit 0
    fi
  fi
  sleep 10
done
echo "[wait-ready] FAIL: timed out after 15 min"
tail -80 "$OUT_DIR/node.log" || true
exit 1
