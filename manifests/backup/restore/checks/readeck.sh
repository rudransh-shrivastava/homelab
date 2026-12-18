#!/bin/sh

kubectl -n readeck get deployment readeck >/dev/null 2>&1 \
  || die "deployment readeck/readeck does not exist"
kubectl -n readeck get pvc readeck-data >/dev/null 2>&1 \
  || die "PVC readeck/readeck-data does not exist"
