### Requirements

- Install k3s: https://docs.k3s.io/quick-start
- Install vaultwarden-cli: https://github.com/haydonryan/vaultwarden-cli (cargo available)

### Initial Setup

For local convenience, change permissions of k3s config file:

```bash
echo 'write-kubeconfig-mode: "0644"' | sudo tee /etc/rancher/k3s/config.yaml
sudo systemctl restart k3s
```

### Vaultwarden CLI

Get the API key for homelab@rudr.net user.
Login to vaultwarden-cli:

```bash
vw login --server https://vault.rudr.net \
  --client-id <client_id> \
  --client-secret <client_secret>
```

Unlock it:

```bash
vw unlock
```

### Argo CD

Install argo-cd:

```bash

kubectl create namespace argocd
kubectl apply -k manifests/argocd/base --server-side
```

Now, make a PAT with readonly scope in GitHub and apply it:
Vaultwarden might already have it saved, run:

```bash
vw interpolate -f manifests/argocd/secrets/base/secrets.yaml | kubectl apply --server-side -f -
```

Apply the app-of-apps:

```bash
kubectl apply -f applications/app-of-apps.yaml
```

Commit and push it and then run:

```bash
kubectl delete application app-of-apps -n default
kubectl apply -n argocd -f applications/app-of-apps.yaml
```

### Tailscale

For tailscale setup, create OAuth client following [this guide](https://tailscale.com/docs/kubernetes-operator/install-operator#configure-tags-and-oauth-credentials).

Then, create a secret with the credentials:

```bash
kubectl create namespace tailscale
vaultwarden-cli interpolate -f manifests/tailscale-operator/secrets/base/secrets.yaml \
  | kubectl apply --server-side -f -
```

### Traefik

Traefik requires cloudflare API token to create records. Same permissions as `dns/README.md` in the `homelab-infra` repository.

```bash
vaultwarden-cli interpolate -f manifests/traefik-config/secrets/base/secrets.yaml \
  | kubectl apply --server-side -f -
```

### Pocket ID

```bash
vw interpolate -f manifests/pocket-id/secrets/base/secrets.yaml | kubectl apply --server-side -f -
```

### Grafana

```bash
vw interpolate -f manifests/grafana/secrets/base/secrets.yaml | kubectl apply --server-side -f -
```

### Paperless

```bash
vw interpolate -f manifests/paperless/secrets/base/secrets.yaml | kubectl apply --server-side -f -
```

### Memos

```bash
vw interpolate -f manifests/memos/secrets/base/secrets.yaml | kubectl apply --server-side -f -
```

### ExcaliDash

```bash
vw interpolate -f manifests/excalidash/secrets/base/secrets.yaml | kubectl apply --server-side -f -
```

### Firefly III

```bash
vw interpolate -f manifests/firefly-iii/secrets/base/secrets.yaml | kubectl apply --server-side -f -
```

### AdGuard Home

```bash
vw interpolate -f manifests/adguardhome/secrets/base/secrets.yaml | kubectl apply --server-side -f -
```

### Calibre-Web

```bash
vw interpolate -f manifests/calibre-web/secrets/base/secrets.yaml | kubectl apply --server-side -f -
```

### Readeck

```bash
vw interpolate -f manifests/readeck/secrets/base/secrets.yaml | kubectl apply --server-side -f -
```

### Alerting

```bash
vw interpolate -f manifests/monitoring/secrets/base/secrets.yaml | kubectl apply --server-side -f -
```

### Backups

The backup image is built from `docker/backup` and published to
`ghcr.io/rudransh-shrivastava/homelab-backup:latest` on pushes to `main`.

Apply the backup credentials:

```bash
vw interpolate -f manifests/backup/secrets/base/secrets.yaml | kubectl apply --server-side -f -
```

Restore Paperless:

```bash
make restore-paperless                    # latest snapshot from the old Docker repo
make restore-paperless RESTORE_REPO=k8s   # latest snapshot from the new Kubernetes repo
make restore-paperless RESTORE_SNAPSHOT=<snapshot-id>
```
