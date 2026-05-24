# Production Environment Configuration
project_name = "my-ecs-project"
environment  = "prod"
aws_region   = "eu-central-1"

# Networking
vpc_cidr             = "10.1.0.0/16"
availability_zones   = ["eu-central-1a", "eu-central-1b", "eu-central-1c"]
public_subnet_cidrs  = ["10.1.1.0/24", "10.1.2.0/24", "10.1.3.0/24"]
private_subnet_cidrs = ["10.1.10.0/24", "10.1.11.0/24", "10.1.12.0/24"]

# ECS Configuration
container_image  = "public.ecr.aws/docker/library/nginx:1.31.1-alpine3.23"
container_port   = 80
desired_count    = 3  # Multiple tasks for production
task_cpu         = "512"
task_memory      = "1024"

# Tags
tags = {
  Environment = "prod"
  Team        = "devops"
  CostCenter  = "production"
}

# Environment Variables (optional)
environment_variables = [
  {
    name  = "ENVIRONMENT"
    value = "production"
  },
  {
    name  = "LOG_LEVEL"
    value = "info"
  }
]

# Secrets (optional - requires AWS Secrets Manager)
secrets = [
  # Example:
  # {
  #   name      = "DB_PASSWORD"
  #   valueFrom = "arn:aws:secretsmanager:eu-central-1:123456789:secret:db-password"
  # }
]
