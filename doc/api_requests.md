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

The same account gets `no`, then `yes`, with only a binding made in between: a
Role on its own grants nothing. The `403` names who asked, the verb and the
resource, which is everything an RBAC rule needs. The second refusal names a
policy (`PodSecurity "restricted:latest"`) and the fields it wants instead, so
it comes from admission and no Role would change it.

## Policies in the API server

Admission rules can be written in CEL, as objects that the API server evaluates
itself: `ValidatingAdmissionPolicy` since 1.30, `MutatingAdmissionPolicy` since
1.36. Nothing is called over the network, so there is no webhook to find, and no
webhook's log.

```sh
{{#include ../k8s/admission.sh}}
```

```text
{{#include ../k8s/out/admission.txt}}
```

A refusal names the policy and its binding. A mutation says nothing: the Pod was
created, with a 64 MiB limit that is in no manifest, and the kernel enforces it.
Mutating comes first, so the validating policy saw a Pod that already had the
limit.

## Diagnosing

`kubectl auth can-i <verb> <resource> --as=system:serviceaccount:<ns>:<name>`
answers the RBAC question directly. A message naming a webhook or policy means
RBAC already said yes. A webhook that is down, with `failurePolicy: Fail`,
blocks every request it covers, including perhaps those that would repair it.
For a field that nobody wrote, or a refusal with no webhook, list
`validatingadmissionpolicies`, `mutatingadmissionpolicies` and their bindings.
The API server's audit log records who asked for what and what was answered.

## Change one thing

Add `secrets` to the Role's `--resource` list, and `list secrets` turns from
`no` to `yes`, with nothing restarted and no new token: authorisation is decided
on every request. It also lets that account read every Secret in the namespace,
so a Role is worth reading as a list of what is given away.
