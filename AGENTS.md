The user applies Terraform, Kubernetes manifests, Argo CD syncs, and starts or stops workloads on their own.
Do not run mutating commands (`kubectl apply/delete`, `terraform apply`, restore/backup jobs, or make targets that can alter state) as they risk breaking production.

You are allowed to edit the code, but you must have the user to review it.
Also, suggest commands to deploy / apply the affected component to the user, so the user can do it. But do not do it yourself.

The homelab runs on Kubernetes (k3s + Argo CD). The backup image under `docker/backup/` is used by Kubernetes backup jobs.
Before making any change, read existing manifests or the relevant `docker/backup/` components to keep changes consistent.
All apps are tailscale ONLY unless user explicitly says they're public.

Do not add dumb comments in the configuration or code. Unless the user asks for it. Only add necessary documentation when required.
For example, setup docs, or things that must be kept in mind that area critical. do not write a sloppy readme that nobody reads. they're for humans.

comments in the code are acceptable ONLY if they explain WHY the code is there, not what its doing.
And they're okay only when the code looks odd, or if the user may forget why the code is there.

NEVER suggest git commands unless the user asks for it, state management is our of your scope.
