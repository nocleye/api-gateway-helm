## What does this change?

<!-- A short description of the change and why it is needed. -->

## Related issue

<!-- e.g. Closes #12. New features and bigger changes need an issue first. -->

## Checklist

- [ ] `./scripts/release.sh check` passes.
- [ ] I installed the chart on a local cluster and `helm test` passes.
- [ ] New or changed values are in `values.yaml`, `values.schema.json` and the chart README.
- [ ] New optional features are off by default and covered in `ci/hardened-values.yaml`.
- [ ] No real secrets (tokens, keys, passwords, internal hostnames).
- [ ] I agree that my contribution is licensed under the MIT license (see [CONTRIBUTING.md](https://github.com/nocleye/api-gateway-helm/blob/main/CONTRIBUTING.md)).
