#!/usr/bin/env bash
# Evaluate the system derivation of every host. Prints one PASS/FAIL line per
# host, collects the failing evaluations in $EVAL_LOG, and exits non-zero if any
# host failed.

set -uo pipefail

hosts=(framework16 vps homelabvm publicvm anotherpublicvm rig)
log=${EVAL_LOG:-eval-errors.log}
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

: >"$log"
failed=0

for host in "${hosts[@]}"; do
  if nix eval --raw ".#nixosConfigurations.${host}.config.system.build.toplevel.drvPath" >"$work/drv" 2>"$work/err"; then
    echo "PASS ${host}"
  else
    echo "FAIL ${host}"
    {
      echo "== ${host}"
      cat "$work/err"
    } >>"$log"
    failed=1
  fi
done

exit "$failed"
