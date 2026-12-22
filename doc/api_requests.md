# Refused requests: authentication, authorisation, admission

**Symptom:** `kubectl` or a controller gets `401`, `403`, or a message from a
webhook.

## Mechanism

A request to the API server passes several gates in order.

| Gate | Question | Refusal |
|---|---|---|
| authentication | who is this? (certificate, token) | `401 Unauthorized` |
| authorisation | may they do this verb on this resource? (RBAC) | `403 Forbidden` |
| admission | is this object acceptable? (built-in rules, policies, webhooks) | usually `403` or `400`, naming the rule |
| validation | is it well formed? | `422 Invalid` |

RBAC only adds permissions: there is no rule that denies. A ServiceAccount is
an identity, and has no rights until a binding gives it some. Its token is
mounted into Pods unless `automountServiceAccountToken: false`.

## In Kubernetes

```sh
{{#include ../k8s/rbac.sh}}
```

```text
{{#include ../k8s/out/rbac.txt}}
```

## Diagnosing

`kubectl auth can-i <verb> <resource> --as=system:serviceaccount:<ns>:<name>`
answers the RBAC question directly. A message naming a webhook or policy means
RBAC already said yes. A webhook that is down, with `failurePolicy: Fail`,
blocks every request it covers, including perhaps those that would repair it.
The API server's audit log records who asked for what and what was answered.

## Change one thing

Add `secrets` to the Role's `--resource` list, and `list secrets` turns from
`no` to `yes`, with nothing restarted and no new token: authorisation is decided
on every request. It also lets that account read every Secret in the namespace,
so a Role is worth reading as a list of what is given away.
