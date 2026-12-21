# Pocket ID

## Recovery

One-time login link for a user, valid for one hour:

```bash
kubectl -n pocket-id exec deploy/pocket-id -- /app/pocket-id one-time-access-token <username>
```
