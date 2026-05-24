# Module Documentation

This document provides in-depth information about each module in the ECS Terraform project.

## Module: VPC

**Location**: `modules/vpc/`

### Purpose
Creates a complete VPC infrastructure with public and private subnets across multiple availability zones, Internet Gateway for public access, and NAT Gateways for private subnet outbound traffic.

### Resources Created
1. **aws_vpc**: VPC container (10.0.0.0/16 by default)
2. **aws_subnet (public)**: 2 public subnets for ALB
3. **aws_subnet (private)**: 2 private subnets for ECS tasks
4. **aws_internet_gateway**: Internet access for public subnets
5. **aws_nat_gateway**: Outbound internet for private subnets
6. **aws_eip**: Elastic IPs for NAT Gateways
7. **aws_route_table**: Route tables for public and private subnets
8. **aws_route_table_association**: Associates subnets with route tables

### Inputs

| Variable | Type | Default | Description |
|----------|------|---------|-------------|
| project_name | string | - | Project name prefix |
| environment | string | - | Environment (dev/prod) |
| vpc_cidr | string | 10.0.0.0/16 | VPC CIDR block |
| availability_zones | list(string) | [us-east-1a, us-east-1b] | AZs for subnets |
| public_subnet_cidrs | list(string) | [10.0.1.0/24, 10.0.2.0/24] | Public subnet CIDRs |
| private_subnet_cidrs | list(string) | [10.0.10.0/24, 10.0.11.0/24] | Private subnet CIDRs |
| tags | map(string) | {} | Common tags |

### Outputs

```
vpc_id                    # VPC identifier
vpc_cidr                  # VPC CIDR block
public_subnet_ids         # List of public subnet IDs
private_subnet_ids        # List of private subnet IDs
nat_gateway_ids          # List of NAT Gateway IDs
internet_gateway_id      # Internet Gateway ID
```

### Architecture

```
Internet → IGW → Public Route Table → Public Subnets (2x)
                                           ↓
                                        ALB
                                           ↓
                                  NAT Gateway (2x)
                                           ↓
                                  Private Route Tables (2x)
                                           ↓
                                  Private Subnets (2x)
                                           ↓
                                      ECS Tasks
```

### Customization

**Add more availability zones:**
```hcl
availability_zones   = ["us-east-1a", "us-east-1b", "us-east-1c"]
public_subnet_cidrs  = ["10.0.1.0/24", "10.0.2.0/24", "10.0.3.0/24"]
private_subnet_cidrs = ["10.0.10.0/24", "10.0.11.0/24", "10.0.12.0/24"]
```

**Change VPC CIDR:**
```hcl
vpc_cidr = "10.100.0.0/16"
```

---

## Module: Security Groups

**Location**: `modules/security_groups/`

### Purpose
Creates and configures security groups for ALB and ECS tasks with appropriate ingress/egress rules.

### Resources Created
1. **aws_security_group**: ALB security group
2. **aws_security_group**: ECS tasks security group
3. **aws_vpc_security_group_ingress_rule** (multiple): Ingress rules
4. **aws_vpc_security_group_egress_rule** (multiple): Egress rules

### Rules

**ALB Security Group:**
- Inbound: Port 80/443 from 0.0.0.0/0 (Internet)
- Outbound: All traffic to 0.0.0.0/0

**ECS Tasks Security Group:**
- Inbound: Container port (8080) from ALB security group
- Inbound: Container port (8080) from self (task-to-task)
- Outbound: All traffic to 0.0.0.0/0

### Inputs

| Variable | Type | Default | Description |
|----------|------|---------|-------------|
| project_name | string | - | Project name |
| environment | string | - | Environment |
| vpc_id | string | - | VPC ID (from vpc module) |
| alb_ingress_port | number | 80 | ALB listening port |
| container_port | number | 8080 | Container application port |
| tags | map(string) | {} | Common tags |

### Outputs

```
alb_security_group_id        # ALB security group ID
ecs_tasks_security_group_id  # ECS tasks security group ID
```

### Customization

**Allow HTTPS on ALB:**
```hcl
alb_ingress_port = 443
```

**Change container port:**
```hcl
container_port = 3000
```

