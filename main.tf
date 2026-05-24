# VPC Module
module "vpc" {
  source = "./modules/vpc"

  project_name           = var.project_name
  environment            = var.environment
  vpc_cidr               = var.vpc_cidr
  availability_zones     = var.availability_zones
  public_subnet_cidrs    = var.public_subnet_cidrs
  private_subnet_cidrs   = var.private_subnet_cidrs
  single_nat_gateway     = var.single_nat_gateway
  tags                   = var.tags
}

# Security Groups Module
module "security_groups" {
  source = "./modules/security_groups"

  project_name          = var.project_name
  environment           = var.environment
  vpc_id                = module.vpc.vpc_id
  alb_ingress_port      = 80
  container_port        = var.container_port
  tags                  = var.tags
}

# IAM Module
module "iam" {
  source = "./modules/iam"

  project_name = var.project_name
  environment  = var.environment
  tags         = var.tags
}

# ALB Module
module "alb" {
  source = "./modules/alb"

  project_name          = var.project_name
  environment           = var.environment
  vpc_id                = module.vpc.vpc_id
  public_subnet_ids     = module.vpc.public_subnet_ids
  alb_security_group_id = module.security_groups.alb_security_group_id
  container_port        = var.container_port
  tags                  = var.tags
}

# ECS Cluster Module
module "ecs_cluster" {
  source = "./modules/ecs_cluster"

  project_name = var.project_name
  environment  = var.environment
  tags         = var.tags
}

# ECS Service Module
module "ecs_service" {
  source = "./modules/ecs_service"

  project_name                = var.project_name
  environment                 = var.environment
  cluster_name                = module.ecs_cluster.cluster_name
  container_image             = var.container_image
  container_port              = var.container_port
  desired_count               = var.desired_count
  task_cpu                    = var.task_cpu
  task_memory                 = var.task_memory
  ecs_task_execution_role_arn = module.iam.ecs_task_execution_role_arn
  ecs_task_role_arn           = module.iam.ecs_task_role_arn
  private_subnet_ids          = module.vpc.private_subnet_ids
  security_group_ids          = [module.security_groups.ecs_tasks_security_group_id]
  target_group_arn            = module.alb.target_group_arn
  log_group_name              = module.ecs_cluster.log_group_name
  environment_variables       = var.environment_variables
  secrets                     = var.secrets
  tags                        = var.tags
}
