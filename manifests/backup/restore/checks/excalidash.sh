#!/bin/sh

kubectl -n excalidash get deployment excalidash-backend >/dev/null 2>&1 \
  || die "deployment excalidash/excalidash-backend does not exist"
kubectl -n excalidash get deployment excalidash-frontend >/dev/null 2>&1 \
  || die "deployment excalidash/excalidash-frontend does not exist"
kubectl -n excalidash get pvc excalidash-data >/dev/null 2>&1 \
  || die "PVC excalidash/excalidash-data does not exist"
kubectl -n excalidash get secret excalidash-secrets >/dev/null 2>&1 \
  || die "Secret excalidash/excalidash-secrets does not exist"
