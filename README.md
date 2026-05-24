# Professional Terraform Modular Project for AWS ECS

A production-ready, modular Terraform project for deploying containerized applications on AWS ECS with Application Load Balancing, auto-scaling, and comprehensive infrastructure setup.

## Table of Contents

- [Project Structure](#project-structure)
- [Architecture Overview](#architecture-overview)
- [Module Dependencies](#module-dependencies)
- [File Structure & Relationships](#file-structure--relationships)
- [Prerequisites](#prerequisites)
- [Quick Start](#quick-start)
- [Deployment Steps](#deployment-steps)
- [Configuration](#configuration)
- [How It Works](#how-it-works)
- [Best Practices](#best-practices)
- [Troubleshooting](#troubleshooting)

---

## Project Structure

```
terraform_ecs/
├── modules/                          # Reusable Terraform modules
│   ├── vpc/                         # VPC, Subnets, NAT, IGW
│   ├── security_groups/             # Security Groups for ALB & ECS
│   ├── iam/                         # IAM roles and policies
│   ├── alb/                         # Application Load Balancer
│   ├── ecs_cluster/                 # ECS Cluster and CloudWatch Logs
│   └── ecs_service/                 # ECS Tasks, Services, and Auto-scaling
├── environments/                     # Environment-specific configurations
│   ├── dev/
│   │   └── terraform.tfvars         # Dev environment variables
│   └── prod/
│       └── terraform.tfvars         # Prod environment variables
├── provider.tf                       # AWS provider configuration
├── main.tf                          # Root module that calls all modules
├── variables.tf                     # Root-level variable definitions
├── outputs.tf                       # Root-level outputs
├── terraform.tf                     # Backend configuration
├── .gitignore                       # Git ignore file
└── Makefile                         # Useful commands
```

---

## Architecture Overview

This project deploys the following AWS infrastructure:

```
┌─────────────────────────────────────────────────────────────────┐
│                        Internet (0.0.0.0/0)                     │
└──────────────────────────┬──────────────────────────────────────┘
                           │
                           ▼
                  ┌─────────────────┐
                  │   Internet GW   │
                  └────────┬────────┘
                           │
        ┌──────────────────┴──────────────────┐
        │                                     │
        ▼                                     ▼
   ┌─────────────┐                    ┌─────────────┐
   │ Public SN 1 │                    │ Public SN 2 │
   │ 10.0.1.0/24 │                    │ 10.0.2.0/24 │
   └─────┬───────┘                    └──────┬──────┘
         │ ALB                               │ ALB
         │ (Port 80)                         │ (Port 80)
         └──────────────────┬────────────────┘
                            │
                  ┌─────────▼────────┐
                  │  Target Group    │
                  │ (Port 8080)      │
                  └────────┬─────────┘
                           │
        ┌──────────────────┴──────────────────┐
        │                                     │
        ▼                                     ▼
   ┌─────────────┐                    ┌─────────────┐
   │Private SN 1 │                    │Private SN 2 │
   │10.0.10.0/24 │                    │10.0.11.0/24 │
   │ NAT GW 1    │                    │ NAT GW 2    │
   └──────┬──────┘                    └──────┬──────┘
          │                                  │
          ├─► ECS Tasks (App Containers)    │
          │   - CPU: 256                     │
          │   - Memory: 512MB                │
          └────────────────────────────────┘
                    │
                    ▼
          ┌──────────────────┐
          │  CloudWatch Logs │
          │ /ecs/myapp-env   │
          └──────────────────┘
```

---

## Module Dependencies

The modules have the following dependencies:

### Dependency Graph

```
provider.tf (AWS Provider)
    ↓
variables.tf (Global Variables)
    ↓
main.tf (Orchestrates modules)
    ├─→ vpc/ (INDEPENDENT)
    │   ├─→ Create VPC, Subnets, Routes
    │   └─→ Outputs: vpc_id, subnet_ids
    │
    ├─→ security_groups/ (DEPENDS ON: vpc/)
    │   ├─→ Depends on: vpc_id
    │   └─→ Outputs: SG IDs
    │
    ├─→ iam/ (INDEPENDENT)
    │   ├─→ Create IAM Roles
    │   └─→ Outputs: Role ARNs
    │
    ├─→ alb/ (DEPENDS ON: vpc/, security_groups/)
    │   ├─→ Depends on: vpc_id, public_subnet_ids, alb_sg_id
    │   └─→ Outputs: ALB DNS, Target Group ARN
    │
    ├─→ ecs_cluster/ (INDEPENDENT)
    │   ├─→ Create ECS Cluster, Log Groups
    │   └─→ Outputs: Cluster name, Log Group
    │
    └─→ ecs_service/ (DEPENDS ON: ALL)
        ├─→ Depends on: cluster_name, IAM roles, subnets, SGs, ALB
        └─→ Outputs: Service name, Task Definition ARN
```

### Module-Level Dependencies

| Module | Depends On | Used By |
|--------|-----------|---------|
| **vpc** | None | sg, alb, ecs_service |
| **security_groups** | vpc | alb, ecs_service |
| **iam** | None | ecs_service |
| **alb** | vpc, sg | ecs_service |
| **ecs_cluster** | None | ecs_service |
| **ecs_service** | ALL | outputs |

---

## File Structure & Relationships

### Root Level Files

#### 1. **provider.tf**
```
PURPOSE: Configure AWS provider
IMPORTS: Terraform AWS provider v5.0+
EXPORTS: AWS region, default tags
USED BY: All resources in all modules
```

#### 2. **variables.tf**
```
PURPOSE: Define root-level input variables
CONTAINS: 
  - aws_region
  - project_name
  - environment
  - networking settings
  - ECS configuration
USED BY: main.tf (passes to modules)
```

#### 3. **main.tf**
```
PURPOSE: Orchestrate all modules
IMPORTS: All 6 modules
LOGIC:
  1. Creates VPC first
  2. Creates Security Groups (references VPC)
  3. Creates IAM roles
  4. Creates ALB (references VPC and SGs)
  5. Creates ECS Cluster
  6. Creates ECS Service (references ALL above)
EXPORTS: All outputs to root outputs.tf
```

#### 4. **outputs.tf**
```
PURPOSE: Export important values
CONTAINS:
  - ALB DNS name (for accessing application)
  - ECS Cluster name
  - ECS Service name
  - VPC info
USED BY: End users to get connection details
```

#### 5. **terraform.tf**
```
PURPOSE: Backend configuration
OPTIONAL: Configure S3 for state management
NOTE: Commented by default (uses local state)
```

### Modules

#### **vpc/** - Virtual Private Cloud
```
modules/vpc/
├── main.tf
│   ├── aws_vpc: Creates VPC with DNS enabled
│   ├── aws_subnet (public): 2x public subnets in different AZs
│   ├── aws_subnet (private): 2x private subnets in different AZs
│   ├── aws_internet_gateway: For public subnet internet access
│   ├── aws_nat_gateway: For private subnet outbound access
│   ├── aws_eip: Elastic IP for NAT Gateway
│   └── aws_route_table: Route tables and associations
├── variables.tf: vpc_cidr, public/private_cidrs, AZs
└── outputs.tf: vpc_id, subnet_ids, gateway_ids

DATA FLOW:
  Input: vpc_cidr, availability_zones, subnet_cidrs
  ↓
  Create: VPC → Subnets → Routes → Gateways
  ↓
  Output: vpc_id, public_subnet_ids, private_subnet_ids

USED BY: security_groups, alb, ecs_service
```

#### **security_groups/** - Network Security
```
modules/security_groups/
├── main.tf
│   ├── aws_security_group (alb): Allows inbound 80
│   ├── aws_security_group (ecs_tasks): Allows inbound from ALB
│   ├── aws_vpc_security_group_ingress_rule: Detailed ingress
│   └── aws_vpc_security_group_egress_rule: Detailed egress
├── variables.tf: vpc_id, ports, thresholds
└── outputs.tf: alb_sg_id, ecs_tasks_sg_id

DATA FLOW:
  Input: vpc_id, alb_port, container_port
  ↓
  Create: ALB SG (allows 80) → ECS SG (allows from ALB)
  ↓
  Output: Both security group IDs

DEPENDENCIES:
  - vpc_id (required)

USED BY: alb, ecs_service
```

#### **iam/** - Identity & Access Management
```
modules/iam/
├── main.tf
│   ├── aws_iam_role (task_execution): For ECS to pull images
│   ├── aws_iam_role (task_role): For application runtime
│   ├── aws_iam_role (instance): For EC2 instances (if needed)
│   ├── aws_iam_instance_profile: Links role to EC2
│   └── aws_iam_role_policy: Custom policies
├── variables.tf: project_name, environment
└── outputs.tf: Role ARNs

POLICIES ATTACHED:
  - Task Execution: AmazonECSTaskExecutionRolePolicy (managed)
  - Task Role: Custom policy for logs + ECR
  - Instance: AmazonEC2ContainerServiceforEC2Role (managed)

USED BY: ecs_service (task_execution_role_arn, task_role_arn)
```

#### **alb/** - Application Load Balancer
```
modules/alb/
├── main.tf
│   ├── aws_lb: Application Load Balancer (HTTP)
│   ├── aws_lb_target_group: Routes traffic to ECS tasks
│   └── aws_lb_listener: Listens on port 80
├── variables.tf: vpc_id, subnets, sg_id, health_checks
└── outputs.tf: alb_dns_name, target_group_arn

CONFIGURATION:
  - Protocol: HTTP (port 80)
  - Target Type: IP (for Fargate)
  - Health Check: GET / every 30s, 2 successes = healthy

HEALTH CHECK:
  - Path: /
  - Interval: 30 seconds
  - Healthy Threshold: 2
  - Unhealthy Threshold: 2
  - Timeout: 5 seconds

DEPENDENCIES:
  - vpc_id, public_subnet_ids (from vpc)
  - alb_security_group_id (from security_groups)

USED BY: ecs_service (target_group_arn)
```

#### **ecs_cluster/** - ECS Cluster
```
modules/ecs_cluster/
├── main.tf
│   ├── aws_cloudwatch_log_group: For container logs
│   ├── aws_ecs_cluster: Container orchestration cluster
│   └── aws_ecs_cluster_capacity_providers: Fargate + Spot
├── variables.tf: capacity_providers
└── outputs.tf: cluster_name, log_group_name

CLUSTER SETTINGS:
  - Container Insights: Enabled (monitoring)
  - Capacity Providers: FARGATE, FARGATE_SPOT
  - Default Strategy: FARGATE with weight 100

LOG GROUP:
  - Name: /ecs/{project}-{environment}
  - Retention: 7 days

USED BY: ecs_service (cluster_name)
```

#### **ecs_service/** - ECS Service & Tasks
```
modules/ecs_service/
├── main.tf
│   ├── aws_ecs_task_definition: Container specifications
│   ├── aws_ecs_service: Manages tasks
│   ├── aws_appautoscaling_target: Auto-scaling config
│   └── aws_appautoscaling_policy: CPU & Memory scaling
├── variables.tf: image, cpu, memory, replica count, env vars
└── outputs.tf: service_name, task_definition_arn

TASK DEFINITION:
  - Launch Type: FARGATE (no EC2 management)
  - Network Mode: awsvpc (VPC networking)
  - CPU Options: 256, 512, 1024, 2048, 4096
  - Memory Options: 512-8192 MB
  - Image: Docker image URI
  - Logs: CloudWatch (via awslogs driver)

SERVICE:
  - Desired Count: Number of tasks (default: 2)
  - Load Balancer: Integrated with ALB
  - Network: Private subnets, security group
  - Container Port: 8080

AUTO SCALING:
  - Minimum: desired_count
  - Maximum: 4 tasks
  - CPU Target: 70%
  - Memory Target: 80%

DEPENDENCIES:
  - cluster_name (from ecs_cluster)
  - ecs_task_execution_role_arn, ecs_task_role_arn (from iam)
  - private_subnet_ids (from vpc)
  - ecs_tasks_security_group_id (from security_groups)
  - target_group_arn (from alb)
  - log_group_name (from ecs_cluster)
```

### Environment Configuration Files

#### **environments/dev/terraform.tfvars**
```
CONTAINS:
  - Development-specific values
  - Smaller instance sizes (256 CPU, 512 MB)
  - Fewer replicas (1 task)
  - Test image (nginx:latest)
  - Custom environment variables

USED BY: terraform apply -var-file=environments/dev/terraform.tfvars
```

#### **environments/prod/terraform.tfvars**
```
CONTAINS:
  - Production-specific values
  - Larger instance sizes (512 CPU, 1024 MB)
  - More replicas (3 tasks)
  - Production ECR image
  - Secrets management setup

USED BY: terraform apply -var-file=environments/prod/terraform.tfvars
```

---

## Prerequisites

Before you begin, ensure you have:

1. **AWS Account** with appropriate permissions
2. **Terraform** >= 1.0 installed
   ```bash
   brew install terraform  # macOS
   # or
   sudo apt-get install terraform  # Linux
   ```

3. **AWS CLI** v2 installed and configured
   ```bash
   aws configure
   # Enter: AWS Access Key ID, AWS Secret Access Key, Region, Output format
   ```

4. **Docker** (to build custom images, optional)

5. **Git** (for version control)

6. **Make** (optional, for using Makefile)

### Verify Installation

```bash
terraform version
aws --version
aws sts get-caller-identity  # Verify AWS credentials
```

---

## Quick Start

### 1. Clone or Download the Project

```bash
cd /Users/balram/Devsecops/terraform/terraform_ecs
```

### 2. Initialize Terraform

```bash
terraform init
```

This command:
- Downloads AWS provider plugin
- Initializes .terraform directory
- Reads modules

### 3. Validate Configuration

```bash
terraform validate
```

### 4. Format Code

```bash
terraform fmt -recursive
```

### 5. Review Plan (Development)

```bash
terraform plan -var-file=environments/dev/terraform.tfvars
```

### 6. Apply Configuration (Development)

```bash
terraform apply -var-file=environments/dev/terraform.tfvars
```

### 7. Get Outputs

```bash
terraform output -json
```

Example output:
```json
{
  "alb_dns_name": "myapp-dev-alb-123456.us-east-1.elb.amazonaws.com",
  "ecs_cluster_name": "myapp-dev-cluster",
  "ecs_service_name": "myapp-dev-web-app",
  "vpc_id": "vpc-12345678"
}
```

### 8. Access Your Application

```bash
curl http://myapp-dev-alb-123456.us-east-1.elb.amazonaws.com
```

---

## Deployment Steps

### Step 1: Update Configuration

Edit `environments/dev/terraform.tfvars`:

```hcl
project_name    = "myapp"           # Your project name
container_image = "nginx:latest"    # Your Docker image
desired_count   = 2                 # Number of tasks
```

### Step 2: Verify AWS Credentials

```bash
aws sts get-caller-identity
```

Expected output:
```json
{
  "UserId": "AIDAI...",
  "Account": "123456789012",
  "Arn": "arn:aws:iam::123456789012:user/yourname"
}
```

### Step 3: Initialize Terraform

```bash
terraform init
```

### Step 4: Plan Infrastructure

```bash
terraform plan -var-file=environments/dev/terraform.tfvars -out=tfplan
```

Review the plan output. Key resources to create:
- [ ] 1x VPC
- [ ] 2x Public Subnets
- [ ] 2x Private Subnets
- [ ] 1x Internet Gateway
- [ ] 2x NAT Gateways
- [ ] 2x Security Groups
- [ ] 3x IAM Roles
- [ ] 1x ALB
- [ ] 1x Target Group
- [ ] 1x ECS Cluster
- [ ] 1x ECS Task Definition
- [ ] 1x ECS Service
- [ ] 2x Auto Scaling Policies

### Step 5: Apply Infrastructure

```bash
terraform apply tfplan
```

Wait for completion (typically 3-5 minutes).

### Step 6: Verify Deployment

```bash
# Get outputs
terraform output

# Check ALB status
aws elbv2 describe-load-balancers --query 'LoadBalancers[0].State.Code'

# Check ECS service
aws ecs describe-services \
  --cluster myapp-dev-cluster \
  --services myapp-dev-web-app \
  --query 'services[0].{Status: status, RunningCount: runningCount, DesiredCount: desiredCount}'

# Check task logs
aws logs tail /ecs/myapp-dev --follow
```

### Step 7: Test Application

```bash
ALB_DNS=$(terraform output -raw alb_dns_name)
curl http://$ALB_DNS
```

---

## Configuration

### Customizing Deployment

#### Modify Docker Image

Edit `environments/dev/terraform.tfvars`:

```hcl
container_image = "your-account.dkr.ecr.us-east-1.amazonaws.com/your-app:latest"
```

#### Scale Up

```hcl
desired_count = 5    # More tasks
task_cpu      = "512"
task_memory   = "1024"
```

#### Add Environment Variables

```hcl
environment_variables = [
  {
    name  = "DB_HOST"
    value = "database.example.com"
  },
  {
    name  = "LOG_LEVEL"
    value = "debug"
  }
]
```

#### Add Secrets

First, create a secret in AWS Secrets Manager:

```bash
aws secretsmanager create-secret \
  --name myapp-db-password \
  --secret-string "supersecret"
```

Then add to `terraform.tfvars`:

```hcl
secrets = [
  {
    name      = "DB_PASSWORD"
    valueFrom = "arn:aws:secretsmanager:us-east-1:123456789:secret:myapp-db-password"
  }
]
```

#### Enable HTTPS

Modify `modules/alb/main.tf`:

```hcl
resource "aws_lb_listener" "main" {
  port            = "443"
  protocol        = "HTTPS"
  ssl_policy      = "ELBSecurityPolicy-TLS-1-2-2017-01"
  certificate_arn = "arn:aws:acm:..."
  # ... rest of configuration
}
```

---

## How It Works

### Execution Flow

```
User runs: terraform apply -var-file=environments/dev/terraform.tfvars
    ↓
1. Terraform reads provider.tf
    └─→ Configures AWS provider for us-east-1
    ↓
2. Terraform reads variables.tf and dev/terraform.tfvars
    └─→ Loads all input values
    ↓
3. Terraform reads main.tf
    └─→ Calls module vpc:
        ├─→ Creates VPC (10.0.0.0/16)
        ├─→ Creates 2 public subnets
        ├─→ Creates 2 private subnets
        ├─→ Creates IGW and NAT Gateways
        └─→ Returns: vpc_id, public_subnet_ids, private_subnet_ids
    ↓
    └─→ Calls module security_groups (uses vpc_id):
        ├─→ Creates ALB security group (port 80)
        ├─→ Creates ECS security group (from ALB)
        └─→ Returns: alb_sg_id, ecs_sg_id
    ↓
    └─→ Calls module iam:
        ├─→ Creates task execution role
        ├─→ Creates task role
        └─→ Returns: role ARNs
    ↓
    └─→ Calls module alb (uses vpc_id, subnets, sg):
        ├─→ Creates ALB on port 80
        ├─→ Creates target group on port 8080
        └─→ Returns: alb_dns_name, target_group_arn
    ↓
    └─→ Calls module ecs_cluster:
        ├─→ Creates CloudWatch log group
        ├─→ Creates ECS cluster
        └─→ Returns: cluster_name, log_group_name
    ↓
    └─→ Calls module ecs_service (uses ALL above):
        ├─→ Creates task definition
        ├─→ Creates ECS service
        ├─→ Registers tasks with ALB
        ├─→ Sets up auto-scaling
        └─→ Returns: service_name, task_arn
    ↓
4. Terraform reads outputs.tf
    └─→ Displays: alb_dns_name, cluster_name, service_name, vpc_id
    ↓
Done! Your application is running.
```

### Data Flow Between Modules

```
Environment Config (dev/terraform.tfvars)
    ├─ project_name ──→ Used in ALL modules for naming
    ├─ vpc_cidr ──────→ module.vpc
    ├─ container_image→ module.ecs_service
    └─ desired_count ─→ module.ecs_service
         │
         ↓
    VPC Module Output
         ├─ vpc_id ───────────→ module.security_groups
         │                      └─ module.alb
         │                          └─ module.ecs_service
         │
         ├─ public_subnet_ids → module.alb
         │
         └─ private_subnet_ids → module.ecs_service
         │
         ↓
    Security Groups Module Output
         ├─ alb_sg_id ───→ module.alb
         │
         └─ ecs_sg_id ───→ module.ecs_service
         │
         ↓
    IAM Module Output
         ├─ task_execution_role_arn ─→ module.ecs_service
         └─ task_role_arn ───────────→ module.ecs_service
         │
         ↓
    ALB Module Output
         ├─ alb_dns_name ──→ outputs.tf (user sees)
         └─ target_group_arn → module.ecs_service
         │
         ↓
    ECS Cluster Module Output
         ├─ cluster_name ──→ module.ecs_service
         └─ log_group_name → module.ecs_service
         │
         ↓
    ECS Service Module Output
         ├─ service_name ──→ outputs.tf (user sees)
         └─ task_arn ──────→ outputs.tf (user sees)
```

### Infrastructure Lifecycle

```
CREATE:
  1. terraform plan    → Shows what will be created
  2. terraform apply   → Creates resources in AWS
  3. terraform output  → Shows access endpoints

UPDATE:
  1. Edit terraform.tfvars or variables
  2. terraform plan    → Shows changes
  3. terraform apply   → Applies changes

DESTROY:
  1. terraform destroy → Removes all resources
  2. Manual verification: aws ec2 describe-vpcs
```

---

## Best Practices

### 1. **State Management**

Enable remote state to prevent conflicts:

Edit `terraform.tf`:

```hcl
terraform {
  backend "s3" {
    bucket         = "my-terraform-state"
    key            = "ecs/terraform.tfstate"
    region         = "us-east-1"
    encrypt        = true
    dynamodb_table = "terraform-locks"
  }
}
```

Create S3 bucket and DynamoDB table first:

```bash
# S3 bucket
aws s3api create-bucket --bucket my-terraform-state --region us-east-1

# Enable versioning
aws s3api put-bucket-versioning \
  --bucket my-terraform-state \
  --versioning-configuration Status=Enabled

# DynamoDB table
aws dynamodb create-table \
  --table-name terraform-locks \
  --attribute-definitions AttributeName=LockID,AttributeType=S \
  --key-schema AttributeName=LockID,KeyType=HASH \
  --provisioned-throughput ReadCapacityUnits=5,WriteCapacityUnits=5
```

### 2. **Security**

- Never commit secrets to Git
- Use AWS Secrets Manager for sensitive data
- Enable VPC Flow Logs for security monitoring
- Use IAM roles instead of access keys
- Enable S3 encryption for state

### 3. **Variable Organization**

Use separate `terraform.tfvars` per environment:
- `environments/dev/terraform.tfvars`
- `environments/staging/terraform.tfvars`
- `environments/prod/terraform.tfvars`

### 4. **Modular Design**

- Each module has single responsibility
- Modules are reusable across projects
- Use consistent naming conventions
- Document module inputs/outputs

### 5. **CI/CD Integration**

Use GitHub Actions, GitLab CI, or Jenkins:

```yaml
# GitHub Actions example
- run: terraform fmt -check
- run: terraform init
- run: terraform validate
- run: terraform plan
- run: terraform apply
```

### 6. **Monitoring & Logging**

- Enable CloudWatch Container Insights
- Set up CloudWatch alarms
- Enable ECS cluster logs
- Monitor application health

---

## Troubleshooting

### Issue: "Error acquiring the state lock"

**Cause**: Concurrent terraform runs
**Solution**: Wait for previous operation, or manually delete lock

```bash
aws dynamodb delete-item \
  --table-name terraform-locks \
  --key '{"LockID": {"S": "my-lock-id"}}'
```

### Issue: "Target group has no healthy targets"

**Cause**: ECS tasks not passing health checks
**Solution**:

```bash
# Check task status
aws ecs list-tasks --cluster myapp-dev-cluster
aws ecs describe-tasks --cluster myapp-dev-cluster --tasks <task-arn>

# Check logs
aws logs tail /ecs/myapp-dev --follow

# Check ALB target health
aws elbv2 describe-target-health \
  --target-group-arn <tg-arn>
```

### Issue: "ImagePullBackOff" error

**Cause**: Docker image not found or not accessible
**Solution**:

```bash
# Verify image exists
aws ecr describe-images --repository-name myapp

# Push image
aws ecr get-login-password | docker login --username AWS --password-stdin <account>.dkr.ecr.<region>.amazonaws.com
docker tag myapp:latest <account>.dkr.ecr.<region>.amazonaws.com/myapp:latest
docker push <account>.dkr.ecr.<region>.amazonaws.com/myapp:latest

# Update terraform.tfvars with new image URI
```

### Issue: "Terraform state corruption"

**Prevention**: Always use remote state with versioning

**Recovery**:

```bash
# Backup current state
aws s3 cp s3://my-terraform-state/ecs/terraform.tfstate ./backup.tfstate

# Restore from version
aws s3api list-object-versions --bucket my-terraform-state --prefix ecs/

# Reimport resources
terraform import aws_ecs_service.main arn:aws:...
```

### Issue: "Insufficient capacity"

**Cause**: Not enough capacity in Fargate
**Solution**:

- Try different availability zones
- Use FARGATE_SPOT (cheaper, interruptible)
- Reduce task count

```hcl
desired_count = 1  # Reduce temporarily
```

### Useful Debugging Commands

```bash
# Show current state
terraform show

# Show specific resource
terraform state show module.ecs_service.aws_ecs_service.main

# List all resources
terraform state list

# Refresh state from AWS
terraform refresh

# Debug mode
TF_LOG=DEBUG terraform plan
```

---

## Cleanup & Destruction

### Destroy Everything

```bash
terraform destroy -var-file=environments/dev/terraform.tfvars
```

### Selective Destruction

```bash
# Destroy only ECS service
terraform destroy -target=module.ecs_service

# Destroy specific resource
terraform destroy -target=aws_ecs_service.main
```

### Post-Destruction Checks

```bash
# Verify resources deleted
aws ec2 describe-vpcs --filters "Name=cidr,Values=10.0.0.0/16"
aws ecs describe-clusters --clusters myapp-dev-cluster
aws elbv2 describe-load-balancers --names myapp-dev-alb
```

---

## Support & Additional Resources

- [Terraform AWS Documentation](https://registry.terraform.io/providers/hashicorp/aws/latest/docs)
- [AWS ECS Best Practices](https://docs.aws.amazon.com/AmazonECS/latest/developerguide/ecs-best-practices.html)
- [Terraform Best Practices](https://www.terraform.io/docs/cloud/guides/recommended-practices)

---

## Version History

- **v1.0** (2024-05-23): Initial professional modular ECS setup
  - VPC with public/private subnets
  - ALB with auto-scaling
  - Fargate launch type
  - CloudWatch logging
  - IAM roles and policies
  - Multi-environment support

---

## License

This project is provided as-is for educational and commercial use.

---

## Author

DevOps Team | Infrastructure as Code

Last Updated: May 23, 2024
