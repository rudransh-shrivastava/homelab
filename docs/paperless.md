# Paperless

Restoring the Paperless database also restores the `admin` password hash from the backup, so `PAPERLESS_ADMIN_PASSWORD` from the secret is not applied. To reset the password to the current Kubernetes secret value:

```bash
kubectl -n paperless exec deploy/paperless -- \
  /usr/src/paperless/src/manage.py shell -c \
  'import os; from django.contrib.auth import get_user_model; U=get_user_model(); u=U.objects.get(username="admin"); u.set_password(os.environ["PAPERLESS_ADMIN_PASSWORD"]); u.save()'
```
