# ECR: one repository per name in container_registry.repositories, pushed as
#   <account>.dkr.ecr.<region>.amazonaws.com/<name_prefix>/<repository>:<tag>
# ECS task execution and EKS node roles already allow pulling from ECR.

locals {
  registry_enabled = local.container_registry.enabled
  ecr_repositories = local.registry_enabled ? toset(local.container_registry.repositories) : toset([])
}

resource "aws_ecr_repository" "this" {
  #checkov:skip=CKV_AWS_51:Immutable by default; container_registry.immutable_tags = false is an explicit opt-out
  for_each = local.ecr_repositories

  region               = var.region
  name                 = "${local.name_prefix}/${each.key}"
  image_tag_mutability = local.container_registry.immutable_tags ? "IMMUTABLE" : "MUTABLE"
  force_delete         = !local.deletion_protection
  tags                 = local.tags

  image_scanning_configuration {
    scan_on_push = true
  }

  encryption_configuration {
    encryption_type = local.kms_key_arn != null ? "KMS" : "AES256"
    kms_key         = local.kms_key_arn
  }
}

resource "aws_ecr_lifecycle_policy" "this" {
  for_each = local.ecr_repositories

  region     = var.region
  repository = aws_ecr_repository.this[each.key].name
  policy = jsonencode({
    rules = [
      {
        rulePriority = 1
        description  = "Expire untagged images after 7 days"
        selection    = { tagStatus = "untagged", countType = "sinceImagePushed", countUnit = "days", countNumber = 7 }
        action       = { type = "expire" }
      },
      {
        rulePriority = 2
        description  = "Keep the ${local.container_registry.retention_count} most recent images"
        selection    = { tagStatus = "any", countType = "imageCountMoreThan", countNumber = local.container_registry.retention_count }
        action       = { type = "expire" }
      },
    ]
  })
}
