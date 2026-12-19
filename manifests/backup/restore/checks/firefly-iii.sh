#!/bin/sh

kubectl -n firefly-iii get deployment firefly-iii >/dev/null 2>&1 \
  || die "deployment firefly-iii/firefly-iii does not exist"
kubectl -n firefly-iii get statefulset firefly-iii-db >/dev/null 2>&1 \
  || die "statefulset firefly-iii/firefly-iii-db does not exist"
ready=$(kubectl -n firefly-iii get statefulset firefly-iii-db -o jsonpath='{.status.readyReplicas}')
[ "${ready:-0}" -ge 1 ] \
  || die "statefulset firefly-iii/firefly-iii-db is not ready; restore aborted"
kubectl -n firefly-iii get pvc firefly-iii-upload >/dev/null 2>&1 \
  || die "PVC firefly-iii/firefly-iii-upload does not exist"
kubectl -n firefly-iii get secret firefly-iii-secrets >/dev/null 2>&1 \
  || die "Secret firefly-iii/firefly-iii-secrets does not exist"
