# Nocleye API Gateway Helm chart

Helm chart for the [Nocleye API Gateway](https://nocleye.com), a self-hosted API gateway that sits in front of your backend services.

```sh
helm install gw oci://registry-1.docker.io/nocleye/api-gateway-chart --version 0.1.0 \
  --namespace gateway --create-namespace --set-file config.content=gateway.yaml
```

- Chart, values and how to verify it: [charts/api-gateway-chart](charts/api-gateway-chart)
- Release notes: [releases](releases), with the GPG signatures attached to each [GitHub release](https://github.com/nocleye/api-gateway-helm/releases)
- Gateway documentation: [nocleye.com/docs](https://nocleye.com/docs)
- Contributing: [CONTRIBUTING.md](CONTRIBUTING.md). This repository is only for the chart: gateway issues go to [nocleye/api-gateway](https://github.com/nocleye/api-gateway/issues/new/choose)

## License

The chart is under the [MIT license](LICENSE). The gateway image it deploys has its own license, published with its third-party notices in [nocleye/api-gateway](https://github.com/nocleye/api-gateway/tree/main/licenses).
