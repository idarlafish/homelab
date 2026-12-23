# SOPS

Use sops ≥ 3.12. `.sops.yaml` at the repo root sets the age recipient for all clusters. Tofu puts the private key in each cluster as the `sops-age` Secret in `flux-system`.

One-time setup:

```sh
mkdir -p ~/.config/sops/age
KUBECONFIG=infra/tools/kubeconfig kubectl get secret -n flux-system sops-age \
  -o jsonpath='{.data.age\.agekey}' | base64 -d > ~/.config/sops/age/keys.txt
chmod 600 ~/.config/sops/age/keys.txt
echo 'export SOPS_AGE_KEY_FILE="$HOME/.config/sops/age/keys.txt"' >> ~/.zshenv
```

- **Edit:** `sops <file>`
- **New secret:** write `k8s/apps/<app>/<name>-secret.yaml`, then `sops --encrypt --in-place <file>` before committing.
