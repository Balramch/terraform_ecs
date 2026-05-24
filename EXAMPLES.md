# Examples & Customization Guide

This document provides real-world examples of how to customize the ECS Terraform project for different scenarios.

## Example 1: Deploy a Node.js Application

### 1. Update terraform.tfvars (dev/terraform.tfvars)

```hcl
project_name = "nodejs-app"
environment  = "dev"
aws_region   = "us-east-1"

# Networking (as default)
vpc_cidr             = "10.0.0.0/16"
availability_zones   = ["us-east-1a", "us-east-1b"]
public_subnet_cidrs  = ["10.0.1.0/24", "10.0.2.0/24"]
private_subnet_cidrs = ["10.0.10.0/24", "10.0.11.0/24"]

# Node.js specific
container_image  = "node:18-alpine"  # Or your custom Node.js image
container_port   = 3000              # Node.js default port
desired_count    = 2
task_cpu         = "256"
task_memory      = "512"

# Environment variables for Node.js
environment_variables = [
  {
    name  = "NODE_ENV"
    value = "development"
  },
  {
    name  = "PORT"
    value = "3000"
  },
  {
    name  = "LOG_LEVEL"
    value = "debug"
  }
]

tags = {
  Environment = "dev"
  Technology  = "nodejs"
  Team        = "backend"
}
```

### 2. Update ALB health check (modules/alb/variables.tf or override in main.tf)

For Node.js apps, you might have a health endpoint:

```hcl
health_check_path = "/health"  # Instead of default "/"
```

### 3. Build and Push Docker Image

```bash
# Create Dockerfile
cat > Dockerfile << 'EOF'
FROM node:18-alpine
WORKDIR /app
COPY package*.json ./
RUN npm ci --only=production
COPY . .
EXPOSE 3000
CMD ["node", "index.js"]
EOF

# Build image
docker build -t nodejs-app:latest .

# Push to ECR
aws ecr get-login-password --region us-east-1 | \
  docker login --username AWS --password-stdin 123456789.dkr.ecr.us-east-1.amazonaws.com

docker tag nodejs-app:latest 123456789.dkr.ecr.us-east-1.amazonaws.com/nodejs-app:latest
docker push 123456789.dkr.ecr.us-east-1.amazonaws.com/nodejs-app:latest

# Update container_image in terraform.tfvars
# container_image = "123456789.dkr.ecr.us-east-1.amazonaws.com/nodejs-app:latest"
```

### 4. Deploy

```bash
terraform plan -var-file=environments/dev/terraform.tfvars
terraform apply -var-file=environments/dev/terraform.tfvars
```

### 5. Test

```bash
ALB_DNS=$(terraform output -raw alb_dns_name)
curl http://$ALB_DNS/health
```

---

## Example 2: Deploy with Database Connection

### 1. Create RDS Security Group

Add to `modules/security_groups/main.tf`:

```hcl
resource "aws_security_group" "rds" {
  name        = "${var.project_name}-${var.environment}-rds-sg"
  description = "Security group for RDS"
  vpc_id      = var.vpc_id

  tags = merge(var.tags, {
    Name = "${var.project_name}-${var.environment}-rds-sg"
  })
}

resource "aws_vpc_security_group_ingress_rule" "rds_from_ecs" {
  security_group_id = aws_security_group.rds.id
  
  from_port                    = 5432
  to_port                      = 5432
  ip_protocol                  = "tcp"
  referenced_security_group_id = aws_security_group.ecs_tasks.id
  
  description = "PostgreSQL from ECS"
}
```

Add output:
```hcl
output "rds_security_group_id" {
  value = aws_security_group.rds.id
}
```

### 2. Create RDS Module (modules/rds/main.tf)

