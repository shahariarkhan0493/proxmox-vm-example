# Monitoring Configuration

Configuration baseline recorded on **17 September 2026**, based on the homelab notes and deployment confirmations. This is a reconstruction of the documented configuration, not a live configuration export. Image tags below record the deployed choices; they are not recommendations to upgrade.

## Overview

The `monitoring` VM runs four independent Docker Compose projects:

| Service | Purpose | Image | Directory | Endpoint |
| --- | --- | --- | --- | --- |
| Uptime Kuma | Availability checks and notifications | `louislam/uptime-kuma:2` | `/opt/uptime-kuma` | `http://192.168.1.4:3001` |
| Prometheus | Metrics collection and retention | `prom/prometheus:v3.14.0` | `/opt/prometheus` | `http://192.168.1.4:9090` |
| Node Exporter | Metrics from the monitoring VM | `quay.io/prometheus/node-exporter:v1.12.1` | `/opt/node-exporter` | `http://192.168.1.4:9100/metrics` |
| Grafana | Metrics dashboards | `grafana/grafana:13.2.2` | `/opt/grafana` | `http://192.168.1.4:3000` |

Uptime Kuma checks availability independently of Prometheus. Prometheus scrapes itself and Node Exporter. Grafana queries Prometheus. Node Exporter measures the Debian VM, **not the physical Proxmox host or NAS**. 

## VM and network

| Setting | Configuration |
| --- | --- |
| Proxmox host | `pve1` — `192.168.1.2` |
| VM | `100` — `monitoring` |
| Guest operating system | Debian 13 |
| Administrative user | `skhomelab` |
| Network interface | `ens18` |
| Static address | `192.168.1.4/24` |
| Default gateway | `192.168.1.1` |
| Intended DNS resolver | Router at `192.168.1.1` |
| DNS search domain | `home.arpa` |
| NAS | `nas1` — `192.168.1.3` |
| Guest integration | QEMU Guest Agent installed and running |
| Container runtime | Docker Engine with Docker Compose plugin |

Static networking and DNS resolution were tested successfully during setup. Confirm the current resolver files before automating them; the exact final resolver configuration was not captured. A DNS record for `monitoring.home.arpa` is not confirmed.

The final VM CPU, RAM and disk allocation should be recorded from `qm config 100` on `pve1`; earlier sizing suggestions are not treated as deployed settings. 

## Filesystem layout

Each service has its own Compose project directly under `/opt`. The earlier `/opt/services` layout was retired.

```text
/opt/
├── uptime-kuma/
│   ├── docker-compose.yml
│   └── data/
├── prometheus/
│   ├── docker-compose.yml
│   ├── config/
│   │   └── prometheus.yml
│   └── data/
├── node-exporter/
│   └── docker-compose.yml
└── grafana/
    ├── docker-compose.yml
    ├── data/
    └── provisioning/
        └── datasources/
            └── prometheus.yml
```

The three application projects use their own default Compose bridge networks. Node Exporter uses host networking. Grafana reaches Prometheus through the VM's LAN address.

## Uptime Kuma

`/opt/uptime-kuma/docker-compose.yml`:

```yaml
services:
  uptime-kuma:
    image: louislam/uptime-kuma:2
    restart: always
    volumes:
      - ./data:/app/data
    ports:
      - "3001:3001"
```

SQLite was selected during initial setup. The `data` directory contains the application database and persistent settings, including monitors, accounts and notification configuration. Startup logs reported version `2.5.5`; the Compose tag `:2` floats within that major version and does not pin that exact release.

Documented monitors:

| Name | Type | Target | Notes |
| --- | --- | --- | --- |
| `pve1 - Host` | Ping | `192.168.1.2` | Host reachability |
| `pve1 - Web Interface` | HTTP(s) | `https://192.168.1.2:8006` | Ignore TLS errors for the current self-signed certificate |
| `nas1 - Host` | Ping | `192.168.1.3` | Host reachability |
| `nas1 - Samba` | TCP port | `192.168.1.3:445` | Port availability; does not test file access |
| Prometheus | HTTP(s) | `http://192.168.1.4:9090/-/healthy` | Application health endpoint |
| Grafana | HTTP(s) | `http://192.168.1.4:3000/api/health` | Application health endpoint |

Setup used a 60-second heartbeat interval, 3 retries and a 20-second retry interval. Check individual monitor settings in the UI before translating them into automation. The proposed `monitoring - SSH` monitor was explicitly omitted. 

Email notifications use Brevo SMTP at `smtp-relay.brevo.com:587` with STARTTLS. Certificate validation remains enabled and STARTTLS is not disabled. SMTP login, SMTP key, verified sender and recipient are private configuration and are intentionally excluded from this document. Down and recovery notification tests passed. 

## Prometheus

`/opt/prometheus/docker-compose.yml`:

```yaml
services:
  prometheus:
    image: prom/prometheus:v3.14.0
    restart: always
    command:
      - --config.file=/etc/prometheus/prometheus.yml
      - --storage.tsdb.path=/prometheus
      - --storage.tsdb.retention.time=15d
      - --storage.tsdb.retention.size=10GB
    volumes:
      - ./config/prometheus.yml:/etc/prometheus/prometheus.yml:ro
      - ./data:/prometheus
    ports:
      - "9090:9090"
```

`/opt/prometheus/config/prometheus.yml`:

```yaml
global:
  scrape_interval: 15s
  evaluation_interval: 15s

scrape_configs:
  - job_name: prometheus
    static_configs:
      - targets:
          - localhost:9090

  - job_name: node-exporter
    static_configs:
      - targets:
          - 192.168.1.4:9100
        labels:
          instance: monitoring
```

Here `localhost:9090` refers to Prometheus inside its own container. The Node Exporter target uses the VM address because it runs in host network mode.

The documented data directory ownership is `65534:65534`. Retention is configured for 15 days with a 10 GB size threshold. This is not a filesystem quota; allow disk headroom for the write-ahead log, active data and retention processing. No Prometheus alert rules or Alertmanager deployment are recorded. 

## Node Exporter

`/opt/node-exporter/docker-compose.yml`:

```yaml
services:
  node-exporter:
    image: quay.io/prometheus/node-exporter:v1.12.1
    restart: always
    network_mode: host
    pid: host
    command:
      - --path.rootfs=/host
    volumes:
      - /:/host:ro,rslave
```

The VM root filesystem is mounted at `/host` for metric collection. No persistent application data or Docker port mapping is required. Prometheus identifies this target with `job="node-exporter"` and `instance="monitoring"`. 

## Grafana

`/opt/grafana/docker-compose.yml`:

```yaml
services:
  grafana:
    image: grafana/grafana:13.2.2
    restart: always
    environment:
      GF_USERS_ALLOW_SIGN_UP: "false"
      GF_AUTH_ANONYMOUS_ENABLED: "false"
    volumes:
      - ./data:/var/lib/grafana
      - ./provisioning:/etc/grafana/provisioning:ro
    ports:
      - "3000:3000"
```

`/opt/grafana/provisioning/datasources/prometheus.yml`:

```yaml
apiVersion: 1
datasources:
  - name: Prometheus
    uid: prometheus
    type: prometheus
    access: proxy
    url: http://192.168.1.4:9090
    isDefault: true
    editable: true
```

The documented data directory ownership is `472:472`. Grafana state is persisted under `data`; the data source is provisioned from a read-only mounted file.

**Node Exporter Full**, dashboard ID **1860**, was imported through the UI and connected to Prometheus. It displays the `monitoring` instance. The dashboard JSON is not yet captured as a provisioned configuration file. 

## Operations and verification

Run these commands inside the `monitoring` VM. For each project, validate and apply configuration from its directory:

```bash
cd /opt/prometheus
docker compose config --quiet
docker compose up -d
docker compose ps
docker compose logs --tail=50
```

Use the corresponding `/opt/<service>` directory for the other projects. `up -d` applies Compose changes; `restart` alone does not apply changes to the container definition. All four services use `restart: always`. 

Useful checks:

```bash
# Uptime Kuma: a redirect to its UI/login can be normal.
curl -I http://127.0.0.1:3001

# Prometheus health and configuration validation.
curl -fsS http://127.0.0.1:9090/-/healthy
docker compose -f /opt/prometheus/docker-compose.yml exec prometheus \
  promtool check config /etc/prometheus/prometheus.yml

# Exporter response and Grafana health.
curl -fsS http://127.0.0.1:9100/metrics -o /tmp/node-exporter-metrics.txt
curl -fsS http://127.0.0.1:3000/api/health
```

In Prometheus, check the Targets page and query `up`: both configured targets should return `1`. Query `up{job="node-exporter"}` to isolate the VM exporter. In Grafana, confirm that the dashboard displays recent metrics.

Deployment checks for all four services passed according to the setup conversation. A VM reboot persistence test was explicitly completed for Uptime Kuma before the rest of the stack was deployed; a later reboot test of the complete stack is not recorded.

## Backup and restore

| Setting | Documented state |
| --- | --- |
| Proxmox backup storage | `nas-backups`, using NFS on `nas1` |
| NAS export | `/tank/backups/proxmox` |
| Backup files | `/tank/backups/proxmox/dump/` |
| Export client | `192.168.1.2` (`pve1`) |
| Export options | `rw,sync,no_subtree_check,no_root_squash` |
| Backup mode / compression | Snapshot / ZSTD |
| Backup ownership | Root on NAS; the proposed `pvebackup` mapping was deferred |
| Restore test | Restored to temporary VM `900`, verified through its console, then removed |

The restore test used an isolated network connection to avoid duplicating the production static IP. Uptime Kuma worked in the restored VM. **This test predates the Prometheus and Grafana deployment**, so it establishes recovery of the earlier VM state rather than the complete current stack.

The local `/opt` data directories are part of the VM disk and should be included in its VM backup, provided that disk is enabled for backup. The Compose files alone do not recover the application databases or metrics history.

A daily 03:00 backup schedule with 7 daily, 4 weekly and 3 monthly backups was proposed; its activation is not confirmed. An independent external backup remains planned.

## Follow-up work

- Record the actual VM resource allocation, disk backup flags and final network/resolver configuration.
- Take a fresh VM backup containing the complete stack and repeat an isolated restore test.
- Confirm the Proxmox backup schedule and retention policy.
- Repeat the VM reboot test with all four services installed.
- Extract the Compose and provisioning examples into version-controlled files after comparing them with the live VM.
- Export the Grafana dashboard JSON for file provisioning.
- Keep database directories, SMTP credentials, passwords and other runtime secrets out of Git.
- Add physical Proxmox and NAS metrics separately if required; the current exporter covers only the monitoring VM.

Uptime Kuma shares the Proxmox host it monitors. If that host or the monitoring VM stops, Kuma cannot send an outage alert. An independent monitoring location would cover that failure case.