**Add database security group rule:**
In `main.tf`, add:
```hcl
resource "aws_vpc_security_group_ingress_rule" "ecs_from_rds" {
  security_group_id = aws_security_group.ecs_tasks.id
  
  from_port                    = 5432
  to_port                      = 5432
  ip_protocol                  = "tcp"
  referenced_security_group_id = aws_security_group.rds.id
  
  description = "Allow PostgreSQL from RDS"
}
```

---

## Module: IAM

**Location**: `modules/iam/`

### Purpose
Creates IAM roles and policies required for ECS tasks and EC2 instances (if using EC2 launch type).

### Resources Created
1. **aws_iam_role**: Task execution role
2. **aws_iam_role**: Task role
3. **aws_iam_role**: EC2 instance role (for compatibility)
4. **aws_iam_instance_profile**: Instance profile
5. **aws_iam_role_policy**: Custom policies
6. **aws_iam_role_policy_attachment**: Managed policies

### Roles Explained

**Task Execution Role**
- Used by ECS agent to:
  - Pull Docker images from ECR
  - Push logs to CloudWatch
  - Pull secrets from Secrets Manager
- Attached policy: `AmazonECSTaskExecutionRolePolicy`

**Task Role**
- Used by application container to:
  - Access AWS services
  - Write to CloudWatch Logs
  - Access ECR
- Custom policy allows: Logs + ECR access

**EC2 Instance Role**
- For EC2-based ECS clusters (not used in Fargate)
- Allows EC2 instance to register with ECS cluster

### Inputs

| Variable | Type | Default | Description |
|----------|------|---------|-------------|
| project_name | string | - | Project name |
| environment | string | - | Environment |
| tags | map(string) | {} | Common tags |

### Outputs

```
ecs_task_execution_role_arn    # Task execution role ARN
ecs_task_role_arn              # Task role ARN
ecs_instance_profile_arn       # Instance profile ARN
ecs_instance_profile_name      # Instance profile name
```

### Customization

**Add S3 access to task role:**

In `main.tf`, modify `ecs_task_role_policy`:
```hcl
{
  Effect = "Allow"
  Action = [
    "s3:GetObject",
    "s3:PutObject"
  ]
  Resource = "arn:aws:s3:::my-bucket/*"
}
```

**Add DynamoDB access:**
```hcl
{
  Effect = "Allow"
  Action = [
    "dynamodb:GetItem",
    "dynamodb:Query",
    "dynamodb:Scan"
  ]
  Resource = "arn:aws:dynamodb:*:*:table/my-table"
}
```

---

## Module: ALB

**Location**: `modules/alb/`

### Purpose
Creates Application Load Balancer that distributes traffic to ECS tasks with health checks.

### Resources Created
1. **aws_lb**: Application Load Balancer (HTTP)
2. **aws_lb_target_group**: Routes traffic to ECS tasks
3. **aws_lb_listener**: Listens on port 80

### Health Check Configuration

| Setting | Default | Purpose |
|---------|---------|---------|
| Path | / | Endpoint for health checks |
| Protocol | HTTP | Check protocol |
| Port | 8080 | Target port |
| Interval | 30s | Check frequency |
| Healthy Threshold | 2 | Successes for healthy |
| Unhealthy Threshold | 2 | Failures for unhealthy |
| Timeout | 5s | Response timeout |

### Inputs

| Variable | Type | Default | Description |
|----------|------|---------|-------------|
| project_name | string | - | Project name |
| environment | string | - | Environment |
| vpc_id | string | - | VPC ID |
| public_subnet_ids | list(string) | - | Public subnet IDs |
| alb_security_group_id | string | - | ALB security group |
| container_port | number | 8080 | Container port |
| health_check_path | string | / | Health check path |
| health_check_healthy_threshold | number | 2 | Healthy threshold |
| health_check_unhealthy_threshold | number | 2 | Unhealthy threshold |
| health_check_timeout | number | 5 | Timeout seconds |
| health_check_interval | number | 30 | Interval seconds |
| tags | map(string) | {} | Common tags |

### Outputs

```
alb_dns_name       # DNS name to access application
alb_arn            # ALB ARN
target_group_arn   # Target group ARN
target_group_name  # Target group name
```

### Customization

**Change health check path (e.g., for API):**
```hcl
health_check_path = "/health"
```

