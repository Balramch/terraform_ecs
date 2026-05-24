# Development Environment Configuration
project_name = "my-ecs-project"
environment  = "dev"
aws_region   = "eu-central-1"

# Networking
vpc_cidr             = "10.0.0.0/16"
availability_zones   = ["eu-central-1a", "eu-central-1b"]
public_subnet_cidrs  = ["10.0.1.0/24", "10.0.2.0/24"]
private_subnet_cidrs = ["10.0.10.0/24", "10.0.11.0/24"]
single_nat_gateway   = true

# ECS Configuration
container_image  = "nginx:latest"  # Replace with your Docker image
container_port   = 80
desired_count    = 1  # Single task for development
task_cpu         = "256"
task_memory      = "512"

# Tags
tags = {
  Environment = "dev"
  Team        = "devops"
  CostCenter  = "engineering"
}

# Environment Variables (optional)
environment_variables = [
  {
    name  = "ENVIRONMENT"
    value = "development"
  }
]

# Secrets (optional - requires AWS Secrets Manager)
secrets = []
