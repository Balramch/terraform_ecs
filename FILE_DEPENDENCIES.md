# File Dependency Map & Visual Reference

## Complete Dependency Chain

```
┌─────────────────────────────────────────────────────────────────────────┐
│                    FILE HIERARCHY & DEPENDENCIES                        │
└─────────────────────────────────────────────────────────────────────────┘

┌──────────────────────────────────────────┐
│  USER RUNS TERRAFORM COMMAND             │
│  terraform apply -var-file=...           │
└─────────────────┬──────────────────────────┘
                  │
    ┌─────────────┴──────────────┐
    │ Terraform Reads Config Files
    │
    ▼
┌──────────────────────────────────────────────────────────────────┐
│ 1. PROVIDER.TF (AWS Region Configuration)                       │
│    └─ Configures AWS provider for us-east-1                    │
│    └─ USED BY: All resources in all modules                    │
└──────────────────────────────────────────────────────────────────┘

    ▼
┌──────────────────────────────────────────────────────────────────┐
│ 2. VARIABLES.TF (Root-Level Variable Definitions)               │
│    ├─ aws_region: "us-east-1"                                  │
│    ├─ project_name: required                                   │
│    ├─ environment: "dev" or "prod"                             │
│    ├─ vpc_cidr: "10.0.0.0/16"                                  │
│    ├─ container_image: required                                │
│    ├─ desired_count: 2                                         │
│    └─ ... (10+ more variables)                                 │
│    └─ USED BY: main.tf (passes to modules)                    │
└──────────────────────────────────────────────────────────────────┘

    ▼
┌──────────────────────────────────────────────────────────────────┐
│ 3. ENVIRONMENTS/*/TERRAFORM.TFVARS (Environment Values)          │
│    ├─ environments/dev/terraform.tfvars                         │
│    │  ├─ project_name = "myapp"                               │
│    │  ├─ container_image = "nginx:latest"                     │
│    │  ├─ desired_count = 1                                    │
│    │  └─ ... (dev-specific values)                            │
│    └─ environments/prod/terraform.tfvars                       │
│       ├─ project_name = "myapp"                               │
│       ├─ container_image = "registry/myapp:v1.0"             │
│       ├─ desired_count = 3                                    │
│       └─ ... (prod-specific values)                           │
│    └─ OVERRIDES: variables.tf defaults                        │
└──────────────────────────────────────────────────────────────────┘

    ▼
┌──────────────────────────────────────────────────────────────────┐
│ 4. MAIN.TF (Module Orchestration)                               │
│    Calls modules in DEPENDENCY ORDER:                           │
│                                                                  │
│    Call 1 & 2 (Parallel - No dependencies):                    │
│    ├─ module "vpc" → modules/vpc/                              │
│    └─ module "iam" → modules/iam/                              │
│                                                                  │
│    Call 3 & 4 (Depends on: vpc, iam):                          │
│    ├─ module "security_groups" → modules/security_groups/      │
│    │  └─ Receives: module.vpc.vpc_id                          │
│    └─ module "alb" → modules/alb/                              │
│       └─ Receives: module.vpc.vpc_id                          │
│       └─ Receives: module.security_groups.alb_security_group_id
│                                                                  │
│    Call 5 (Independent):                                        │
│    └─ module "ecs_cluster" → modules/ecs_cluster/              │
│                                                                  │
│    Call 6 (Depends on: ALL above):                             │
│    └─ module "ecs_service" → modules/ecs_service/              │
│       └─ Receives: cluster_name, subnet_ids, sg_ids, role_arns
│       └─ Receives: target_group_arn, log_group_name           │
│                                                                  │
│    └─ USED BY: outputs.tf (gets results)                      │
└──────────────────────────────────────────────────────────────────┘

    ▼
┌──────────────────────────────────────────────────────────────────┐
│ 5. OUTPUTS.TF (Results Displayed to User)                        │
│    ├─ alb_dns_name ← module.alb.alb_dns_name                   │
│    ├─ ecs_cluster_name ← module.ecs_cluster.cluster_name       │
│    ├─ ecs_service_name ← module.ecs_service.service_name       │
│    └─ vpc_id ← module.vpc.vpc_id                               │
│    └─ GETS DATA FROM: All modules via main.tf                  │
└──────────────────────────────────────────────────────────────────┘

    ▼
┌──────────────────────────────────────────────────────────────────┐
│ 6. TERRAFORM.TF (State Management - Optional)                    │
│    └─ Commented by default (uses local state)                   │
│    └─ Uncomment for S3 backend with DynamoDB locking           │
│    └─ DEPENDS ON: Nothing                                       │
└──────────────────────────────────────────────────────────────────┘

    ▼
┌──────────────────────────────────────────────────────────────────┐
│ 7. .GITIGNORE (Version Control Exclusions)                       │
│    └─ Excludes: *.tfstate, .terraform, *.tfvars                │
│    └─ DEPENDS ON: Nothing                                       │
└──────────────────────────────────────────────────────────────────┘

    ▼
┌──────────────────────────────────────────────────────────────────┐
│ 8. MAKEFILE (Convenience Commands)                               │
│    └─ make help, init, plan, apply, destroy, fmt, validate     │
│    └─ DEPENDS ON: Nothing                                       │
└──────────────────────────────────────────────────────────────────┘

    ▼
┌──────────────────────────────────────────────────────────────────┐
│ MODULES/ DIRECTORY (Reusable Components)                        │
│                                                                  │
│ Each module has 3 files:                                         │
│                                                                  │
│ MODULE: modules/vpc/                                            │
│ ├─ variables.tf                                                │
│ │  ├─ project_name (input)                                    │
│ │  ├─ environment (input)                                     │
│ │  ├─ vpc_cidr (input: 10.0.0.0/16)                          │
│ │  └─ ... more inputs                                         │
│ ├─ main.tf                                                     │
│ │  ├─ resource "aws_vpc" "main"                               │
│ │  ├─ resource "aws_subnet" "public" (2x)                     │
│ │  ├─ resource "aws_subnet" "private" (2x)                    │
│ │  ├─ resource "aws_internet_gateway" "main"                  │
│ │  ├─ resource "aws_nat_gateway" "main" (2x)                  │
│ │  └─ ... 6 more resources                                    │
│ └─ outputs.tf                                                  │
│    ├─ vpc_id (output)                                         │
│    ├─ public_subnet_ids (output)                              │
│    ├─ private_subnet_ids (output)                             │
│    └─ ... more outputs                                        │
│                                                                  │
│ MODULE: modules/security_groups/                                │
│ ├─ variables.tf (vpc_id, alb_port, container_port)            │
│ ├─ main.tf (2 SGs with 6 rules)                               │
│ └─ outputs.tf (alb_sg_id, ecs_tasks_sg_id)                    │
│                                                                  │
│ MODULE: modules/iam/                                            │
│ ├─ variables.tf (project_name, environment)                    │
│ ├─ main.tf (3 roles, instance profile, policies)              │
│ └─ outputs.tf (role ARNs)                                      │
│                                                                  │
│ MODULE: modules/alb/                                            │
│ ├─ variables.tf (vpc_id, subnets, sg_id)                      │
│ ├─ main.tf (ALB, target group, listener)                      │
│ └─ outputs.tf (dns_name, target_group_arn)                    │
│                                                                  │
│ MODULE: modules/ecs_cluster/                                    │
│ ├─ variables.tf (capacity_providers)                           │
│ ├─ main.tf (cluster, log group)                               │
│ └─ outputs.tf (cluster_name, log_group_name)                  │
│                                                                  │
│ MODULE: modules/ecs_service/                                    │
│ ├─ variables.tf (image, cpu, memory, role ARNs)               │
│ ├─ main.tf (task def, service, scaling)                       │
│ └─ outputs.tf (service_name, task_arn)                        │
│                                                                  │
│ └─ EACH MODULE GETS: Inputs from main.tf                      │
│ └─ EACH MODULE RETURNS: Outputs used by other modules         │
└──────────────────────────────────────────────────────────────────┘

    ▼
┌──────────────────────────────────────────────────────────────────┐
│ DOCUMENTATION FILES (Reference Only)                             │
│                                                                  │
│ README.md - Complete project guide with all sections            │
│ QUICK_START.md - Fast deployment guide                          │
│ MODULES.md - Detailed module documentation                      │
│ ARCHITECTURE.md - Architecture diagrams and flows               │
│ EXAMPLES.md - Real-world customization examples                 │
│ PROJECT_SUMMARY.md - This file structure and dependencies       │
│                                                                  │
│ └─ NO DEPENDENCIES (Read-only reference)                        │
└──────────────────────────────────────────────────────────────────┘
```

