Install k3s: https://docs.k3s.io/quick-start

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
