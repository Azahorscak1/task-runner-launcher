# Helm Chart

The `task-runner-launcher` Helm chart deploys the launcher as a standalone Kubernetes Deployment. This is an alternative to running it as a sidecar container injected into an existing n8n pod.

## Prerequisites

- Kubernetes 1.23+
- Helm 3.x
- A running n8n instance (>= 1.69.0) with task runners enabled in external mode:
  ```
  N8N_RUNNERS_ENABLED=true
  N8N_RUNNERS_MODE=external
  ```
- The n8n task broker must be reachable from the launcher pod (default: `http://n8n:5679`)
- A shared `N8N_RUNNERS_AUTH_TOKEN` between the n8n instance and the launcher

## Installation

### From the repository

```sh
git clone https://github.com/n8n-io/task-runner-launcher
cd task-runner-launcher

helm install my-launcher ./charts/task-runner-launcher \
  --set auth.token=my-secret-token \
  --set taskBrokerUri=http://n8n:5679
```

### With a custom values file

```sh
helm install my-launcher ./charts/task-runner-launcher -f my-values.yaml
```

Example `my-values.yaml`:

```yaml
image:
  repository: n8nio/runners
  tag: "1.0.0"

runnerTypes:
  - javascript

taskBrokerUri: "http://n8n.default.svc.cluster.local:5679"

auth:
  existingSecret: my-n8n-runner-secret
  existingSecretKey: auth-token

config:
  - runner-type: javascript
    workdir: /home/node
    command: node
    args: ["runner.js"]
    health-check-server-port: 5681

resources:
  requests:
    cpu: 100m
    memory: 128Mi
  limits:
    cpu: 200m
    memory: 256Mi

securityContext:
  allowPrivilegeEscalation: false
  readOnlyRootFilesystem: true
  capabilities:
    drop:
      - ALL
```

## Configuration

| Parameter | Description | Default |
|-----------|-------------|---------|
| `replicaCount` | Number of launcher pods | `1` |
| `image.repository` | Container image repository | `n8nio/runners` |
| `image.tag` | Container image tag (defaults to `appVersion`) | `""` |
| `image.pullPolicy` | Image pull policy | `IfNotPresent` |
| `imagePullSecrets` | Image pull secrets for private registries | `[]` |
| `nameOverride` | Override chart name | `""` |
| `fullnameOverride` | Override fully qualified app name | `""` |
| `serviceAccount.create` | Create a ServiceAccount | `false` |
| `serviceAccount.annotations` | ServiceAccount annotations | `{}` |
| `serviceAccount.name` | ServiceAccount name | `""` |
| `runnerTypes` | Runner types to manage (container args) | `["javascript", "python"]` |
| `config` | Launcher config JSON (creates ConfigMap); set to `null` to skip | `null` |
| `taskBrokerUri` | n8n task broker URI | `http://n8n:5679` |
| `healthCheckPort` | Launcher health check port | `5680` |
| `env` | Extra environment variables (key-value map) | `{}` |
| `auth.existingSecret` | Name of existing Secret for auth token | `""` |
| `auth.existingSecretKey` | Key in existing Secret | `auth-token` |
| `auth.token` | Auth token value (chart creates a Secret) | `""` |
| `resources` | CPU/memory resource requests and limits | `{}` |
| `podSecurityContext` | Pod-level security context | `{}` |
| `securityContext` | Container-level security context | `{}` |
| `podAnnotations` | Annotations added to pods | `{}` |
| `nodeSelector` | Node labels for pod assignment | `{}` |
| `tolerations` | Tolerations for pod scheduling | `[]` |
| `affinity` | Affinity rules for pod scheduling | `{}` |

## Authentication

The launcher requires `N8N_RUNNERS_AUTH_TOKEN` to authenticate with the n8n task broker. You have two options:

**Option A: Provide a token value** (chart creates a Secret):

```sh
helm install my-launcher ./charts/task-runner-launcher --set auth.token=my-secret-token
```

**Option B: Reference an existing Secret** (recommended for production):

```sh
helm install my-launcher ./charts/task-runner-launcher \
  --set auth.existingSecret=my-n8n-secret \
  --set auth.existingSecretKey=runner-auth-token
```

## Config file

When `config` is set in values, the chart creates a ConfigMap mounted at `/etc/n8n-task-runners.json`. Each entry in the list defines a runner type:

```yaml
config:
  - runner-type: javascript
    workdir: /home/node
    command: node
    args: ["runner.js"]
    health-check-server-port: 5681
  - runner-type: python
    workdir: /home/node
    command: python3
    args: ["runner.py"]
    health-check-server-port: 5682
```

When `config` is `null` (default), no ConfigMap is created. In this case the image must already include a config file, or you must set `N8N_RUNNERS_CONFIG_PATH` via the `env` map.

See [setup.md](setup.md#config-file) for full config file documentation.

## Testing the installation

### Helm test

The chart includes a built-in test that verifies the health endpoint is reachable:

```sh
helm test my-launcher
```

This runs a pod that connects to the launcher's `/healthz` endpoint on the health check port.

### Manual verification

1. Check that the pods are running:

```sh
kubectl get pods -l app.kubernetes.io/name=task-runner-launcher
```

2. Check the launcher logs:

```sh
kubectl logs -l app.kubernetes.io/name=task-runner-launcher
```

You should see output like:
```
INFO  [launcher:js] Starting launcher goroutine...
INFO  [launcher:js] Waiting for task broker to be ready...
```

3. Verify the health endpoint:

```sh
kubectl port-forward svc/my-launcher-task-runner-launcher 5680:5680
curl http://localhost:5680/healthz
```

4. Confirm the launcher can reach the task broker. If the launcher repeatedly logs `Waiting for task broker to be ready...`, verify:
   - The n8n instance is running with `N8N_RUNNERS_ENABLED=true` and `N8N_RUNNERS_MODE=external`
   - The `taskBrokerUri` value resolves to the n8n service from inside the cluster
   - The `N8N_RUNNERS_AUTH_TOKEN` matches between n8n and the launcher

### Dry-run and template rendering

Before installing, you can preview the rendered manifests:

```sh
# Lint the chart
helm lint ./charts/task-runner-launcher

# Render templates without installing
helm template my-launcher ./charts/task-runner-launcher -f my-values.yaml
```

## Upgrading

```sh
helm upgrade my-launcher ./charts/task-runner-launcher -f my-values.yaml
```

When the `config` value changes, the Deployment automatically rolls out new pods (via a config checksum annotation on the pod template).

## Uninstalling

```sh
helm uninstall my-launcher
```
