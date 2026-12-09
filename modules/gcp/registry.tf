# Artifact Registry (Docker). Push images as <url>/<repository>:<tag>.
# GKE nodes can already read Artifact Registry; Cloud Run and functions get
# reader access on this repository.

locals {
  registry_enabled = local.container_registry.enabled
}

resource "google_kms_crypto_key_iam_member" "artifact_registry" {
  count = local.registry_enabled && local.security.customer_managed_keys ? 1 : 0

  crypto_key_id = google_kms_crypto_key.this[0].id
  role          = "roles/cloudkms.cryptoKeyEncrypterDecrypter"
  member        = "serviceAccount:service-${data.google_project.this.number}@gcp-sa-artifactregistry.iam.gserviceaccount.com"
}

resource "google_artifact_registry_repository" "this" {
  count = local.registry_enabled ? 1 : 0

  project       = var.project_id
  location      = var.region
  repository_id = local.name_prefix
  format        = "DOCKER"
  description   = "Container images for ${local.name_prefix}"
  kms_key_name  = local.kms_key_id
  labels        = local.labels

  docker_config {
    immutable_tags = local.container_registry.immutable_tags
  }

  cleanup_policy_dry_run = false

  cleanup_policies {
    id     = "delete-untagged"
    action = "DELETE"
    condition {
      tag_state  = "UNTAGGED"
      older_than = "604800s" # 7 days
    }
  }

  cleanup_policies {
    id     = "keep-recent"
    action = "KEEP"
    most_recent_versions {
      keep_count = local.container_registry.retention_count
    }
  }

  depends_on = [google_kms_crypto_key_iam_member.artifact_registry]
}

resource "google_artifact_registry_repository_iam_member" "workloads" {
  count = local.registry_enabled && length(google_service_account.workloads) > 0 ? 1 : 0

  project    = var.project_id
  location   = var.region
  repository = google_artifact_registry_repository.this[0].name
  role       = "roles/artifactregistry.reader"
  member     = "serviceAccount:${google_service_account.workloads[0].email}"
}