---

## Module Internal Structure

### Typical Module Pattern (e.g., VPC Module)

```
modules/vpc/
│
├─ variables.tf
│  │
│  ├─ variable "project_name"
│  │  └─ type: string
│  │  └─ Required
│  │
│  ├─ variable "environment"
│  │  └─ type: string
│  │  └─ Required
│  │
│  ├─ variable "vpc_cidr"
│  │  └─ type: string
│  │  └─ default: "10.0.0.0/16"
│  │
│  └─ variable "tags"
│     └─ type: map(string)
│     └─ default: {}
│
├─ main.tf
│  │
│  ├─ resource "aws_vpc" "main"
│  │  ├─ Uses: var.vpc_cidr
│  │  └─ Creates: VPC
│  │
│  ├─ resource "aws_subnet" "public" (count = 2)
│  │  ├─ Uses: var.public_subnet_cidrs[count.index]
│  │  └─ Creates: Public subnets
│  │
│  ├─ resource "aws_subnet" "private" (count = 2)
│  │  ├─ Uses: var.private_subnet_cidrs[count.index]
│  │  └─ Creates: Private subnets
│  │
│  ├─ resource "aws_internet_gateway" "main"
│  │  ├─ Uses: aws_vpc.main.id
│  │  └─ Creates: IGW
│  │
│  ├─ resource "aws_nat_gateway" "main" (count = 2)
│  │  ├─ Uses: aws_eip.nat[count.index].id
│  │  └─ Creates: NAT Gateway
│  │
│  ├─ resource "aws_route_table" "public"
│  │  ├─ Uses: aws_internet_gateway.main.id
│  │  └─ Routes: 0.0.0.0/0 to IGW
│  │
│  ├─ resource "aws_route_table" "private" (count = 2)
│  │  ├─ Uses: aws_nat_gateway.main[count.index].id
│  │  └─ Routes: 0.0.0.0/0 to NAT
│  │
│  └─ resource "aws_route_table_association"
│     └─ Associates: Subnets with route tables
│
└─ outputs.tf
   │
   ├─ output "vpc_id"
   │  └─ value: aws_vpc.main.id
   │  └─ Used by: security_groups, alb, ecs_service
   │
   ├─ output "public_subnet_ids"
   │  └─ value: aws_subnet.public[*].id
   │  └─ Used by: alb
   │
   ├─ output "private_subnet_ids"
   │  └─ value: aws_subnet.private[*].id
   │  └─ Used by: ecs_service
   │
   └─ output "nat_gateway_ids"
      └─ value: aws_nat_gateway.main[*].id
      └─ Used by: (optional, for reference)
```

