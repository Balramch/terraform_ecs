# Quick Reference Guide

## Commands

### Initialize & Validate

```bash
# Initialize Terraform
terraform init

# Validate syntax
terraform validate

# Format code
terraform fmt -recursive

# Check plan
terraform plan -var-file=environments/dev/terraform.tfvars
```

### Deploy

```bash
# Deploy to dev
terraform apply -var-file=environments/dev/terraform.tfvars

# Deploy to prod
terraform apply -var-file=environments/prod/terraform.tfvars

# Get outputs
terraform output
```

### Destroy

```bash
# Destroy all resources
terraform destroy -var-file=environments/dev/terraform.tfvars

# Destroy specific module
terraform destroy -target=module.ecs_service
```

### Inspect

```bash
# Show current state
terraform show

# List resources
terraform state list

# Show specific resource
terraform state show module.vpc.aws_vpc.main

# Check logs
aws logs tail /ecs/myapp-dev --follow

# Check ECS service status
aws ecs describe-services --cluster myapp-dev-cluster --services myapp-dev-web-app
```

## Using Make Commands

```bash
# Help
make help

# Development environment
make ENVIRONMENT=dev init
make ENVIRONMENT=dev plan
make ENVIRONMENT=dev apply

# Production environment
make ENVIRONMENT=prod init
make ENVIRONMENT=prod plan
make ENVIRONMENT=prod apply

# Formatting
make fmt

# Validation
make validate
```

## Access Your Application

```bash
# Get ALB DNS
ALB_DNS=$(terraform output -raw alb_dns_name)

# Test
curl http://$ALB_DNS

# View logs
aws logs tail /ecs/myapp-dev --follow
```

## Common Variables to Update

Edit `environments/dev/terraform.tfvars`:

```hcl
# Application
container_image  = "your-registry/your-app:latest"
desired_count    = 2
container_port   = 8080

# Sizing
task_cpu    = "256"    # 256, 512, 1024, 2048, 4096
task_memory = "512"    # 512-8192

# Environment
environment_variables = [
  { name = "DEBUG", value = "true" }
]
```

## Troubleshooting

```bash
# Get all logs
TF_LOG=DEBUG terraform plan

# Check state
terraform state list

# Check specific resource state
terraform state show 'module.ecs_service.aws_ecs_service.main'

# Validate AWS credentials
aws sts get-caller-identity

# Check ECS tasks
aws ecs describe-tasks --cluster myapp-dev-cluster --tasks \
  $(aws ecs list-tasks --cluster myapp-dev-cluster --query 'taskArns[0]' --output text)

# Check ALB health
aws elbv2 describe-target-health --target-group-arn <tg-arn>
```

## File Modification Checklist

Before first deploy, update:

- [ ] `environments/dev/terraform.tfvars` - Update `project_name`, `container_image`
- [ ] `environments/prod/terraform.tfvars` - Update for production
- [ ] `provider.tf` - Verify AWS region
- [ ] `.gitignore` - Add sensitive files
- [ ] `terraform.tf` - Configure remote state (optional)

## Variables Passed Between Modules

```
main.tf variables → vpc module
  ├─ project_name
  ├─ environment
  ├─ vpc_cidr
  ├─ availability_zones
  ├─ public_subnet_cidrs
  └─ private_subnet_cidrs

vpc outputs → security_groups module
  ├─ vpc_id
  ├─ public_subnet_ids
  └─ private_subnet_ids

vpc outputs + sg outputs → alb module
  ├─ vpc_id
  ├─ public_subnet_ids
  └─ alb_security_group_id

All outputs → ecs_service module
  ├─ cluster_name (from ecs_cluster)
  ├─ ecs_task_execution_role_arn (from iam)
  ├─ ecs_task_role_arn (from iam)
  ├─ private_subnet_ids (from vpc)
  ├─ ecs_tasks_security_group_id (from security_groups)
  ├─ target_group_arn (from alb)
  └─ log_group_name (from ecs_cluster)
```

## Scaling Options

### Horizontal Scaling (More Tasks)
```hcl
desired_count = 5  # Increase task count
```

### Vertical Scaling (Larger Tasks)
```hcl
task_cpu    = "512"   # Increase CPU
task_memory = "1024"  # Increase memory
```

### Auto Scaling Policies (Automatic)
- CPU > 70% → scale up
- Memory > 80% → scale up
- Min: desired_count, Max: 4 tasks

## Cost Optimization

```hcl
# Use Fargate Spot for non-critical workloads
# Update cluster_capacity_providers in ecs_cluster/variables.tf

# Reduce task count in dev
desired_count = 1

# Use smaller instance size
task_cpu    = "256"
task_memory = "512"

# Set shorter log retention
# Modify ecs_cluster/main.tf cloudwatch_log_group retention_in_days
```

## Security Checklist

- [ ] Enable S3 encryption for state
- [ ] Use AWS Secrets Manager for secrets
- [ ] Enable VPC Flow Logs
- [ ] Use IAM roles, not keys
- [ ] Enable CloudWatch monitoring
- [ ] Use HTTPS for ALB (update alb/main.tf)
- [ ] Restrict security group ingress

## Next Steps

1. Update configuration files
2. Run `terraform init`
3. Run `terraform plan`
4. Review output
5. Run `terraform apply`
6. Test application
7. Monitor logs and metrics
