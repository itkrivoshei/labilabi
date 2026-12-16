# labilabi

Kubernetes homelab on a single laptop, fully defined as code. Starts and stops with one command.

![Homepage](docs/screenshots/homepage.png)

## Stack

- **kind**: Kubernetes cluster in Docker (control plane + worker)
- **Terraform**: builds the cluster and installs everything (runs inside `make up`)
- **Cilium**: CNI, kube-proxy replacement, Gateway API
- **cert-manager**: lab CA, HTTPS for `*.lab.localhost`
- **Tailscale operator**: private access from other devices, no open ports
- **Prometheus + Grafana**: metrics and dashboards
- **Loki + OTel Collector**: logs from every container

## Apps

- **Homepage**: start page with every app and its status
- **Headlamp**: cluster UI
- **Vaultwarden**: password manager (Bitwarden-compatible)
- **Uptime Kuma**: uptime monitoring

## Commands

```bash
make up          # start the lab (builds it the first time)
make down        # stop the lab, free RAM, keep everything
make apply       # after editing files: send changes to the lab
make status      # nodes, pods, RAM
make passwords   # Grafana login
make token       # Headlamp login
make trust-ca    # trust the lab's HTTPS (once, after a rebuild)
make destroy     # delete the lab completely
```

## Addresses

Laptop: `https://<app>.lab.localhost`

Tailnet: `https://<app>.<tailnet>.ts.net`. Turn on once with `make tailscale-login` (OAuth client from the Tailscale admin console).

Apps: `home` · `headlamp` · `grafana` · `prometheus` · `vault` · `uptime`

## New PC

```bash
curl https://mise.run | sh                     # mise, then activate it in your shell
mise install                                   # kind, kubectl, terraform, ansible
cd ansible && ansible-playbook setup.yml -K    # Docker etc. (log out/in after)
make up
```

Windows PC: build the install USB with `make windows-usb`, see [windows/](windows/README.md).

## Docs

[tools.md](docs/tools.md) · [machine.md](docs/machine.md) · [windows](windows/README.md)