**Add HTTPS listener:**
In `main.tf`, add:
```hcl
resource "aws_lb_listener" "https" {
  load_balancer_arn = aws_lb.main.arn
  port              = "443"
  protocol          = "HTTPS"
  ssl_policy        = "ELBSecurityPolicy-TLS-1-2-2017-01"
  certificate_arn   = "arn:aws:acm:..."

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.main.arn
  }
}
```

**Add HTTP to HTTPS redirect:**
```hcl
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

---

## Module: ECS Cluster

**Location**: `modules/ecs_cluster/`

### Purpose
Creates ECS cluster and CloudWatch log group for container logs. Enables Container Insights for monitoring.

### Resources Created
1. **aws_ecs_cluster**: Container orchestration cluster
2. **aws_ecs_cluster_capacity_providers**: Fargate capacity
3. **aws_cloudwatch_log_group**: Log aggregation

### Cluster Settings

- **Container Insights**: Enabled for enhanced monitoring
- **Capacity Providers**: FARGATE, FARGATE_SPOT
- **Default Strategy**: FARGATE (100% weight)

### Log Group Settings

- **Name**: `/ecs/{project}-{environment}`
- **Retention**: 7 days
- **Logs from**: All ECS tasks

### Inputs

| Variable | Type | Default | Description |
|----------|------|---------|-------------|
| project_name | string | - | Project name |
| environment | string | - | Environment |
| cluster_capacity_providers | list(string) | [FARGATE, FARGATE_SPOT] | Capacity providers |
| tags | map(string) | {} | Common tags |

### Outputs

```
cluster_id         # Cluster ID
cluster_name       # Cluster name
cluster_arn        # Cluster ARN
log_group_name     # CloudWatch log group name
```

### Customization

**Use only Fargate (no Spot):**
```hcl
cluster_capacity_providers = ["FARGATE"]
```

**Increase log retention:**
In `main.tf`:
```hcl
retention_in_days = 30  # from 7
```

**Disable Container Insights:**
In `main.tf`:
```hcl
setting {
  name  = "containerInsights"
  value = "disabled"
}
```

---

## Module: ECS Service

**Location**: `modules/ecs_service/`

### Purpose
Creates ECS task definition, service, and auto-scaling policies. Deploys containerized application.

### Resources Created
1. **aws_ecs_task_definition**: Container specification
2. **aws_ecs_service**: Service manages tasks
3. **aws_appautoscaling_target**: Auto-scaling configuration
4. **aws_appautoscaling_policy** (2x): CPU and memory scaling

### Task Definition

- **Launch Type**: FARGATE (serverless containers)
- **Network Mode**: awsvpc (VPC networking)
- **CPU Options**: 256, 512, 1024, 2048, 4096 mCPU
- **Memory Options**: 512-8192 MB
- **Logging**: CloudWatch Logs driver

### Service Configuration

- **Desired Count**: Initial number of tasks
- **Load Balancer Integration**: Routes through ALB
- **Network**: Private subnets, ECS security group
- **Auto Scaling**: Min = desired_count, Max = 4 tasks

### Auto-Scaling Policies

1. **CPU Scaling**: Target 70% average CPU
2. **Memory Scaling**: Target 80% average memory

### Inputs

| Variable | Type | Default | Description |
|----------|------|---------|-------------|
| project_name | string | - | Project name |
| environment | string | - | Environment |
| cluster_name | string | - | ECS cluster name |
| service_name | string | web-app | Service name |
| container_name | string | app | Container name |
| container_image | string | - | Docker image URI |
| container_port | number | 8080 | App port |
| desired_count | number | 2 | Initial tasks |
| task_cpu | string | 256 | CPU units |
| task_memory | string | 512 | Memory MB |
| ecs_task_execution_role_arn | string | - | Execution role |
| ecs_task_role_arn | string | - | Task role |
| private_subnet_ids | list(string) | - | Private subnets |
| security_group_ids | list(string) | - | Security groups |
| target_group_arn | string | - | ALB target group |
| log_group_name | string | - | CloudWatch logs |
| environment_variables | list(object) | [] | Env vars |
| secrets | list(object) | [] | Secrets |
| tags | map(string) | {} | Tags |

### Outputs

```
service_name           # Service name
service_arn            # Service ARN
task_definition_arn    # Task definition ARN
task_definition_family # Task definition family
```

### Customization

**Add environment variables:**
```hcl
environment_variables = [
  { name = "LOG_LEVEL", value = "debug" },
  { name = "DB_HOST", value = "db.example.com" }
]
```

**Add secrets from Secrets Manager:**
```hcl
secrets = [
  {
    name      = "DB_PASSWORD"
    valueFrom = "arn:aws:secretsmanager:us-east-1:123456789:secret:db-pass"
  }
]
```

**Add health check:**
In `main.tf`, add to container definition:
```hcl
healthCheck = {
  command     = ["CMD-SHELL", "curl -f http://localhost:8080/ || exit 1"]
  interval    = 30
  timeout     = 5
  retries     = 2
  startPeriod = 60
}
```

**Increase resource limits:**
```hcl
task_cpu    = "1024"   # 1 vCPU
task_memory = "2048"   # 2 GB
desired_count = 5      # More replicas
```

**Configure auto-scaling:**
In `main.tf`, modify policies:
```hcl
target_tracking_scaling_policy_configuration {
  target_value = 50.0  # More aggressive scaling
}
```

---

## Dependency Map

```
┌─────────────────┐
│  Variables.tf   │ (Input values)
└────────┬────────┘
         │
    ┌────▼─────────┐
    │  Provider.tf │ (AWS config)
    └────┬─────────┘
         │
    ┌────▼──────────────────────────────────────┐
    │  Main.tf (Orchestrates all modules)       │
    └────┬──────────────────────────────────────┘
         │
    ┌────┴─────────┬──────────────┬────────────┐
    │              │              │            │
