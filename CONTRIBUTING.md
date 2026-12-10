# Contributing

Thanks for helping improve the Nocleye API Gateway Helm chart!

## What you can contribute

- Fixes and improvements to the chart in [`charts/api-gateway-chart/`](charts/api-gateway-chart/): templates, values, the values schema and the README.
- New chart features, for example support for another Kubernetes object or option.

Not open for contributions:

- [`releases/`](releases/), [`scripts/release.sh`](scripts/release.sh) and the `version` in `Chart.yaml`: releases are made by Nocleye.
- The gateway itself: its source is not public.

This repository is only for the Helm chart. Found a bug in the gateway or have an idea for it? Open an issue in [nocleye/api-gateway](https://github.com/nocleye/api-gateway/issues/new/choose) instead.

## Before you start

- **Small changes** (a typo, a template fix, a missing value in the schema): open a pull request directly.
- **A new feature or a bigger change**: open a [feature request](https://github.com/nocleye/api-gateway-helm/issues/new?template=feature_request.yml) first, so we can agree on it before you spend time writing it.
- **Security issues**: do not open an issue or a pull request. See [SECURITY.md](.github/SECURITY.md).

## Chart guidelines

- Keep the hardened defaults: non-root, read-only root filesystem, all capabilities dropped, no service account token.
- New optional features are off by default.
- Every new or changed value goes in `values.yaml` (with a short comment), `values.schema.json` and the chart README.
- Add the new feature to [`ci/hardened-values.yaml`](charts/api-gateway-chart/ci/hardened-values.yaml) so the checks render it.
- Pin image tags. Never use `latest`.
- Never commit real secrets. Use values that are clearly fake.

## Test your change

You need `helm`, and `kubeconform` or Docker.

```sh
./scripts/release.sh check
```

This runs `helm lint --strict` and validates the rendered objects with kubeconform for every file in `ci/`.

Then install the chart on a local cluster (kind, k3d, minikube) and run its tests:

```sh
helm install gw charts/api-gateway-chart -n gateway --create-namespace \
  -f charts/api-gateway-chart/ci/default-values.yaml
helm test gw -n gateway --logs
```

## Pull requests

- One topic per pull request.
- Short, imperative commit messages, for example `add extraVolumes to the test pods`.
- Fill in the pull request template.

## License

This repository is under the [MIT license](LICENSE). By opening a pull request, you agree that your contribution is licensed under it.
