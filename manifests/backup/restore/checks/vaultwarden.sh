#!/bin/sh

kubectl -n vaultwarden get deployment vaultwarden >/dev/null 2>&1 \
  || die "deployment vaultwarden/vaultwarden does not exist"
kubectl -n vaultwarden get pvc vaultwarden-data >/dev/null 2>&1 \
  || die "PVC vaultwarden/vaultwarden-data does not exist"
