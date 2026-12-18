#!/bin/sh

paperless_ns=paperless

kubectl -n "$paperless_ns" get deployment paperless >/dev/null 2>&1 \
  || die "deployment paperless/paperless does not exist"

for sts in paperless-db paperless-broker; do
  kubectl -n "$paperless_ns" get statefulset "$sts" >/dev/null 2>&1 \
    || die "statefulset ${paperless_ns}/${sts} does not exist"
  ready=$(kubectl -n "$paperless_ns" get statefulset "$sts" -o jsonpath='{.status.readyReplicas}')
  [ "${ready:-0}" -ge 1 ] \
    || die "statefulset ${paperless_ns}/${sts} is not ready; restore aborted"
done

for pvc in paperless-media paperless-data; do
  kubectl -n "$paperless_ns" get pvc "$pvc" >/dev/null 2>&1 \
    || die "PVC ${paperless_ns}/${pvc} does not exist"
done

kubectl -n "$paperless_ns" get secret paperless-secrets >/dev/null 2>&1 \
  || die "Secret ${paperless_ns}/paperless-secrets does not exist"
