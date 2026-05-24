variable "project_name" {
  description = "Project name to be used as a prefix for resources"
  type        = string
}

variable "environment" {
  description = "Environment name (dev, staging, prod)"
  type        = string
}

variable "vpc_id" {
  description = "VPC ID where security groups will be created"
  type        = string
}

variable "alb_ingress_port" {
  description = "Port for ALB ingress (typically 80 or 443)"
  type        = number
  default     = 80
}

variable "container_port" {
  description = "Container port for ECS tasks"
  type        = number
  default     = 8080
}

variable "tags" {
  description = "Common tags for all resources"
  type        = map(string)
  default     = {}
}
