# Architecture & Infrastructure as Code Diagrams

## Complete Infrastructure Flow

```
┌────────────────────────────────────────────────────────────────────────────┐
│                         AWS REGION (us-east-1)                            │
│                                                                            │
│  ┌──────────────────────────────────────────────────────────────────────┐ │
│  │                    INTERNET / USERS                                 │ │
│  └───────────────────────────┬──────────────────────────────────────────┘ │
│                              │                                            │
│                              ▼ (HTTP Port 80)                             │
│  ┌───────────────────────────────────────────────────────────────────┐   │
│  │ INTERNET GATEWAY (IGW)                                           │   │
│  │ ─ Routes 0.0.0.0/0 traffic to public subnets                    │   │
│  └───────────────────┬───────────────────────────────────────────────┘   │
│                      │                                                    │
│        ┌─────────────┴──────────────┐                                    │
│        │                            │                                    │
│        ▼                            ▼                                    │
│  ┌──────────────┐           ┌──────────────┐                            │
│  │ PUBLIC SN 1  │           │ PUBLIC SN 2  │                            │
│  │ 10.0.1.0/24  │           │ 10.0.2.0/24  │                            │
│  │ AZ: us-east-1a           │ AZ: us-east-1b                           │
│  └──────┬───────┘           └──────┬───────┘                            │
│         │                           │                                    │
│         │                      ┌────▼────┐                              │
│         │                      │   ALB    │                              │
│         │                      │Port 80   │                              │
│         │                      └────┬─────┘                              │
│         │                           │                                    │
│         │                      (Forward to TG)                           │
│         │                           │                                    │
│         │                      ┌────▼──────────────┐                    │
│         │                      │ TARGET GROUP      │                    │
│         │                      │ Port 8080         │                    │
│         │                      │ Health Check: /   │                    │
│         │                      └────┬──────────────┘                    │
│         │                           │                                    │
│         └──────────┬────────────────┘                                    │
│                    │                                                     │
│        ┌───────────▼───────────┐                                        │
│        │                       │                                        │
│        ▼                       ▼                                        │
│  ┌──────────────┐       ┌──────────────┐                               │
│  │ PRIVATE SN 1 │       │ PRIVATE SN 2 │                               │
│  │10.0.10.0/24  │       │10.0.11.0/24  │                               │
│  │AZ:us-east-1a │       │AZ:us-east-1b │                               │
│  └──────┬───────┘       └──────┬───────┘                               │
│         │                      │                                        │
│    ┌────┴──────────┐      ┌────┴──────────┐                            │
│    │                │      │                │                           │
│    ▼                │      ▼                │                           │
│ ┌─────────┐        │  ┌─────────┐        │                           │
│ │NAT GW 1 │        │  │NAT GW 2 │        │                           │
│ │(Outbound)        │  │(Outbound)        │                           │
│ └─────────┘        │  └─────────┘        │                           │
│    │                │      │                │                           │
│    │ ECS Tasks      │      │ ECS Tasks      │                           │
│    │ (replicas)     │      │ (replicas)     │                           │
│    │                │      │                │                           │
│    ├─┬──────────┐   │      ├─┬──────────┐   │                           │
│    │ ▼   ▼    ▼ │   │      │ ▼   ▼    ▼ │   │                           │
│    │┌────┬────┬─┐│   │      │┌────┬────┬─┐│   │                           │
│    ││Task│Task│T││   │      ││Task│Task│T││   │                           │
│    ││Def │Run │1││   │      ││Def │Run │1││   │                           │
│    │└────┴────┴─┘│   │      │└────┴────┴─┘│   │                           │
│    │             │   │      │             │   │                           │
│    └─────────────┘   │      └─────────────┘   │                           │
│                      │                        │                           │
│  ┌──────────────────▼──────────────────────┐ │                          │
│  │     CloudWatch Logs (/ecs/myapp-dev)    │ │                          │
│  │  - Stores all container output          │ │                          │
│  │  - Retention: 7 days                    │ │                          │
│  └─────────────────────────────────────────┘ │                          │
│                                               │                          │
│  ┌───────────────────────────────────────┐   │                          │
│  │  ECS CLUSTER (myapp-dev-cluster)      │   │                          │
│  │  - Orchestrates containers           │   │                          │
│  │  - Capacity: FARGATE + FARGATE_SPOT  │   │                          │
│  │  - Container Insights: Enabled       │   │                          │
│  └───────────────────────────────────────┘   │                          │
│                                               │                          │
│  ┌───────────────────────────────────────┐   │                          │
│  │  AUTO SCALING (App Auto Scaling)      │   │                          │
│  │  - Min: 2 tasks (desired_count)       │   │                          │
│  │  - Max: 4 tasks                       │   │                          │
│  │  - CPU Target: 70%                    │   │                          │
│  │  - Memory Target: 80%                 │   │                          │
│  └───────────────────────────────────────┘   │                          │
│                                               │                          │
└───────────────────────────────────────────────┘                          │
└────────────────────────────────────────────────────────────────────────────┘
```

## Security & Networking Flow