---

## Data Flow Example: User Variable → Resource Creation

```
Step 1: User defines in environments/dev/terraform.tfvars
┌─────────────────────────┐
│ project_name = "myapp"  │
│ environment = "dev"     │
│ vpc_cidr = "10.0.0.0/16"│
│ container_image = ...   │
└────────────┬────────────┘

Step 2: Variables.tf receives defaults
┌──────────────────────────────────────┐
│ variable "project_name" { required } │
│ variable "vpc_cidr" { default: ... } │
└────────────┬─────────────────────────┘

Step 3: Values flow to main.tf
┌───────────────────────────────────────────┐
│ module "vpc" {                            │
│   source = "./modules/vpc"                │
│   project_name = var.project_name        │
│   vpc_cidr = var.vpc_cidr                │
│ }                                         │
└────────────┬────────────────────────────┘

Step 4: Module processes with variables.tf
┌─────────────────────────────────────────┐
│ modules/vpc/variables.tf receives:       │
│ - var.project_name = "myapp"           │
│ - var.vpc_cidr = "10.0.0.0/16"         │
└────────────┬────────────────────────────┘

Step 5: Resources created in main.tf
┌──────────────────────────────────────────┐
│ resource "aws_vpc" "main" {              │
│   cidr_block = var.vpc_cidr              │
│   # CREATES: VPC with 10.0.0.0/16       │
│ }                                        │
│ resource "aws_subnet" "public" {         │
│   tags = {                               │
│     Name = "${var.project_name}-..."    │
│     # CREATES: myapp-dev-public-subnet  │
│   }                                      │
│ }                                        │
└────────────┬─────────────────────────────┘

Step 6: Outputs generated
┌──────────────────────────┐
│ output "vpc_id" {        │
│   value = aws_vpc.main.id│
│   # RETURNS: vpc-12345   │
│ }                        │
└────────────┬─────────────┘

Step 7: Results passed to dependent modules
┌──────────────────────────────────────────┐
│ module "security_groups" {               │
│   vpc_id = module.vpc.vpc_id            │
│   # RECEIVES: vpc-12345                 │
│ }                                        │
└──────────────────────────────────────────┘

Step 8: Dependencies resolved, modules created
┌──────────────────────────────────────────┐
│ All dependencies satisfied                │
│ → Create security_groups                │
│ → Create alb                            │
│ → Create ecs_service (final module)     │
│ → Display outputs to user               │
└──────────────────────────────────────────┘
```