```hcl
resource "aws_db_subnet_group" "main" {
  name       = "${var.project_name}-${var.environment}-db-subnet"
  subnet_ids = var.private_subnet_ids

  tags = merge(var.tags, {
    Name = "${var.project_name}-${var.environment}-db-subnet"
  })
}

resource "aws_db_instance" "main" {
  identifier            = "${var.project_name}-${var.environment}-db"
  engine                = "postgres"
  engine_version        = "14.7"
  instance_class        = "db.t3.micro"
  allocated_storage     = 20
  storage_type          = "gp3"
  db_name               = "appdb"
  username              = "postgres"
  password              = random_password.db_password.result
  skip_final_snapshot   = true
  db_subnet_group_name  = aws_db_subnet_group.main.name
  vpc_security_group_ids = [var.rds_security_group_id]

  tags = merge(var.tags, {
    Name = "${var.project_name}-${var.environment}-db"
  })
}

resource "random_password" "db_password" {
  length  = 16
  special = true
}

resource "aws_secretsmanager_secret" "db_password" {
  name = "${var.project_name}-${var.environment}-db-password"
}

resource "aws_secretsmanager_secret_version" "db_password" {
  secret_id       = aws_secretsmanager_secret.db_password.id
  secret_string   = random_password.db_password.result
}
```

### 3. Update main.tf

```hcl
module "rds" {
  source = "./modules/rds"

  project_name           = var.project_name
  environment            = var.environment
  private_subnet_ids     = module.vpc.private_subnet_ids
  rds_security_group_id  = module.security_groups.rds_security_group_id
  tags                   = var.tags
}
```

### 4. Update ECS Service with Database Connection

In `modules/ecs_service/main.tf`, add environment variables:

```hcl
environment = var.environment_variables + [
  {
    name  = "DB_HOST"
    value = var.db_host
  },
  {
    name  = "DB_PORT"
    value = "5432"
  },
  {
    name  = "DB_NAME"
    value = "appdb"
  }
]
```

### 5. Update terraform.tfvars

```hcl
environment_variables = [
  {
    name  = "DB_USER"
    value = "postgres"
  }
]

secrets = [
  {
    name      = "DB_PASSWORD"
    valueFrom = "arn:aws:secretsmanager:us-east-1:123456789:secret:myapp-dev-db-password"
  }
]
```

### 6. Deploy

```bash
terraform apply -var-file=environments/dev/terraform.tfvars
```

---

## Example 3: Multi-Environment Deployment (Dev + Prod)

### 1. Dev Environment (environments/dev/terraform.tfvars)

```hcl
project_name = "myapp"
environment  = "dev"
aws_region   = "us-east-1"

vpc_cidr             = "10.0.0.0/16"
availability_zones   = ["us-east-1a", "us-east-1b"]
public_subnet_cidrs  = ["10.0.1.0/24", "10.0.2.0/24"]
private_subnet_cidrs = ["10.0.10.0/24", "10.0.11.0/24"]

container_image  = "nginx:latest"
container_port   = 8080
desired_count    = 1        # Single task for dev
task_cpu         = "256"    # Smaller
task_memory      = "512"

environment_variables = [
  { name = "ENV", value = "development" }
]

tags = {
  Environment = "dev"
  CostCenter  = "engineering"
}
```

### 2. Prod Environment (environments/prod/terraform.tfvars)

```hcl
project_name = "myapp"
environment  = "prod"
aws_region   = "us-east-1"

vpc_cidr             = "10.1.0.0/16"
availability_zones   = ["us-east-1a", "us-east-1b", "us-east-1c"]
public_subnet_cidrs  = ["10.1.1.0/24", "10.1.2.0/24", "10.1.3.0/24"]
private_subnet_cidrs = ["10.1.10.0/24", "10.1.11.0/24", "10.1.12.0/24"]

container_image  = "123456789.dkr.ecr.us-east-1.amazonaws.com/myapp:v1.2.3"
container_port   = 8080
desired_count    = 3        # Multiple tasks for prod
task_cpu         = "512"    # Larger
task_memory      = "1024"

environment_variables = [
  { name = "ENV", value = "production" },
  { name = "LOG_LEVEL", value = "info" }
]

secrets = [
  {
    name      = "DB_PASSWORD"
    valueFrom = "arn:aws:secretsmanager:us-east-1:123456789:secret:prod-db-password"
  },
  {
    name      = "API_KEY"
    valueFrom = "arn:aws:secretsmanager:us-east-1:123456789:secret:prod-api-key"
  }
]

tags = {
  Environment = "prod"
  CostCenter  = "operations"
  Compliance  = "pci-dss"
}
```

