# CoretiSec Helm charts

Helm charts for running CoretiSec software in your own Kubernetes cluster.

| Chart | What it is |
|---|---|
| [`coretishield-agent`](charts/coretishield-agent) | The optional CoretiShield agent, one pod per node |

You need a CoretiShield account to use the agent: the chart alone does nothing without an enrollment token from
the portal.

## Quick start

**1. Get the values from the portal.** In CoretiShield open **Manage → Agents → Enroll → Kubernetes cluster**. It
gives you a cluster name and one enrollment token for the whole cluster. CoretiSec also gives you two access
credentials (a client ID and a client secret) and a pull credential for the agent image during onboarding.

**2. Create the namespace and the secrets.** The agent reads host processes and logs, so its namespace must allow
privileged pods.

```sh
kubectl create namespace coretishield-agent
kubectl label namespace coretishield-agent pod-security.kubernetes.io/enforce=privileged

# Enrollment token and access credentials (read them from files so they do not end up in your shell history)
kubectl -n coretishield-agent create secret generic cshield-agent-enroll \
  --from-file=enrollment-token=./enrollment-token.txt \
  --from-file=access-client-id=./access-client-id.txt \
  --from-file=access-client-secret=./access-client-secret.txt

# Pull credential for the agent image
kubectl -n coretishield-agent create secret docker-registry cshield-agent-pull \
  --docker-server=ghcr.io --docker-username='<user>' --docker-password="$PULL_TOKEN"
```

**3. Add the repository and install.**

```sh
helm repo add coretisec https://coretisec.github.io/helm-charts
helm repo update

helm install coretishield-agent coretisec/coretishield-agent \
  --namespace coretishield-agent \
  --set cluster.name=<cluster name from the portal> \
  --set environment=production \
  --set enrollment.existingSecret=cshield-agent-enroll \
  --set enrollment.clusterToken=true \
  --set 'imagePullSecrets[0].name=cshield-agent-pull'
```

**4. Check.** Each node enrolls once and then appears in the portal under **Manage → Agents** as
`<cluster name>/<node name>`.

```sh
kubectl -n coretishield-agent get pods -o wide
kubectl -n coretishield-agent logs ds/coretishield-agent --tail=50
```

If a pod logs `enrollment failed`, the line above it says why: the token expired or was revoked, the node limit of
the token is reached, or the access credentials were rejected.

## Upgrade and remove

```sh
helm repo update
helm upgrade coretishield-agent coretisec/coretishield-agent -n coretishield-agent --reuse-values

helm uninstall coretishield-agent -n coretishield-agent
kubectl delete namespace coretishield-agent
```

Agents in a DaemonSet do not update themselves: a new agent version reaches the cluster with `helm upgrade`.
Each node keeps its identity in `/var/lib/coretishield-agent` on the node. Delete that directory only if the node
should enroll again as a new agent. Remove the agents from the portal as well (**Manage → Agents**).

## What the agent can do in your cluster

- It runs as a privileged DaemonSet with the host process namespace and **read-only** mounts of the host file system,
  so it can see the node's processes, containers and logs.
- Its Kubernetes permissions are **read-only** (`get`, `list`, `watch` on workloads, services, ingresses, network
  policies and role bindings; no Secrets), plus one Lease it uses to elect a single reporting pod.
- It does not change anything in the cluster. Blocking a source address on the node is a separate option that is
  **off by default** (`enforcement.enabled`); it also needs to be switched on in the portal and each block needs a
  person's approval, or stays within limits you set in advance.
- Only findings and inventory leave the node. Raw logs stay where they are. See
  [what leaves your environment](https://docs.coretisec.com/reference-what-leaves-your-environment).

Every option is described in [`values.yaml`](charts/coretishield-agent/values.yaml).

## Examples

- [Minimal values file](examples/values.yaml)
- [Argo CD Application](examples/argocd/application.yaml)
- [Terraform (`helm_release`)](examples/terraform/main.tf)

## Requirements

Kubernetes 1.25 or later, Helm 3.8 or later, Linux nodes (amd64 or arm64), and outbound HTTPS from the nodes to
your CoretiShield address (`https://app.coretisec.com` unless CoretiSec gave you another one).

## Support

Documentation: https://docs.coretisec.com · Contact: https://coretisec.com

Copyright © CoretiSec. See [NOTICE](NOTICE).
