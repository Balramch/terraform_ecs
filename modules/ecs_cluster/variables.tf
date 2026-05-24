variable "project_name" {
  description = "Project name to be used as a prefix for resources"
  type        = string
}

variable "environment" {
  description = "Environment name (dev, staging, prod)"
  type        = string
}

variable "cluster_capacity_providers" {
  description = "List of capacity providers (FARGATE, FARGATE_SPOT, ASG)"
  type        = list(string)
  default     = ["FARGATE", "FARGATE_SPOT"]
}

variable "tags" {
  description = "Common tags for all resources"
  type        = map(string)
  default     = {}
}
