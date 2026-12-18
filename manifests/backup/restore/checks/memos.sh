#!/bin/sh

kubectl -n memos get deployment memos >/dev/null 2>&1 \
  || die "deployment memos/memos does not exist"
kubectl -n memos get pvc memos-data >/dev/null 2>&1 \
  || die "PVC memos/memos-data does not exist"
kubectl -n memos get configmap memos-config >/dev/null 2>&1 \
  || die "ConfigMap memos/memos-config does not exist"
