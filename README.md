# terraform-multicloud-foundation

[![ci](https://github.com/terraform-okirihq/terraform-multicloud-foundation/actions/workflows/ci.yml/badge.svg)](https://github.com/terraform-okirihq/terraform-multicloud-foundation/actions/workflows/ci.yml)
[![security](https://github.com/terraform-okirihq/terraform-multicloud-foundation/actions/workflows/security.yml/badge.svg)](https://github.com/terraform-okirihq/terraform-multicloud-foundation/actions/workflows/security.yml)
[![OpenSSF Scorecard](https://api.scorecard.dev/projects/github.com/terraform-okirihq/terraform-multicloud-foundation/badge)](https://scorecard.dev/viewer/?uri=github.com/terraform-okirihq/terraform-multicloud-foundation)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)

A production-ready, cloud-agnostic Terraform module that deploys the same
**network, servers, Kubernetes, databases, containers, serverless functions,
storage, security and monitoring** on **AWS, Azure or GCP** behind one shared
interface. It works the same with plain `terraform apply`,
Terraform CLI workspaces, HCP Terraform workspaces and CI/CD pipelines.

| | AWS | Azure | GCP |
|---|---|---|---|
| Network | VPC (DNS on), default security group locked down | Resource group (optional) + VNet | Custom-mode VPC |
| Subnets | Subnets spread across AZs, IGW + route table for public ones | Subnets, default outbound access only on public ones | Regional subnetworks with Private Google Access |
| NAT (private egress) | NAT gateway + Elastic IP | NAT gateway + static public IP | Cloud Router + Cloud NAT + reserved IP |
| Firewall | Security group: VPC-internal + `ingress_rules` | NSG on every subnet: `ingress_rules` | Firewall rules: internal + `ingress_rules` (by network tag) |
| Servers | EC2 with IMDSv2, encrypted gp3, SSM role, key pair | Linux VM with SSH key only, managed identity, boot diagnostics | Shielded VM, dedicated least-privilege service account |
| Storage | S3 bucket: versioned, SSE, public access blocked | Storage account (TLS 1.2, no public blobs, versioning) + private `data` container | GCS bucket: versioned, uniform access, public access prevention |
| **Kubernetes** | EKS (API auth, secrets encryption, control-plane logs) + managed node group | AKS (Entra ID RBAC, Cilium overlay, workload identity, Container Insights) | GKE regional, private nodes, Dataplane V2, workload identity |
| **Databases** | RDS PostgreSQL/MySQL, encrypted, Performance Insights, password in Secrets Manager | Flexible Server via private endpoint, password in Key Vault | Cloud SQL on private IP, TLS only, pgAudit, password in Secret Manager |
| **Registry** | ECR (KMS, scan on push, lifecycle) | Azure Container Registry, AcrPull for workloads | Artifact Registry (CMEK, cleanup policies) |
| **Containers** | ECS Fargate + ALB (WAF, access logs, HTTPS with your certificate), CPU autoscaling | Container Apps | Cloud Run with Direct VPC egress |
| **Functions** | Lambda in the VPC + function URL | Function App (Flex Consumption) + Application Insights | Cloud Functions 2nd gen |
| **Security** | KMS key (rotation), VPC flow logs | Key Vault (RBAC, purge protection) | Cloud KMS (rotation), subnet flow logs |
| **Cost** | AWS Budgets | Consumption budget on the resource group | Cloud Billing budget |
| **Monitoring** | CloudWatch alarms → SNS email | Log Analytics + metric alerts → action group email | Cloud Monitoring alert policies → email |

Everything beyond the network is **opt-in**: nothing is created unless you set it.

Servers default to **Ubuntu 24.04 LTS**. The portable sizes `small`, `medium` and
`large` map to a sensible machine type on each cloud, and any native type such as
`m7i.large`, `Standard_E4s_v5` or `n2-highmem-2` is passed through unchanged:

| size | AWS | Azure | GCP |
|---|---|---|---|
| `small` | t3.small | Standard_B2s | e2-small |
| `medium` | t3.large | Standard_D2s_v5 | e2-standard-2 |
| `large` | m6i.xlarge | Standard_D4s_v5 | n2-standard-4 |

The same `small`/`medium`/`large` names work for every other service:

| size | Kubernetes nodes (AWS / Azure / GCP) | Databases (AWS / Azure PG / GCP) | Containers (vCPU / memory) |
|---|---|---|---|
| `small` | t3.medium / D2s_v5 / e2-standard-2 | db.t4g.small / B1ms / 1 vCPU 3.75 GB | 0.5 / 1 GB |
| `medium` | m6i.large / D4s_v5 / e2-standard-4 | db.m7g.large / D2ds_v5 / 2 vCPU 7.5 GB | 1 / 2 GB |
| `large` | m6i.xlarge / D8s_v5 / e2-standard-8 | db.m7g.xlarge / D4ds_v5 / 4 vCPU 15 GB | 2 / 4 GB |

## Choosing an entry point

| Source | Use when | Providers you configure |
|---|---|---|
| `//modules/aws`, `//modules/azure`, `//modules/gcp` | **Recommended.** You deploy to one cloud per configuration. | Only that cloud's provider |
| root module (`cloud = "aws" \| "azure" \| "gcp"`) | The cloud is chosen at runtime (e.g. a CI matrix) by a team that has all three clouds | All of `aws`, `azurerm`, `google` |

All entry points take the same core inputs and return the same outputs, so moving to
another cloud means changing the `source`, the provider block and the cloud-specific inputs.

> Terraform configures every provider a module declares, even ones with no resources.
> That is why the root switch needs all three providers to be configured. The
> per-cloud modules don't have this limitation.

## Usage

### Plain Terraform

```hcl
provider "aws" {
  region = "us-east-1"
}

module "foundation" {
  source  = "terraform-okirihq/foundation/multicloud//modules/aws"
  version = "~> 0.1"

  name        = "acme"
  environment = "dev"
  region      = "us-east-1"
  tags        = { owner = "platform-team" }

  ssh_public_key = file("~/.ssh/id_rsa.pub")

  ingress_rules = [
    { name = "https", from_port = 443, source_cidrs = ["0.0.0.0/0"] },
    { name = "ssh", from_port = 22, source_cidrs = ["203.0.113.0/24"] },
  ]

  servers = {
    web = { subnet = "public-a", size = "medium", public_ip = true, user_data = file("cloud-init.yaml") }
    api = { size = "large", disk_size_gb = 100 } # private subnet, egress via NAT
  }
}
```

The same call on GCP:

```hcl
module "foundation" {
  source  = "terraform-okirihq/foundation/multicloud//modules/gcp"
  version = "~> 0.1"

  name        = "acme"
  environment = "dev"
  region      = "europe-west1"
  project_id  = "acme-dev-123"
}
```

### Full platform

Every service uses the same inputs on every cloud. See
[examples/platform](examples/platform) for a runnable version.

```hcl
module "platform" {
  source  = "terraform-okirihq/foundation/multicloud//modules/azure"   # or aws / gcp
  version = "~> 0.1"

  name   = "acme"
  region = "westeurope"

  kubernetes = { enabled = true, node_size = "medium", node_min = 2, node_max = 6 }

  databases = {
    app = { engine = "postgres", size = "medium", high_availability = true }
  }

  containers = {
    web = { image = "nginx:1.27", min_replicas = 2, max_replicas = 10 }
  }

  functions = {
    hello = { source_dir = "./functions/hello", runtime = "python3.12", public = true }
  }

  security   = { customer_managed_keys = true }
  monitoring = { alert_emails = ["ops@example.com"] }
}
```

### Terraform CLI workspaces

Leave out `environment`. The module then uses `terraform.workspace`, so each
workspace gets its own state and its own resource names (`acme-dev-*`, `acme-prod-*`):

```bash
terraform workspace new dev
terraform apply -var-file=env/dev.tfvars
```

See [examples/workspaces](examples/workspaces). It also includes a guard that
blocks applies to the `default` workspace.

### HCP Terraform / Terraform Enterprise

HCP workspace names (such as `foundation-dev`) are usually longer than the
environment name, so set `environment` as a workspace variable. See
[examples/hcp-terraform](examples/hcp-terraform).

### CI/CD

Set `TF_WORKSPACE` to select the workspace and `TF_VAR_environment` to pass the
environment name, then run `init`/`plan`/`apply`. Use OIDC for cloud credentials.
[examples/cicd/deploy.yml](examples/cicd/deploy.yml) is a full GitHub Actions
pipeline: plan on pull requests, apply on `main` with environment approvals.
Create each workspace once with `terraform workspace new <env>` before the pipeline's first run.

## Inputs

### Shared (all entry points)

| Name | Type | Default | Description |
|---|---|---|---|
| `name` | `string` | required | Workload name: 3-20 chars, lowercase letters, digits and `-`. |
| `environment` | `string` | `null` | `dev`, `prod`, and so on. When null, `terraform.workspace` is used (after sanitising). |
| `region` | `string` | required | AWS region, Azure location or GCP region. |
| `network_cidr` | `string` | `"10.0.0.0/16"` | IPv4 CIDR for the VPC or VNet. |
| `subnets` | `map(object({ cidr = string, public = optional(bool, false) }))` | `null` | When null, `public-a` (`.0`), `public-b` (`.1`), `private-a` (`.10`) and `private-b` (`.11`) `/24`s are derived from `network_cidr`. Two of each tier gives AWS the two availability zones that EKS, RDS and load balancers need. |
| `create_storage_bucket` | `bool` | `true` | Create the bucket or storage account. |
| `tags` | `map(string)` | `{}` | Merged over `managed-by`, `environment`, `workload` and `deployment` (`<name>-<environment>`). Converted to valid labels on GCP. |
| `enable_nat_gateway` | `bool` | `true` | Give private subnets outbound internet access through NAT with a static IP. |
| `ingress_rules` | `list(object({ name, protocol = "tcp", from_port, to_port = null, source_cidrs }))` | `[]` | Inbound rules for servers. `protocol` is `tcp` or `udp`. Traffic inside the network is always allowed. |
| `servers` | `map(object({ subnet = first private, size = "small", image = null, disk_size_gb = 30, public_ip = false, user_data = null }))` | `{}` | VMs keyed by name. `user_data` is cloud-init on every cloud. `image`: AMI ID on AWS, `publisher:offer:sku:version` on Azure, image path or family on GCP. |
| `admin_username` | `string` | `"cloudadmin"` | Admin user on servers. Reserved names like `admin` and `root` are rejected. |
| `ssh_public_key` | `string` | `null` | OpenSSH public key for `admin_username`. **Required for servers on Azure.** On AWS you can leave it unset and connect through SSM Session Manager. |
| `kubernetes` | `object({ enabled = false, version = null, subnets = private subnets, node_size = "medium", node_min = 1, node_max = 3, node_disk_gb = 50, public_endpoint = true, authorized_cidrs = ["0.0.0.0/0"], pod_cidr = "100.64.0.0/16", service_cidr = "172.20.0.0/16", node_pools = {} })` | `{}` | Managed Kubernetes cluster with an autoscaling system node pool. `pod_cidr` and `service_cidr` must not overlap `network_cidr`. |
| `kubernetes.node_pools` | `map(object({ size = "medium", min = 0, max = 3, spot = false, gpu = false, disk_gb = 100, labels = {}, taints = [] }))` | `{}` | Extra node pools that scale from zero. `spot` uses interruptible capacity. `gpu` uses NVIDIA GPU nodes: g5 on AWS, NCas T4 v3 on Azure, G2 with L4 on GCP, with drivers and the `nvidia.com/gpu` taint. Taints use `key=value:NoSchedule`. Keys: 1-12 lowercase letters or digits. |
| `databases` | `map(object({ engine = "postgres", version = 16 / 8.0, size = "small", storage_gb = 32, high_availability = false, backup_retention_days = 7 }))` | `{}` | PostgreSQL or MySQL, private networking only, with an admin password generated and stored in the cloud's secret store. |
| `containers` | `map(object({ image, port = 80, size = "small", min_replicas = 1, max_replicas = 3, public = true, env = {} }))` | `{}` | HTTP container services. `public = false` keeps them reachable only from inside the network. |
| `functions` | `map(object({ source_dir, runtime = "python3.12", entry_point = "handler", memory_mb = 512, timeout_seconds = 60, public = false, env = {} }))` | `{}` | Runtimes: `python3.11`, `python3.12`, `nodejs20`, `nodejs22`. AWS and GCP call `main.py` / `index.js` → `entry_point`; Azure uses its own programming model (`function_app.py`). |
| `security` | `object({ customer_managed_keys = true, flow_logs = true })` | `{}` | Customer-managed encryption keys (KMS / Cloud KMS) for storage, logs, alerts, databases and Kubernetes secrets, plus network flow logs (AWS and GCP). |
| `monitoring` | `object({ alert_emails = [], log_retention_days = 30, cpu_alert_threshold = 80 })` | `{}` | CPU, health and error alerts for every service, sent to these addresses. Retention: 30, 60, 90, 180 or 365. |
| `container_registry` | `object({ enabled = false, repositories = ["app"], immutable_tags = true, retention_count = 30 })` | `{}` | Private registry: ECR (one repository per name), ACR or Artifact Registry. Encrypted with the module key where supported. The module's Kubernetes nodes, containers and functions can pull from it. |
| `budget` | `object({ monthly_amount = null, currency = "USD", thresholds = [50, 80, 100] })` | `{}` | Monthly cost budget for this deployment, filtered by the `deployment` tag. Emails `monitoring.alert_emails` when actual spend crosses each threshold and when forecasted spend reaches 100%. |
| `deletion_protection` | `bool` | `true` | Blocks deletion of databases, clusters, load balancers and Cloud Run services. Set `false` for throwaway environments. |

### Cloud-specific

| Module | Name | Default | Description |
|---|---|---|---|
| aws | `availability_zones` | all AZs in the region | AZs that subnets are spread across, round-robin. |
| aws | `certificate_arn` | `null` | ACM certificate for public container load balancers. When set, they serve HTTPS (TLS 1.2+) and redirect HTTP to HTTPS. |
| aws | `enable_waf` | `true` | Protect public container load balancers with AWS WAF managed rules. |
| aws | `nat_per_az` | `false` | One NAT gateway per availability zone instead of one shared gateway. Private subnets keep internet access if a zone fails; costs one NAT gateway per AZ. |
| aws, gcp | `storage_force_destroy` | `false` | Allow destroying a bucket that still holds objects. |
| azure | `resource_group_name` | `null` | Existing resource group to use. When null, `rg-<name>-<env>` is created. |
| azure | `storage_replication_type` | `"LRS"` | `LRS`, `ZRS`, `GRS`, `RAGRS`, `GZRS` or `RAGZRS`. |
| gcp | `project_id` | required | GCP project. |
| gcp | `storage_class` | `"STANDARD"` | GCS storage class. |
| gcp | `billing_account` | `null` | Billing account ID. Required when `budget.monthly_amount` is set. |

The root module has the shared inputs plus `cloud`, `storage_force_destroy`, and the
objects `aws = { availability_zones, certificate_arn, enable_waf, nat_per_az }`, `azure = { resource_group_name, storage_replication_type }`
and `gcp = { project_id, storage_class, billing_account }`.

## Outputs

| Name | Description |
|---|---|
| `network_id` / `network_name` | VPC or VNet ID and name. |
| `subnet_ids` / `subnet_cidrs` | Map of subnet key to ID or CIDR. |
| `storage_bucket_name` | Bucket name (Azure: storage account name). Null when no bucket is created. |
| `storage_bucket_url` | `s3://`, `gs://` or `https://<account>.blob.core.windows.net/data`. |
| `servers` | Map of server key to `{ id, private_ip, public_ip }`. `public_ip` is null for private servers. |
| `nat_public_ip` / `nat_public_ips` | Static egress IP(s) of the NAT, for allowlisting. More than one with `aws.nat_per_az`. |
| `kubernetes` | `{ name, id, endpoint, version, kubeconfig_command }`, or null. Run `kubeconfig_command` to use `kubectl`. |
| `databases` | Map of key to `{ engine, endpoint, port, database, username, credentials_secret }`. The secret is an ARN, Key Vault secret ID or Secret Manager ID. |
| `containers` | Map of key to `{ url }`. `url` is null for private services. |
| `functions` | Map of key to `{ name, url }`. |
| `container_registry` | `{ url, repositories }`, or null. Push images as `<url>/<repository>:<tag>`. |
| `budget` | `{ id, amount, currency }`, or null when no budget is set. |
| `kms_key_id` | Customer-managed key (AWS and GCP). Null on Azure or when disabled. |
| `environment`, `name_prefix`, `region`, `tags` | The values the module resolved and applied. |
| `security_group_id` (aws) | Security group attached to servers. |
| `network_security_group_id` (azure) | NSG attached to every subnet. |
| `resource_group_name` (azure) / `azure_resource_group_name` (root) | The Azure resource group used. |
| `key_vault_id`, `log_analytics_workspace_id` (azure) | Key Vault for generated secrets and the central log workspace. |
| `alert_topic` (aws) | SNS topic that receives alerts. |
| `cloud` (root only) | The cloud that was selected. |

## Operational notes

- **Accessing servers.** On AWS, use SSM Session Manager (`aws ssm start-session`); no
  open port is needed. On Azure and GCP, use SSH. On GCP, if your project enforces
  OS Login, metadata SSH keys are ignored: grant `roles/compute.osAdminLogin` instead.
- **AMI updates.** AWS servers ignore AMI changes after creation, so a new Ubuntu
  release never replaces a running server. Recreate a server deliberately with
  `terraform apply -replace`.
- **NAT cost and availability.** By default each cloud gets a single NAT gateway.
  GCP Cloud NAT is regional. On AWS, set `aws.nat_per_az = true` for one NAT gateway
  per zone. Azure NAT gateways are not zone-redundant.
- **GPU and spot node pools.** GPU quotas are often zero by default; request quota
  first. GCP L4 GPUs are not available in every zone. Spot nodes can be reclaimed at
  any time, so use them for interruptible work.
- **GCP IAM.** The deploying identity needs permission to create service accounts and
  grant project IAM roles, because each server gets a log and metric writer service account.
- **Permissions to deploy.** On Azure, the identity running Terraform needs
  *Owner* (or *Contributor* + *User Access Administrator*): the module grants AKS
  network access and gives you Key Vault and cluster-admin roles. On GCP, enable the
  `container`, `sqladmin`, `servicenetworking`, `run`, `cloudfunctions`,
  `cloudbuild`, `artifactregistry`, `secretmanager`, `cloudkms` and `monitoring`
  APIs for the services you use.
- **Budgets.** On AWS, activate `deployment` as a cost allocation tag (Billing →
  Cost allocation tags) or the budget can't filter on it; tags take up to 24 hours to
  appear. On GCP, enable `billingbudgets.googleapis.com` and grant the deploying
  identity *Billing Account Costs Manager*; `budget.currency` must match the billing
  account. Azure budgets use the billing account's currency and also notify the
  resource group's Owners.
- **Alert emails.** AWS and Azure send a confirmation email to each address. Alerts
  only arrive after it's confirmed.
- **Azure security settings.** Azure data uses Microsoft-managed keys, and
  `security.customer_managed_keys` and `security.flow_logs` have no effect there yet.
- **Azure functions.** Flex Consumption apps are always reachable over HTTPS and are
  protected by function keys; `public = false` doesn't make them private.
- **GCP key rings are permanent.** Cloud KMS key rings can't be deleted. The module
  adds a random suffix to the key ring name, so destroying and recreating an
  environment works, but old (empty) key rings remain in the project.
- **Container HTTPS on AWS.** Set `certificate_arn` (an ACM certificate for your
  domain) to serve HTTPS and redirect HTTP. Without it, public containers are served
  over HTTP on port 80. Azure and GCP serve HTTPS by default.
- **Security scanning.** Trivy and Checkov scan every pull request. Findings that are
  deliberate design decisions are listed with their reasons in `.checkov.yaml` and
  `.trivyignore.yaml` (see [SECURITY.md](SECURITY.md)).

## Requirements

- Terraform `>= 1.9`
- Providers: `hashicorp/aws ~> 6`, `hashicorp/azurerm ~> 5`, `hashicorp/google ~> 8`, `hashicorp/random ~> 3`, `hashicorp/archive ~> 2`, `hashicorp/time` (Azure)

## Development

```bash
make fmt        # terraform fmt -recursive
make validate   # init + validate the root, every module and every example
make test       # terraform test (mocked providers, no credentials needed)
make lint       # tflint
```

The tests in [tests/](tests) cover each cloud module on its own, with only that cloud's
provider mocked. They also cover the root switch and the shared naming and validation
rules in `modules/context`.

## Publishing to the Terraform Registry

The module is published from
[terraform-okirihq/terraform-multicloud-foundation](https://github.com/terraform-okirihq/terraform-multicloud-foundation)
as `terraform-okirihq/foundation/multicloud`. The Registry requires the
`terraform-<provider>-<name>` repository naming.

1. Sign in to [registry.terraform.io](https://registry.terraform.io) with GitHub,
   choose **Publish → Module** and select the repository. For a private registry,
   publish it in HCP Terraform under **Registry → Publish → Module** instead.
2. Releases are automated. [release-please](.github/workflows/release.yml) keeps a
   release PR open; merging it creates the `vX.Y.Z` tag, which the Registry
   publishes automatically.
3. Repository hardening (branch protection, security features) is applied once with
   `./scripts/setup-github.sh terraform-okirihq/terraform-multicloud-foundation`.

## Contributing

Contributions are welcome. See [CONTRIBUTING.md](CONTRIBUTING.md) for the branching
model, the Conventional Commit rules and the local checks. Everyone taking part
agrees to the [Code of Conduct](CODE_OF_CONDUCT.md).

## Security

Please report vulnerabilities privately as described in [SECURITY.md](SECURITY.md).
Every pull request is scanned for secrets (gitleaks), malware (ClamAV) and
Terraform misconfigurations (Trivy, Checkov). Results appear in the repository's
Security tab.

## License

[MIT](LICENSE) © 2026 Gabriel Okiri
