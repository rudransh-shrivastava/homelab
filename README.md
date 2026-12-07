### Requirements

Install k3s: https://docs.k3s.io/quick-start

### Initial Setup

For local convenience, change permissions of k3s config file:

```bash
echo 'write-kubeconfig-mode: "0644"' | sudo tee /etc/rancher/k3s/config.yaml
sudo systemctl restart k3s
```

Install argo-cd:

```bash

kubectl create namespace argocd
kubectl apply -k manifests/argocd/base --server-side
```

Until we setup SSO, use this password to login:

```bash
kubectl get -n argocd secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d 
```

Now, make a PAT with readonly scope in GitHub and apply it:

```bash
kubectl create secret generic homelab-repo -n argocd \
  --from-literal=type=git \
  --from-literal=url=https://github.com/rudransh-shrivastava/homelab \
  --from-literal=username=rudransh-shrivastava \
  --from-literal=password=<PAT>
```

Label it so argocd knows about it:

```bash
kubectl label secret homelab-repo -n argocd argocd.argoproj.io/secret-type=repository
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
kubectl -n tailscale create secret generic operator-oauth \
  --from-literal=client_id='<id>' \
  --from-literal=client_secret='<secret>'
```

### Traefik

Traefik requires cloudflare API token to create records. Same permissions as `/infra/dns/README.md`.

```bash
kubectl -n kube-system create secret generic traefik-cloudflare \
  --from-literal=CF_DNS_API_TOKEN='<token>'
```