### 3. Deploy Both

```bash
# Deploy to dev
terraform workspace new dev
terraform workspace select dev
terraform init
terraform apply -var-file=environments/dev/terraform.tfvars

# Deploy to prod
terraform workspace new prod
terraform workspace select prod
terraform apply -var-file=environments/prod/terraform.tfvars

# List workspaces
terraform workspace list
```

---

## Example 4: Add Secrets Manager Integration

### 1. Create Secrets in AWS

```bash
# Create database password secret
aws secretsmanager create-secret \
  --name myapp-dev-db-password \
  --secret-string "MySecurePassword123!"

# Create API key secret
aws secretsmanager create-secret \
  --name myapp-dev-api-key \
  --secret-string "sk_live_1234567890abcdef"
```

### 2. Update terraform.tfvars

```hcl
secrets = [
  {
    name      = "DB_PASSWORD"
    valueFrom = "arn:aws:secretsmanager:us-east-1:123456789:secret:myapp-dev-db-password:password::"
  },
  {
    name      = "API_KEY"
    valueFrom = "arn:aws:secretsmanager:us-east-1:123456789:secret:myapp-dev-api-key:password::"
  }
]
```

### 3. Update IAM Role (modules/iam/main.tf)

Add to `ecs_task_role_policy`:

```hcl
{
  Effect = "Allow"
  Action = [
    "secretsmanager:GetSecretValue"
  ]
  Resource = "arn:aws:secretsmanager:us-east-1:123456789:secret:myapp-dev-*"
}
```

### 4. Deploy

```bash
terraform apply -var-file=environments/dev/terraform.tfvars
```

### 5. In Application Code

Access via environment variables:

```python
# Python example
import os
db_password = os.getenv('DB_PASSWORD')
api_key = os.getenv('API_KEY')
```

---

## Example 5: Enable HTTPS with ACM Certificate

### 1. Request ACM Certificate

```bash
aws acm request-certificate \
  --domain-name myapp.example.com \
  --validation-method DNS
```

Note the certificate ARN.

### 2. Validate Certificate

Follow DNS validation instructions from AWS Console.

### 3. Update ALB Module (modules/alb/main.tf)

```hcl
# HTTPS listener
resource "aws_lb_listener" "https" {
  load_balancer_arn = aws_lb.main.arn
  port              = "443"
  protocol          = "HTTPS"
  ssl_policy        = "ELBSecurityPolicy-TLS-1-2-2017-01"
  certificate_arn   = var.certificate_arn

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.main.arn
  }
}

# HTTP redirect to HTTPS
resource "aws_lb_listener" "http_redirect" {
  load_balancer_arn = aws_lb.main.arn
  port              = "80"
  protocol          = "HTTP"

  default_action {
    type = "redirect"
    redirect {
      port        = "443"
      protocol    = "HTTPS"
      status_code = "HTTP_301"
    }
  }
}
```

Add to variables.tf:
```hcl
variable "certificate_arn" {
  type = string
}
```

### 4. Update terraform.tfvars

```hcl
certificate_arn = "arn:aws:acm:us-east-1:123456789:certificate/12345678-1234-1234-1234-123456789012"
```

### 5. Deploy

```bash
terraform apply -var-file=environments/dev/terraform.tfvars
```

---

## Example 6: Custom IAM Permissions for Application

### 1. Application Needs S3 Access

Update `modules/iam/main.tf`:

