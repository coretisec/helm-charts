# coretishield-agent

The optional CoretiShield agent as a DaemonSet: one pod per node. It reads the node's processes, containers and
logs through read-only host mounts and sends findings and inventory to CoretiShield. Raw logs stay on the node.

Install instructions, permissions and examples are in the
[repository README](https://github.com/coretisec/helm-charts#readme).

```sh
helm repo add coretisec https://coretisec.github.io/helm-charts
helm install coretishield-agent coretisec/coretishield-agent -n coretishield-agent \
  --set cluster.name=<cluster name> \
  --set enrollment.existingSecret=cshield-agent-enroll \
  --set enrollment.clusterToken=true \
  --set 'imagePullSecrets[0].name=cshield-agent-pull'
```

## Main values

| Value | Default | Meaning |
|---|---|---|
| `server` | `https://app.coretisec.com` | Your CoretiShield address |
| `cluster.name` | `""` | Cluster name; must equal the name of the cluster enrollment token |
| `environment` | `unknown` | `production`, `staging`, `development`, `test`, `qa`, `dr` or `shared` |
| `criticality` | `medium` | `low`, `medium`, `high` or `critical` |
| `enrollment.existingSecret` | `""` | Secret with `enrollment-token`, `access-client-id`, `access-client-secret` |
| `enrollment.clusterToken` | `false` | `true`: one token for every node (recommended) |
| `image.repository` / `image.tag` | agent image / chart `appVersion` | Change only when you mirror the image |
| `imagePullSecrets` | `[]` | Pull secret for the agent image |
| `enforcement.enabled` | `false` | Allow source blocking on the nodes (also needs the portal switch and approval) |
| `resources`, `tolerations`, `nodeSelector` | see `values.yaml` | Scheduling and limits |

All values, with comments: [`values.yaml`](values.yaml).
