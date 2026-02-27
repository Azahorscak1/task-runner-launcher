# Minimal Helm chart deployment plan

## Current state

- **Repo**: Go CLI (`cmd/launcher/main.go`) that runs as a **sidecar** next to n8n; entrypoint is `task-runner-launcher <runner-type(s)>` (e.g. `javascript python`).
- **No container image here**: Release workflow builds only Linux binaries; images are built in the main n8n repo (docs/release.md).
- **Runtime needs**: Config file (e.g. `/etc/n8n-task-runners.json`), env (e.g. `N8N_RUNNERS_AUTH_TOKEN`, `N8N_RUNNERS_TASK_BROKER_URI`), health on port 5680 (docs/setup.md).

## Target layout (Helm conventions)

Use a **charts directory at repo root** and one chart inside it:

```text
charts/
└── task-runner-launcher/
    ├── Chart.yaml
    ├── values.yaml
    ├── templates/
    │   ├── _helpers.tpl
    │   ├── deployment.yaml
    │   ├── service.yaml
    │   ├── configmap.yaml
    │   └── NOTES.txt
    └── README.md
```

- **Chart name**: `task-runner-launcher` (lowercase, dashes) per [Helm conventions](https://helm.sh/docs/chart_best_practices/conventions/#chart-names).
- **No `namespace` in templates**; namespace is set at install time (`helm install … --namespace …`) per best practices.

## Implementation steps

### 1. Create chart metadata and values

- **Chart.yaml**: `name: task-runner-launcher`, `version: 0.1.0`, `appVersion` from repo (or match binary release), `description` and `keywords` for the launcher.
- **values.yaml** (flat where possible, documented, [values best practices](https://helm.sh/docs/chart_best_practices/values/)):
  - **image**: `repository`, `tag`, `pullPolicy` (defaults pointing at an image that includes the launcher, e.g. n8n runners image or a placeholder; no image is built in this repo).
  - **runnerTypes**: list of runner types (e.g. `["javascript"]`) for container args.
  - **config**: inline JSON string or path for the launcher config file (see docs/setup.md); mount via ConfigMap.
  - **env**: map or list for required/optional env (e.g. `N8N_RUNNERS_AUTH_TOKEN`, `N8N_RUNNERS_TASK_BROKER_URI`); support secret for auth token.
  - **healthCheckPort**: launcher health port (default `5680`).
  - **resources**, **replicaCount** (optional, for a standalone Deployment).
  - **common labels**: use standard labels in `_helpers.tpl` (see step 2).

### 2. Add standard labels and helpers

- **templates/_helpers.tpl**: Define namespaced full name and the [recommended labels](https://helm.sh/docs/chart_best_practices/labels/#standard-labels):
  - `app.kubernetes.io/name`, `app.kubernetes.io/instance`, `app.kubernetes.io/version`, `app.kubernetes.io/managed-by`, `helm.sh/chart`.
- Use `{{ template "task-runner-launcher.name" . }}`-style namespaced names to avoid global conflicts.

### 3. Kubernetes resources (one resource per template file)

- **deployment.yaml**: Pod spec with single container: `image` from values, `args: {{ .Values.runnerTypes }}`, env from values, volumeMount for config at `/etc/n8n-task-runners.json` (or `N8N_RUNNERS_CONFIG_PATH`). Liveness/readiness: `httpGet` on `:5680/healthz`. Apply standard labels from helpers.
- **service.yaml**: ClusterIP (or headless if needed later) exposing the health port (5680) for in-cluster health checks; selectors from helpers.
- **configmap.yaml**: Launcher config JSON from values (e.g. `runner-type`, `workdir`, `command`, `args`, `health-check-server-port`, etc.). Only created if config is provided via values.
- **Secret** (optional): For `N8N_RUNNERS_AUTH_TOKEN` from value or existing secret reference; keep minimal (e.g. document that users can pass existingSecret).

### 4. Documentation and notes

- **templates/NOTES.txt**: Short post-install instructions (e.g. set auth token, broker URI, and ensure n8n broker is reachable; link to docs/setup.md).
- **charts/task-runner-launcher/README.md**: How to install from the charts dir (`helm install my-launcher ./charts/task-runner-launcher -f my-values.yaml`), required values (image, runnerTypes, config, auth), and that the launcher is typically used as a sidecar with n8n (this chart is a standalone Deployment for flexibility).

### 5. Out of scope (minimal)

- **No Dockerfile in this repo**: Chart assumes an existing image (e.g. from n8n repo or future launcher image).
- **No CI for chart**: No packaging/push to a registry or `helm repo` in this plan; users install from `./charts/task-runner-launcher` or a copy.
- **No dependency chart**: Single chart only; no `charts/` subdir for dependencies unless a later step adds one.

## Flow (high level)

```mermaid
flowchart LR
  subgraph repo [This repo]
    chartsDir[charts/]
    chart[task-runner-launcher]
    chartsDir --> chart
  end
  subgraph install [User]
    helmInstall["helm install from charts/"]
    k8s[Kubernetes]
    helmInstall --> k8s
  end
  chart --> helmInstall
```

## Files to add (summary)

| Path | Purpose |
|------|--------|
| `charts/task-runner-launcher/Chart.yaml` | Chart metadata |
| `charts/task-runner-launcher/values.yaml` | Documented defaults (image, runnerTypes, config, env, port) |
| `charts/task-runner-launcher/templates/_helpers.tpl` | Standard labels + name helpers |
| `charts/task-runner-launcher/templates/deployment.yaml` | Launcher Deployment (args, env, config mount, health probe) |
| `charts/task-runner-launcher/templates/service.yaml` | Service for health port |
| `charts/task-runner-launcher/templates/configmap.yaml` | Config file content (conditional) |
| `charts/task-runner-launcher/templates/NOTES.txt` | Post-install notes |
| `charts/task-runner-launcher/README.md` | Install and usage from charts dir |

Optional: `templates/secret.yaml` or values for referencing an existing secret for the auth token.

## Verification

- Run `helm lint ./charts/task-runner-launcher`.
- Run `helm template test ./charts/task-runner-launcher` and confirm Deployment, Service, and (when config provided) ConfigMap render with correct args, env, and health port.