```
┌────────────────────────────────────────────────────────┐
│          SECURITY GROUPS & NETWORK ACCESS             │
└────────────────────────────────────────────────────────┘

1. ALB SECURITY GROUP (alb-sg)
   ├─ Inbound Rules:
   │  ├─ Port 80/TCP from 0.0.0.0/0 (HTTP from Internet)
   │  └─ Port 443/TCP from 0.0.0.0/0 (HTTPS optional)
   └─ Outbound Rules:
      └─ All traffic to 0.0.0.0/0

2. ECS TASKS SECURITY GROUP (ecs-sg)
   ├─ Inbound Rules:
   │  ├─ Port 8080/TCP from alb-sg (ALB to Tasks)
   │  └─ Port 8080/TCP from ecs-sg (Task to Task)
   └─ Outbound Rules:
      └─ All traffic to 0.0.0.0/0

Traffic Flow:
  Internet (0.0.0.0/0)
    ↓
  ALB Security Group ✓ Port 80 allowed
    ↓
  ALB (Public Subnet)
    ↓
  ECS Tasks Security Group ✓ Port 8080 from ALB allowed
    ↓
  ECS Tasks (Private Subnet)
    ↓
  Container Application (Port 8080)
```

## IAM Roles & Permissions Flow

```
┌────────────────────────────────────────────────────────┐
│           IAM ROLES & PERMISSIONS STRUCTURE            │
└────────────────────────────────────────────────────────┘

TASK EXECUTION ROLE (ecs-task-execution-role)
├─ Trust Policy: Service = ecs-tasks.amazonaws.com
├─ Managed Policy: AmazonECSTaskExecutionRolePolicy
└─ Permissions:
   ├─ ecs:*
   ├─ ecr:GetAuthorizationToken
   ├─ logs:CreateLogGroup
   ├─ logs:CreateLogStream
   ├─ logs:PutLogEvents
   └─ secretsmanager:GetSecretValue (implicit)

TASK ROLE (ecs-task-role)
├─ Trust Policy: Service = ecs-tasks.amazonaws.com
├─ Custom Inline Policy: ecs-task-policy
└─ Permissions:
   ├─ logs:CreateLogGroup
   ├─ logs:CreateLogStream
   ├─ logs:PutLogEvents
   └─ ecr:GetAuthorizationToken

EC2 INSTANCE ROLE (ecs-instance-role) - For future EC2 launch type
├─ Trust Policy: Service = ec2.amazonaws.com
├─ Managed Policy: AmazonEC2ContainerServiceforEC2Role
└─ Instance Profile: ecs-instance-profile

When ECS Task Starts:
  1. ECS Agent assumes Task Execution Role
  2. Pulls Docker image from ECR (ecr:GetAuthorizationToken)
  3. Creates CloudWatch log stream (/ecs/myapp-dev)
  4. Container starts with Task Role
  5. Application can access AWS services with Task Role permissions
```

## Terraform Execution Flow

```
┌──────────────────────────────────────────────────────┐
│      TERRAFORM INITIALIZATION & EXECUTION            │
└──────────────────────────────────────────────────────┘

User Command: terraform apply -var-file=environments/dev/terraform.tfvars

Step 1: Parse Configuration
  ├─ Read: provider.tf → AWS provider configuration
  ├─ Read: variables.tf → Global variable definitions
  ├─ Read: main.tf → Module orchestration
  └─ Read: environments/dev/terraform.tfvars → Variable values

Step 2: Plan Phase (terraform plan)
  ├─ module.vpc
  │  └─ Analyze: 1 VPC, 2 public subnets, 2 private subnets, etc.
  ├─ module.security_groups
  │  └─ Analyze: 2 SGs with 6 total rules
  ├─ module.iam
  │  └─ Analyze: 3 roles + 1 instance profile
  ├─ module.alb
  │  └─ Analyze: 1 ALB + 1 target group + 1 listener
  ├─ module.ecs_cluster
  │  └─ Analyze: 1 cluster + 1 log group
  └─ module.ecs_service
     └─ Analyze: 1 task def + 1 service + 2 scaling policies

Step 3: Apply Phase (terraform apply)
  Phase 1: Create VPC Infrastructure (parallel)
    ├─ Create VPC
    ├─ Create Subnets (parallel - 2 public, 2 private)
    ├─ Create IGW, NAT GWs, EIPs
    └─ Create Route Tables & Associations

  Phase 2: Create Security (depends on VPC)
    ├─ Create ALB Security Group
    └─ Create ECS Security Group with rules

  Phase 3: Create Identity (independent)
    ├─ Create Task Execution Role
    ├─ Create Task Role
    └─ Create EC2 Instance Role & Profile

  Phase 4: Create Load Balancer (depends on VPC + SG)
    ├─ Create ALB
    ├─ Create Target Group
    └─ Create Listener

  Phase 5: Create ECS Cluster (independent)
    ├─ Create CloudWatch Log Group
    ├─ Create ECS Cluster
    └─ Enable Capacity Providers

  Phase 6: Create ECS Service (depends on everything)
    ├─ Create Task Definition
    ├─ Create ECS Service
    ├─ Register with Target Group
    ├─ Create Auto Scaling Target
    ├─ Create CPU Scaling Policy
    └─ Create Memory Scaling Policy

Step 4: Store State
  └─ terraform.tfstate updated (or uploaded to S3)

Step 5: Display Outputs
  ├─ alb_dns_name: myapp-dev-alb-123456.us-east-1.elb.amazonaws.com
  ├─ ecs_cluster_name: myapp-dev-cluster
  ├─ ecs_service_name: myapp-dev-web-app
  └─ vpc_id: vpc-12345678
```