```hcl
resource "aws_iam_role_policy" "ecs_task_s3_access" {
  name = "${var.project_name}-${var.environment}-ecs-task-s3"
  role = aws_iam_role.ecs_task_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "s3:GetObject",
          "s3:PutObject",
          "s3:DeleteObject"
        ]
        Resource = "arn:aws:s3:::my-app-bucket/*"
      },
      {
        Effect = "Allow"
        Action = [
          "s3:ListBucket"
        ]
        Resource = "arn:aws:s3:::my-app-bucket"
      }
    ]
  })
}
```

### 2. Application Needs DynamoDB Access

```hcl
resource "aws_iam_role_policy" "ecs_task_dynamodb_access" {
  name = "${var.project_name}-${var.environment}-ecs-task-dynamodb"
  role = aws_iam_role.ecs_task_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "dynamodb:GetItem",
          "dynamodb:Query",
          "dynamodb:Scan",
          "dynamodb:PutItem",
          "dynamodb:UpdateItem"
        ]
        Resource = "arn:aws:dynamodb:*:*:table/my-table"
      }
    ]
  })
}
```

### 3. Deploy

```bash
terraform apply -var-file=environments/dev/terraform.tfvars
```

---

## Example 7: Container Auto-Scaling Configuration

### Modify modules/ecs_service/main.tf

```hcl
# More aggressive scaling for peak load
resource "aws_appautoscaling_policy" "ecs_policy_up" {
  name               = "${var.project_name}-${var.environment}-${var.service_name}-scale-up"
  policy_type        = "TargetTrackingScaling"
  resource_id        = aws_appautoscaling_target.ecs_target.resource_id
  scalable_dimension = aws_appautoscaling_target.ecs_target.scalable_dimension
  service_namespace  = aws_appautoscaling_target.ecs_target.service_namespace

  target_tracking_scaling_policy_configuration {
    predefined_metric_specification {
      predefined_metric_type = "ECSServiceAverageCPUUtilization"
    }
    target_value       = 50.0  # More aggressive (default 70)
    scale_in_cooldown  = 300   # 5 minutes
    scale_out_cooldown = 60    # 1 minute
  }
}
```

---

## Example 8: Application Load Balancer with Multiple Services

Create multiple ECS services behind same ALB:

```hcl
# In main.tf, add:

# API Service
module "ecs_service_api" {
  source = "./modules/ecs_service"

  project_name                = var.project_name
  environment                 = var.environment
  cluster_name                = module.ecs_cluster.cluster_name
  service_name                = "api"
  container_name              = "api-app"
  container_image             = var.api_container_image
  container_port              = 5000
  # ... other settings
  target_group_arn            = module.alb.target_group_api_arn
  tags                        = var.tags
}

# Web Service
module "ecs_service_web" {
  source = "./modules/ecs_service"

  project_name                = var.project_name
  environment                 = var.environment
  cluster_name                = module.ecs_cluster.cluster_name
  service_name                = "web"
  container_name              = "web-app"
  container_image             = var.web_container_image
  container_port              = 3000
  # ... other settings
  target_group_arn            = module.alb.target_group_web_arn
  tags                        = var.tags
}
```

---

## Troubleshooting Common Issues

### Task keeps restarting

Check logs:
```bash
aws logs tail /ecs/myapp-dev --follow
```

Common causes:
- Application crash
- Port not exposed
- Missing environment variables
- Permission denied

### Health checks failing

```bash
# Check target health
aws elbv2 describe-target-health \
  --target-group-arn $(terraform output -raw target_group_arn)

# Check security group rules
aws ec2 describe-security-groups \
  --group-ids $(terraform output -raw ecs_sg_id)
```

### Can't pull Docker image

```bash
# Verify image exists
aws ecr describe-images --repository-name myapp

# Check IAM permissions
aws iam get-role-policy \
  --role-name myapp-dev-ecs-task-execution-role \
  --policy-name AmazonECSTaskExecutionRolePolicy
```

---

**End of Examples & Customization Guide**
