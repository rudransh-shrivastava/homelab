#!/bin/sh

kubectl -n visum get deployment visum >/dev/null 2>&1 \
  || die "deployment visum/visum does not exist"
kubectl -n visum get pvc visum-data >/dev/null 2>&1 \
  || die "PVC visum/visum-data does not exist"
kubectl -n visum get configmap visum-config >/dev/null 2>&1 \
  || die "ConfigMap visum/visum-config does not exist"
