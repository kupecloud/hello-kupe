# Tenant hostname render failures

Both the hello-kupe and managed-database charts generate
`<hostPrefix>--<cluster>--<tenant>.kupe.run` by default. Set `domain` to use another
app domain. The default prefixes are `hello-kupe` and `todo` respectively.

If Helm refuses to render a generated hostname:

- `httpRoute.hostPrefix must be at least 3 characters`: choose a longer prefix.
- `httpRoute.hostPrefix cannot contain --`: remove the reserved separator from
  the prefix.
- `Generated hostname first label exceeds the 63-character limit`: shorten the
  prefix, cluster or tenant. Count both `--` separators (four characters) in the
  first label. A label of exactly 63 characters is allowed.

An explicit `httpRoute.hostname` bypasses these generated-name checks and does
not require `tenant` or `cluster`. Wildcards covering the configured `domain`
still fail: for `kupe.run`, this includes `*.kupe.run`, `*.apps.kupe.run` and
`*.run`. Use one exact name instead. A wildcard custom domain such as
`*.example.com` can render; configure its DNS and gateway separately.

Reproduce a normal hello-kupe render without deploying:

```bash
helm template x chart --set tenant=acme,cluster=c1
```

Expect `hello-kupe--c1--acme.kupe.run` in the HTTPRoute's `hostnames`. Run
`make helm-lint` to lint both charts and check positive and negative renders;
the managed-database checks supply sample image values and verify both routes.

The management deployment keeps its explicit `hello.kupe.cloud` hostname.
