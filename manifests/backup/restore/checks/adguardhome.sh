#!/bin/sh

kubectl -n adguardhome get deployment adguardhome >/dev/null 2>&1 \
  || die "deployment adguardhome/adguardhome does not exist"
kubectl -n adguardhome get pvc adguardhome-conf >/dev/null 2>&1 \
  || die "PVC adguardhome/adguardhome-conf does not exist"
kubectl -n adguardhome get pvc adguardhome-work >/dev/null 2>&1 \
  || die "PVC adguardhome/adguardhome-work does not exist"