┌───▼────┐   ┌────▼────┐   ┌────▼────┐  ┌────▼────┐
│ vpc/   │   │ sg/     │   │ iam/    │  │ alb/    │
└───┬────┘   └────┬────┘   └────┬────┘  └────┬────┘
    │             │             │             │
    └─────┬───────┴─────────────┴─────────────┘
          │
    ┌─────▼─────────┐
    │ ecs_cluster/  │
    └─────┬─────────┘
          │
    ┌─────▼────────────────────────────────────┐
    │ ecs_service/ (Depends on all above)       │
    └──────────────────────────────────────────┘
         │
    ┌────▼──────────┐
    │ Outputs.tf    │ (User-facing results)
    └───────────────┘
```

---

## Inter-Module Data Flow

```
environment/dev/terraform.tfvars
    ↓
variables.tf (root level)
    ↓
main.tf
    ├─→ module.vpc
    │   └─→ Outputs: vpc_id, subnet_ids
    │       ↓
    │   module.security_groups
    │       ↓
    │   module.alb
    │
    ├─→ module.iam
    │   └─→ Outputs: role_arns
    │
    ├─→ module.ecs_cluster
    │   └─→ Outputs: cluster_name, log_group_name
    │
    └─→ module.ecs_service
        ├─→ Inputs from: vpc, sg, iam, alb, ecs_cluster
        └─→ Outputs: service_name, task_arn
            ↓
        outputs.tf (Final results shown to user)
```

---

## Tips for Extension

### Adding Database Module

Create `modules/rds/main.tf`:
```hcl
resource "aws_db_instance" "main" {
  identifier            = "${var.project_name}-${var.environment}-db"
  engine                = "postgres"
  instance_class        = "db.t3.micro"
  allocated_storage     = 20
  db_name               = "appdb"
  username              = "admin"
  skip_final_snapshot   = true
  vpc_security_group_ids = [var.database_sg_id]
  db_subnet_group_name   = var.db_subnet_group_name
}
```

Then in `main.tf`:
```hcl
module "rds" {
  source = "./modules/rds"
  ...
}
```

### Adding Redis Module

Create `modules/elasticache/`:
```hcl
resource "aws_elasticache_cluster" "redis" {
  cluster_id           = "${var.project_name}-${var.environment}-redis"
  engine               = "redis"
  node_type            = "cache.t3.micro"
  num_cache_nodes      = 1
  parameter_group_name = "default.redis7"
  engine_version       = "7.0"
  port                 = 6379
  subnet_group_name    = var.cache_subnet_group_name
  security_group_ids   = [var.cache_sg_id]
}
```

---

**End of Module Documentation**
