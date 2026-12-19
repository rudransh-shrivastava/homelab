#!/bin/sh

kubectl -n calibre-web get deployment calibre-web >/dev/null 2>&1 \
  || die "deployment calibre-web/calibre-web does not exist"
kubectl -n calibre-web get pvc calibre-web-config >/dev/null 2>&1 \
  || die "PVC calibre-web/calibre-web-config does not exist"
kubectl -n calibre-web get pvc calibre-web-books >/dev/null 2>&1 \
  || die "PVC calibre-web/calibre-web-books does not exist"