---

## Reading Order (How to Learn the Project)

### For Complete Understanding:

1. **Start**: Read [README.md](README.md) - Understand overall goal
2. **Quick Tour**: Read [QUICK_START.md](QUICK_START.md) - See how it works
3. **Architecture**: Read [ARCHITECTURE.md](ARCHITECTURE.md) - Visualize infrastructure
4. **Modules**: Read [MODULES.md](MODULES.md) - Deep dive each module
5. **Examples**: Read [EXAMPLES.md](EXAMPLES.md) - Real use cases
6. **Files**: This document - Understand file dependencies

### For Quick Deployment:

1. **Quick Tour**: [QUICK_START.md](QUICK_START.md)
2. **Update Config**: Edit `environments/dev/terraform.tfvars`
3. **Deploy**: Follow Quick Start commands
4. **Reference**: Consult [README.md](README.md) for troubleshooting

### For Customization:

1. **Target**: Find your use case in [EXAMPLES.md](EXAMPLES.md)
2. **Understand**: Read [MODULES.md](MODULES.md) for relevant module
3. **Implement**: Modify module files according to example
4. **Verify**: Use [ARCHITECTURE.md](ARCHITECTURE.md) to check impact

---

## File Location Reference

```
Ask yourself: "Where do I find information about X?"

Q: How do I deploy this?
A: QUICK_START.md

Q: What files get created?
A: README.md → "Complete Infrastructure Flow" section

Q: How do modules work together?
A: ARCHITECTURE.md → "Terraform Execution Flow" section

Q: What does the VPC module do?
A: MODULES.md → "Module: VPC" section

Q: How do I add a database?
A: EXAMPLES.md → "Example 2: Deploy with Database"

Q: What are all the files for?
A: PROJECT_SUMMARY.md (this document)

Q: I need to understand file dependencies
A: PROJECT_SUMMARY.md → "File-by-File Dependencies" section

Q: How does data flow between modules?
A: ARCHITECTURE.md → "Inter-Module Data Flow" section

Q: What variables can I change?
A: environments/*/terraform.tfvars files

Q: Which module creates security groups?
A: modules/security_groups/

Q: How do I customize the load balancer?
A: MODULES.md → "Module: ALB" → Customization section
```

---

## Checklist: Files to Modify Before First Deploy

```
MUST DO (Required):
☐ Edit: environments/dev/terraform.tfvars
  ☐ Update: container_image
  ☐ Update: project_name (if needed)

SHOULD DO (Recommended):
☐ Read: README.md (first 1000 words)
☐ Run: terraform validate (check syntax)
☐ Run: terraform plan (preview changes)

OPTIONAL (If needed):
☐ Edit: provider.tf (change AWS region)
☐ Edit: terraform.tf (enable S3 backend)
☐ Edit: Makefile (add custom commands)
```

---

## File Size Reference

```
Root configuration files (total ~500 lines):
├─ provider.tf: ~20 lines
├─ variables.tf: ~60 lines
├─ main.tf: ~80 lines
├─ outputs.tf: ~30 lines
├─ terraform.tf: ~15 lines
└─ .gitignore: ~20 lines

Modules (total ~600 lines):
├─ vpc/ (~150 lines)
├─ security_groups/ (~100 lines)
├─ iam/ (~100 lines)
├─ alb/ (~80 lines)
├─ ecs_cluster/ (~80 lines)
└─ ecs_service/ (~150 lines)

Environment configs (total ~50 lines):
├─ environments/dev/terraform.tfvars: ~25 lines
└─ environments/prod/terraform.tfvars: ~25 lines

Documentation (total ~4000+ lines):
├─ README.md: ~800 lines
├─ QUICK_START.md: ~300 lines
├─ MODULES.md: ~1200 lines
├─ ARCHITECTURE.md: ~900 lines
├─ EXAMPLES.md: ~700 lines
└─ PROJECT_SUMMARY.md: ~1000 lines

Other (total ~30 lines):
├─ Makefile: ~30 lines
└─ .gitignore: ~15 lines

TOTAL: 30 files, ~5000+ lines
```

---

**File Dependency Map Created**: May 23, 2024
**For use with**: Terraform >= 1.0, AWS Provider >= 5.0
**Tested on**: macOS, Linux, Windows (WSL)
