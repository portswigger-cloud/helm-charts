# helm-charts
Helm charts and configuration for Burp Enterprise used on-prem and in the cloud

## OIDC login for cloud dev PR environments

The `burpsuite` chart's `oidc` block is for the cloud dev PR-environment composition only.
OIDC through this chart is unsupported for on-prem installations and is disabled by default.

The composition supplies `oidc`; `oidc.enabled` must be a YAML boolean. Strings, numbers,
arrays and objects are rejected during rendering.

The client Secret, and with SCIM the bearer token Secret, must exist in the release namespace. Only the web container mounts its value.
Non-secret settings are passed to web through its ConfigMap. OIDC needs no profile feature;
the application must include generic OIDC support (ENT-12083).

Optional `discoveryUrl`, `scopes` and `groupsClaim` configure generic discovery and claims.
The callback is `https://<first ingress host>/api-internal/oidc/callback`; register that exact URL
with the IdP. `egressHosts` is consumed by the dev composition's network policy, which allows
DNS and HTTPS on port 443 independently of agentic testing. Include every discovery/token/JWKS
host, with no wildcards.
Optional `displayName` sets the login button label (default "OpenID Connect" in the application).

SaaS supports only the deployment-configured PortSwigger IdP for OIDC. A customer-entered IdP (from the settings
page) is not supported, and its hosts are not added to the egress rules automatically. OIDC needs the server itself
to call the IdP for discovery (including the settings-page test discovery), JWKS key fetches and the token exchange.
`egressHosts` adds the configured IdP's hosts to the web pods' default-deny egress allow-list. It supplements the
base allow-list rather than replacing it, so some provider endpoints may already be reachable, but any IdP endpoint
not already permitted needs a platform egress change.

Optional `requireScim` and `blockScimPasswords` must be YAML booleans and are rendered only when set and OIDC is enabled,
as `BSEE_OIDC_REQUIRE_SCIM` and `BSEE_SSO_BLOCK_SCIM_PASSWORDS`. On cloud the application requires SCIM for
OIDC configured here unless `requireScim` is `false`, so set it to `false` to test OIDC without SCIM.
`blockScimPasswords: true` refuses password sign-in for SCIM-provisioned users and ignores SCIM passwords;
it is off when unset. The development-only `BSEE_OIDC_ALLOW_LOOPBACK_HTTP` is never rendered.

SCIM is configured under `oidc.scim` and only applies while `oidc.enabled` is true. It is off by default,
and no `BSEE_SCIM_*` setting other than the fixed `BSEE_SCIM_SERVER_HTTP_PORT` is rendered unless
`oidc.scim.enabled` is the YAML boolean `true`; any such setting makes the environment the only SCIM source.
An enabled SCIM block requires `oidc.scimClaim` (normally `sub`, matched exactly to the SCIM `userName`),
`bearerTokenSecretRef: {name, key}` and an explicit boolean `useTls`. The bearer token is mounted from the
Secret into web only and must be at least 32 characters, otherwise the application turns SCIM off. On these hosted (SaaS) environments set `useTls: false`, because TLS is terminated
upstream and the application rejects SCIM TLS when hosted, and leave `port` and `certificate` unset; the
SCIM port is fixed and a conflicting value is rejected. The `certificate.name` and
`certificate.secretRef: {name, base64Key, passwordKey}` values only pass through DAST's own SCIM certificate
settings and are not a supported hosted configuration.

Raw client secrets and SCIM tokens or certificates belong in neither values nor ConfigMaps. The platform operator owns secure
Secret creation, rotation, restart after rotation, and cleanup for each instance namespace.

Run `helm lint charts/*/` and `helm unittest --strict charts/*/` (helm-unittest v0.7.2).
