module "context" {
  source = "../context"

  name           = var.name
  environment    = var.environment
  network_cidr   = var.network_cidr
  subnets        = var.subnets
  tags           = var.tags
  ingress_rules  = var.ingress_rules
  servers        = var.servers
  admin_username = var.admin_username
  ssh_public_key = var.ssh_public_key

  kubernetes          = var.kubernetes
  databases           = var.databases
  containers          = var.containers
  functions           = var.functions
  security            = var.security
  monitoring          = var.monitoring
  deletion_protection = var.deletion_protection
  budget              = var.budget
  container_registry  = var.container_registry
}

locals {
  name_prefix   = module.context.name_prefix
  subnets       = module.context.subnets
  tags          = module.context.tags
  ingress_rules = module.context.ingress_rules
  servers       = module.context.servers

  kubernetes          = module.context.kubernetes
  databases           = module.context.databases
  containers          = module.context.containers
  functions           = module.context.functions
  security            = module.context.security
  monitoring          = module.context.monitoring
  deletion_protection = module.context.deletion_protection
  budget              = module.context.budget
  container_registry  = module.context.container_registry

  private_subnet_keys = module.context.private_subnet_keys
  public_subnet_keys  = module.context.public_subnet_keys

  public_subnets  = { for k, s in local.subnets : k => s if s.public }
  private_subnets = { for k, s in local.subnets : k => s if !s.public }
}