## Module Dependency Graph

```
┌────────────────────────────────────────────────────┐
│        MODULE DEPENDENCIES & ORCHESTRATION         │
└────────────────────────────────────────────────────┘

ROOT: main.tf
  │
  ├─────────────────┬──────────────────┬─────────────┐
  │                 │                  │             │
  ▼                 ▼                  ▼             ▼
module.vpc      module.iam        module.sg   module.ecs_cluster
(independent)   (independent)   (depends VPC) (independent)
  │                  │                │             │
  └────────────┬─────┴────────────────┤             │
               │                      │             │
               ▼                      ▼             │
            module.alb                             │
         (depends VPC+SG)                          │
               │                                   │
               └──────────┬──────────────┬─────────┘
                          │              │
                          ▼              ▼
                      module.ecs_service
                    (depends on ALL above)
                          │
                          ▼
                      outputs.tf
                   (Final user outputs)

Execution Order (Sequential):
  1. module.vpc ────────────┐
  2. module.iam  ────────┐  ├─────→ 4. module.alb ────┐
  3. module.sg ──┘────┐  │          (needs VPC + SG)  │
  5. module.ecs_cluster                               ├─→ 6. module.ecs_service
                                                       │    (needs everything)
                                                      │
                    (all ↑ must complete first)
```

## Data Flow Through Modules

```
INPUTS (from terraform.tfvars)
│
├─ project_name ───────→ Used in ALL modules for naming
├─ environment ────────→ Used in ALL modules for naming
├─ container_image ────→ module.ecs_service
├─ desired_count ──────→ module.ecs_service
├─ task_cpu/memory ────→ module.ecs_service
└─ networking config──→ module.vpc
   │
   ├─ vpc_cidr ──────────────────→ module.vpc
   ├─ availability_zones ────────→ module.vpc
   ├─ public_subnet_cidrs ───────→ module.vpc
   └─ private_subnet_cidrs ──────→ module.vpc

INTER-MODULE OUTPUTS (passed through main.tf)
│
module.vpc OUTPUTS:
├─ vpc_id ──────────────────────────→ module.sg, module.alb, module.ecs_service
├─ public_subnet_ids ───────────────→ module.alb
└─ private_subnet_ids ──────────────→ module.ecs_service

module.sg OUTPUTS:
├─ alb_security_group_id ──────────→ module.alb
└─ ecs_tasks_security_group_id ────→ module.ecs_service

module.iam OUTPUTS:
├─ ecs_task_execution_role_arn ────→ module.ecs_service
└─ ecs_task_role_arn ──────────────→ module.ecs_service

module.alb OUTPUTS:
├─ alb_dns_name ───────────────────→ outputs.tf (user sees)
├─ target_group_arn ───────────────→ module.ecs_service
└─ alb_arn ────────────────────────→ outputs.tf

module.ecs_cluster OUTPUTS:
├─ cluster_name ────────────────────→ module.ecs_service
└─ log_group_name ──────────────────→ module.ecs_service

module.ecs_service OUTPUTS:
├─ service_name ───────────────────→ outputs.tf
├─ service_arn ────────────────────→ outputs.tf
└─ task_definition_arn ────────────→ outputs.tf

ROOT OUTPUTS:
└─ Displayed to user for application access
```

## Container Startup Sequence

```
ECS Service receives command: terraform apply

1. ECS Scheduler
   └─ Selects Fargate capacity provider
   └─ Allocates ENI (Elastic Network Interface)
   └─ Assigns private IP address

2. Task Definition Processing
   ├─ Assume Task Execution Role
   ├─ Assume Task Role
   ├─ Validate IAM permissions
   └─ Prepare task metadata

3. Docker Image Pull
   ├─ Get authorization token (ecr:GetAuthorizationToken)
   ├─ Pull image from ECR
   ├─ Extract image layers
   └─ Decompress filesystem

4. Container Creation
   ├─ Create namespace
   ├─ Create cgroups (CPU/memory limits)
   ├─ Mount filesystem
   ├─ Set environment variables
   └─ Configure network interface

5. Logging Setup
   ├─ Create log stream in /ecs/myapp-dev
   ├─ Configure awslogs driver
   └─ Capture stdout/stderr

6. Health Check
   ├─ Container starts
   ├─ Application binds to port 8080
   ├─ ALB sends GET / (health check)
   ├─ Container responds 200 OK
   └─ Task marked as HEALTHY

7. Load Balancer Registration
   ├─ Target registered in target group
   ├─ Receives traffic from ALB
   └─ Responses routed back to users

Application is now serving traffic!
```

---

**End of Architecture Documentation**
