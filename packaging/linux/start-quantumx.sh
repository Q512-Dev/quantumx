#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
if [[ ! -x ./QuantumX ]]; then
  echo "QuantumX binary missing or not executable in this folder (try: chmod +x ./QuantumX)." >&2
  exit 1
fi
if [[ ! -f quantumx.json ]]; then
  if [[ ! -f quantumx.json.example ]]; then
    echo "quantumx.json.example was not found in this folder." >&2
    exit 1
  fi
  cp quantumx.json.example quantumx.json
  echo "Created quantumx.json from quantumx.json.example."
  echo "Edit it and replace YOUR_Q512_ADDRESS with your Q512 wallet address, then run this script again."
  exit 0
fi
exec ./QuantumX -c quantumx.json "$@"
