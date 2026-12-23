# Nocleye API Gateway Helm chart

Deploys the [Nocleye API Gateway](https://nocleye.com) as a standalone edge gateway: a Deployment, a public Service, an internal support Service and the config as a ConfigMap. It creates no CRDs, no cluster-wide RBAC and no hooks that change your cluster.

Requires Kubernetes 1.30+ and Helm 3.8+.

## Install

Write your gateway config (see the [configuration docs](https://nocleye.com/docs)), check it, then install:

```bash
docker run --rm -v "$PWD:/work:ro" -w /work nocleye/api-gateway:v0.9.0-beta check --ci gateway.yaml

helm install gw oci://registry-1.docker.io/nocleye/api-gateway-chart --version 0.2.0 \
  --namespace gateway --create-namespace \
  --set-file config.content=gateway.yaml
```

Then:

```bash
helm test gw -n gateway --logs   # runs nocleye check on the deployed config and calls /readyz
```

The chart runs one replica by default. For high availability set `replicaCount: 2` or more, or turn on `autoscaling`. `InMemory` rate limits are counted per pod: to share them between replicas, use `State: Database` with Redis.

## Config

Give the config in exactly one way:

| Value | Use it when |
|---|---|
| `config.content` | You keep `gateway.yaml` as a file. Pass it with `--set-file config.content=gateway.yaml`. Written as-is. |
| `config.inline` | You want the config inside your values file as YAML. Helm can render numbers over 1000000 in scientific notation, so use `content` for those. |
| `config.existingConfigMap` | Another tool owns the ConfigMap. The key must equal `config.fileName`. |

Changing the config rolls the pods. The gateway has no hot reload, and a live config swap through the support API only lives in one pod's memory until it restarts.

## Secrets the config references

Files go under `auths/` (keys, client secrets) and `certs/` (CA bundles). Reference them in the config as `file:<name>`:

```yaml
auths:
  - secretName: gateway-jwt
    items:
      - key: hs256.key
certs:
  - secretName: upstream-ca
    items:
      - key: ca.crt
        path: ca.pem
```

Values referenced as `env:<NAME>`, such as a Redis password, come from `extraEnv` or `extraEnvFrom`:

```yaml
extraEnv:
  - name: REDIS_PASSWORD
    valueFrom:
      secretKeyRef: {name: redis, key: password}
```

## TLS

To serve HTTPS from the gateway, point `tls.existingSecret` to a `kubernetes.io/tls` Secret (a cert-manager `Certificate` creates one) and set `tls.enabled: true`. The gateway re-reads the certificate every 10 seconds, so renewals need no restart. To terminate TLS at a cloud load balancer instead, leave `tls.enabled: false`.

To redirect `http://` to `https://`, turn on `httpsRedirect`. It opens a second Service port that answers every request with a `308` to port 443:

```yaml
tls:
  enabled: true
  existingSecret: gateway-tls
service:
  port: 443
httpsRedirect:
  enabled: true   # Service port 80
```

## Support server

Port 8081 serves `/healthz`, `/readyz`, `/metrics` (when `metrics.enabled`) and the live config API. The chart exposes it through a separate ClusterIP Service only. The probes, `/metrics` and the testing proxy don't require the support token, so keep the port internal. `networkPolicy.enabled: true` limits it to the release namespace plus `networkPolicy.supportFrom`.

The support token is generated on install and kept across upgrades. To manage it yourself, set `support.token.existingSecret`. Tools that render charts without cluster access (for example Argo CD) generate a new token on every render, so set an existing Secret there.

## Good to know

- **Redis:** rate limit counts and sessions are kept across gateway upgrades. With the default `FailMode: closed`, a Redis outage returns 429 on rate limited routes. Redis must be a single node.
- **Balancing over backend pods:** a normal Service balances per connection. To let the gateway balance per request, point the server's `URL` at a headless Service and add `LoadBalancing: {Source: DNS}` ([docs](https://nocleye.com/docs/guides/routing/load-balancing/)).
- **Behind a load balancer:** set `gateway.trustedProxies` to its range, so the gateway trusts its `X-Forwarded-For` and `X-Forwarded-Proto`. If it does not send `X-Forwarded-For`, set `service.externalTrafficPolicy: Local` to keep the client IP.
- **CPU limits:** set `gateway.workerThreads` to match the limit.

All values are documented in [values.yaml](values.yaml), and `values.schema.json` rejects unknown or invalid ones before anything is deployed.

## Verify the chart

Every release is signed with the Nocleye release key (fingerprint `3DCA 08C1 3DBE 1259 7B6D  65BB 4973 FD1B 37BB 739C`). The signatures are attached to the [GitHub release](https://github.com/nocleye/api-gateway-helm/releases) of each version:

```bash
V=0.2.0
R=https://github.com/nocleye/api-gateway-helm/releases/download/api-gateway-chart-$V
helm pull oci://registry-1.docker.io/nocleye/api-gateway-chart --version $V
curl -fsSLO $R/api-gateway-chart-$V.tgz.asc
curl -fsSL $R/nocleye.asc | gpg --import
gpg --verify api-gateway-chart-$V.tgz.asc api-gateway-chart-$V.tgz
helm install gw ./api-gateway-chart-$V.tgz -n gateway --create-namespace --set-file config.content=gateway.yaml
```

`api-gateway-chart-$V.digests` (also signed) lists the registry digest, to pin the chart as `oci://registry-1.docker.io/nocleye/api-gateway-chart@sha256:...`.

## Licence

The chart is under the [MIT license](LICENSE). It deploys the gateway image, which has its own license: free to run, including in a business, but not to be redistributed, modified, sold or offered as a hosted service. The chart only references the image on Docker Hub and never copies it. The gateway license and third-party notices for each release are in [licenses](https://github.com/nocleye/api-gateway/tree/main/licenses).
