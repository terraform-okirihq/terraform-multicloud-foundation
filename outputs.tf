locals {
  # Only one submodule exists, so each concat() yields a single element.
  selected = {
    network_id          = one(concat(module.aws[*].network_id, module.azure[*].network_id, module.gcp[*].network_id))
    network_name        = one(concat(module.aws[*].network_name, module.azure[*].network_name, module.gcp[*].network_name))
    subnet_ids          = one(concat(module.aws[*].subnet_ids, module.azure[*].subnet_ids, module.gcp[*].subnet_ids))
    subnet_cidrs        = one(concat(module.aws[*].subnet_cidrs, module.azure[*].subnet_cidrs, module.gcp[*].subnet_cidrs))
    storage_bucket_name = one(concat(module.aws[*].storage_bucket_name, module.azure[*].storage_bucket_name, module.gcp[*].storage_bucket_name))
    storage_bucket_url  = one(concat(module.aws[*].storage_bucket_url, module.azure[*].storage_bucket_url, module.gcp[*].storage_bucket_url))
    environment         = one(concat(module.aws[*].environment, module.azure[*].environment, module.gcp[*].environment))
    name_prefix         = one(concat(module.aws[*].name_prefix, module.azure[*].name_prefix, module.gcp[*].name_prefix))
    servers             = one(concat(module.aws[*].servers, module.azure[*].servers, module.gcp[*].servers))
    nat_public_ip       = one(concat(module.aws[*].nat_public_ip, module.azure[*].nat_public_ip, module.gcp[*].nat_public_ip))
    kubernetes          = one(concat(module.aws[*].kubernetes, module.azure[*].kubernetes, module.gcp[*].kubernetes))
    databases           = one(concat(module.aws[*].databases, module.azure[*].databases, module.gcp[*].databases))
    containers          = one(concat(module.aws[*].containers, module.azure[*].containers, module.gcp[*].containers))
    functions           = one(concat(module.aws[*].functions, module.azure[*].functions, module.gcp[*].functions))
    container_registry  = one(concat(module.aws[*].container_registry, module.azure[*].container_registry, module.gcp[*].container_registry))
    nat_public_ips      = one(concat(module.aws[*].nat_public_ips, module.azure[*].nat_public_ips, module.gcp[*].nat_public_ips))
    budget              = one(concat(module.aws[*].budget, module.azure[*].budget, module.gcp[*].budget))
    kms_key_id          = one(concat(module.aws[*].kms_key_id, module.azure[*].kms_key_id, module.gcp[*].kms_key_id))
    tags                = one(concat(module.aws[*].tags, module.azure[*].tags, module.gcp[*].tags))
  }
}

output "cloud" {
  description = "The cloud this module deployed to."
  value       = var.cloud
}

output "environment" {
  description = "Resolved environment name (var.environment or the Terraform workspace)."
  value       = local.selected.environment
}

output "name_prefix" {
  description = "Prefix applied to all resource names (<name>-<environment>)."
  value       = local.selected.name_prefix
}

output "region" {
  description = "Region / location the resources were deployed to."
  value       = var.region
}

output "network_id" {
  description = "ID of the VPC (AWS/GCP) or VNet (Azure)."
  value       = local.selected.network_id
}

output "network_name" {
  description = "Name of the VPC / VNet."
  value       = local.selected.network_name
}

output "subnet_ids" {
  description = "Map of subnet key => subnet ID."
  value       = local.selected.subnet_ids
}

output "subnet_cidrs" {
  description = "Map of subnet key => CIDR block."
  value       = local.selected.subnet_cidrs
}

output "storage_bucket_name" {
  description = "Bucket name (S3 / GCS) or storage account name (Azure). Null when create_storage_bucket = false."
  value       = local.selected.storage_bucket_name
}

output "storage_bucket_url" {
  description = "s3://, gs:// or https:// blob container URL of the bucket. Null when create_storage_bucket = false."
  value       = local.selected.storage_bucket_url
}

output "servers" {
  description = "Map of server key => { id, private_ip, public_ip }."
  value       = local.selected.servers
}

output "nat_public_ip" {
  description = "Static egress IP of the NAT gateway (null when NAT is disabled)."
  value       = local.selected.nat_public_ip
}

output "kubernetes" {
  description = "Kubernetes cluster: { name, id, endpoint, version, kubeconfig_command } (null when disabled)."
  value       = local.selected.kubernetes
}

output "databases" {
  description = "Map of database key => { engine, endpoint, port, database, username, credentials_secret }."
  value       = local.selected.databases
}

output "containers" {
  description = "Map of container key => { url } (null url for private services)."
  value       = local.selected.containers
}

output "functions" {
  description = "Map of function key => { name, url }."
  value       = local.selected.functions
}

output "container_registry" {
  description = "Registry: { url, repositories } (null when disabled)."
  value       = local.selected.container_registry
}

output "nat_public_ips" {
  description = "Static egress IPs of all NAT gateways."
  value       = local.selected.nat_public_ips
}

output "budget" {
  description = "Monthly budget: { id, amount, currency } (null when not set)."
  value       = local.selected.budget
}

output "kms_key_id" {
  description = "Customer-managed key ID (AWS KMS / Cloud KMS; null on Azure or when disabled)."
  value       = local.selected.kms_key_id
}

output "tags" {
  description = "Effective tags applied to resources."
  value       = local.selected.tags
}

output "azure_resource_group_name" {
  description = "Azure only: resource group holding the resources. Null on other clouds."
  value       = one(module.azure[*].resource_group_name)
}
