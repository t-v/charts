# t-v/charts

Standalone, publicly-published Helm charts, each released and versioned
independently and pushed as an OCI artifact to `oci://ghcr.io/t-v/charts/<name>`.

## Charts

| Chart | Description |
| --- | --- |
| [adguard](charts/adguard) | Network-wide ad and tracker blocking DNS server with a web UI |
| [adguardhome-sync](charts/adguardhome-sync) | Replicates AdGuard Home configuration from one authoritative instance to one or more replicas |
| [apprise](charts/apprise) | Apprise API - a notification gateway for 100+ services behind one HTTP API |
| [flaresolverr](charts/flaresolverr) | A proxy server that bypasses Cloudflare and DDoS-Guard protection, using a headless browser |
| [metube](charts/metube) | A web UI for youtube-dl / yt-dlp, letting you queue downloads from a browser |
| [common](charts/common) | Shared library chart (not directly installable) used by every chart above |

Each chart's own README (linked above) documents its values and defaults.

## Installing a chart

```sh
helm install <release-name> oci://ghcr.io/t-v/charts/<name> --version <x.y.z>
```

or as an Argo CD `Application` / `ApplicationSet` source:

```yaml
source:
  repoURL: oci://ghcr.io/t-v/charts/<name>
  targetRevision: <x.y.z>
```

or as a `dependencies:` entry in another chart's `Chart.yaml`:

```yaml
dependencies:
  - name: common
    version: "0.1.x"
    repository: "oci://ghcr.io/t-v/charts"
```

## Argo CD Image Updater

Charts built on `common` expose `integration.argocdImageUpdater`, defaulted
**off**. A consuming GitOps repo turns it on and supplies its own write-back
target via a Helm values override, for example `helm.valuesObject` on an
Argo CD `Application`:

```yaml
helm:
  valuesObject:
    integration:
      argocdImageUpdater:
        enabled: true
        applicationName: <app>
        writeBackConfig:
          method: git
          gitConfig:
            repository: "git@github.com:<you>/<your-gitops-repo>.git"
            branch: HEAD
            writeBackTarget: "helmvalues:/values/<app>.yaml"
```

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md) for the repo layout, release process
and CI.

## License

[MIT](LICENSE) for the chart templates, scripts and CI in this repo. Each
chart deploys a separate upstream application under its own license - see
that chart's own `Chart.yaml` (`sources`, `artifacthub.io/license`) or
README.
