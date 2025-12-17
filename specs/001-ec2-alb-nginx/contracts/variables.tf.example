# Terraform Variable Contracts
# EC2 Web Server Infrastructure with ALB
# Feature Branch: 001-ec2-alb-nginx

# This file defines the input variable contract for the infrastructure module.
# All variables include descriptions, types, validation rules, and default values where applicable.

# =============================================================================
# Required Variables
# =============================================================================

variable "aws_region" {
  description = "AWS region for infrastructure deployment. Must be ap-southeast-2 per project requirements."
  type        = string

  validation {
    condition     = var.aws_region == "ap-southeast-2"
    error_message = "AWS region must be ap-southeast-2 per constraint C-002."
  }
}

variable "environment" {
  description = "Deployment environment name. Determines workspace selection and resource tagging. Valid values: dev, staging, prod."
  type        = string

  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "Environment must be one of: dev, staging, prod."
  }
}

# =============================================================================
# Optional Variables - Instance Configuration
# =============================================================================

variable "instance_type" {
  description = "EC2 instance type for web servers. Default t3.micro is suitable for development per FR-010. For production, consider larger instance types based on load testing."
  type        = string
  default     = "t3.micro"

  validation {
    condition     = can(regex("^t3\\.", var.instance_type))
    error_message = "Instance type must be from t3 family for cost optimization."
  }
}

variable "instance_count" {
  description = "Number of EC2 instances to deploy. Fixed at 2 per constraint C-006. This variable exists for documentation purposes and should not be changed."
  type        = number
  default     = 2

  validation {
    condition     = var.instance_count == 2
    error_message = "Instance count must be exactly 2 per constraint C-006."
  }
}

variable "enable_detailed_monitoring" {
  description = "Enable detailed CloudWatch monitoring for EC2 instances. Default false per FR-017 for cost optimization in development."
  type        = bool
  default     = false
}

# =============================================================================
# Optional Variables - Network Configuration
# =============================================================================

variable "availability_zones" {
  description = "List of availability zones for multi-AZ deployment. Must contain exactly 2 AZs in ap-southeast-2 region per FR-001."
  type        = list(string)
  default     = ["ap-southeast-2a", "ap-southeast-2b"]

  validation {
    condition     = length(var.availability_zones) == 2
    error_message = "Exactly 2 availability zones required per FR-001."
  }

  validation {
    condition     = alltrue([for az in var.availability_zones : can(regex("^ap-southeast-2[a-z]$", az))])
    error_message = "All availability zones must be in ap-southeast-2 region."
  }
}

# =============================================================================
# Optional Variables - Load Balancer Configuration
# =============================================================================

variable "alb_internal" {
  description = "Whether the ALB is internal or internet-facing. Default false (internet-facing) per FR-003."
  type        = bool
  default     = false

  validation {
    condition     = var.alb_internal == false
    error_message = "ALB must be internet-facing per FR-003."
  }
}

variable "alb_ssl_policy" {
  description = "ALB SSL security policy. Default ELBSecurityPolicy-TLS13-1-2-2021-06 enforces TLS 1.2+ per FR-004."
  type        = string
  default     = "ELBSecurityPolicy-TLS13-1-2-2021-06"

  validation {
    condition     = can(regex("^ELBSecurityPolicy-TLS", var.alb_ssl_policy))
    error_message = "SSL policy must be a valid ELB security policy."
  }
}

variable "enable_alb_access_logs" {
  description = "Enable ALB access logs to S3. Default false per FR-018 for cost optimization in development."
  type        = bool
  default     = false
}

variable "enable_deletion_protection" {
  description = "Enable deletion protection on ALB. Default false for development environments to allow easy cleanup."
  type        = bool
  default     = false
}

# =============================================================================
# Optional Variables - Health Check Configuration
# =============================================================================

variable "health_check_path" {
  description = "HTTP path for ALB health checks. Default / per FR-009 and assumption A-008."
  type        = string
  default     = "/"

  validation {
    condition     = can(regex("^/", var.health_check_path))
    error_message = "Health check path must start with /."
  }
}

variable "health_check_interval" {
  description = "Health check interval in seconds. Default 30 per FR-009. Valid range 5-300 seconds."
  type        = number
  default     = 30

  validation {
    condition     = var.health_check_interval >= 5 && var.health_check_interval <= 300
    error_message = "Health check interval must be between 5 and 300 seconds."
  }
}

variable "health_check_timeout" {
  description = "Health check timeout in seconds. Default 5 per FR-009. Must be less than health_check_interval."
  type        = number
  default     = 5

  validation {
    condition     = var.health_check_timeout >= 2 && var.health_check_timeout <= 120
    error_message = "Health check timeout must be between 2 and 120 seconds."
  }
}

variable "health_check_healthy_threshold" {
  description = "Number of consecutive successful health checks before marking instance healthy. Default 2 per FR-009."
  type        = number
  default     = 2

  validation {
    condition     = var.health_check_healthy_threshold >= 2 && var.health_check_healthy_threshold <= 10
    error_message = "Healthy threshold must be between 2 and 10."
  }
}

variable "health_check_unhealthy_threshold" {
  description = "Number of consecutive failed health checks before marking instance unhealthy. Default 2 per FR-009."
  type        = number
  default     = 2

  validation {
    condition     = var.health_check_unhealthy_threshold >= 2 && var.health_check_unhealthy_threshold <= 10
    error_message = "Unhealthy threshold must be between 2 and 10."
  }
}

variable "deregistration_delay" {
  description = "Time in seconds for connection draining during target deregistration. Default 30 per FR-013. Valid range 0-3600 seconds."
  type        = number
  default     = 30

  validation {
    condition     = var.deregistration_delay >= 0 && var.deregistration_delay <= 3600
    error_message = "Deregistration delay must be between 0 and 3600 seconds."
  }
}

# =============================================================================
# Optional Variables - Tagging
# =============================================================================

variable "common_tags" {
  description = "Common tags to apply to all resources. These are merged with default tags (Environment, ManagedBy, Application)."
  type        = map(string)
  default     = {}

  validation {
    condition     = !contains(keys(var.common_tags), "ManagedBy")
    error_message = "ManagedBy tag is reserved and automatically set to 'Terraform'."
  }
}

variable "project_name" {
  description = "Project name for resource naming and tagging. Used as prefix for resource names."
  type        = string
  default     = "ec2-web"

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]*$", var.project_name))
    error_message = "Project name must start with a lowercase letter and contain only lowercase letters, numbers, and hyphens."
  }
}

# =============================================================================
# Optional Variables - Certificate Configuration
# =============================================================================

variable "certificate_common_name" {
  description = "Common name (CN) for self-signed SSL certificate. Default alb.example.com. For production, use ACM certificate with valid domain."
  type        = string
  default     = "alb.example.com"

  validation {
    condition     = can(regex("^[a-z0-9.-]+\\.[a-z]{2,}$", var.certificate_common_name))
    error_message = "Certificate common name must be a valid domain format."
  }
}

variable "certificate_validity_hours" {
  description = "Validity period in hours for self-signed certificate. Default 8760 (1 year). For production, use ACM certificates with auto-renewal."
  type        = number
  default     = 8760

  validation {
    condition     = var.certificate_validity_hours >= 24 && var.certificate_validity_hours <= 87600
    error_message = "Certificate validity must be between 24 hours (1 day) and 87600 hours (10 years)."
  }
}

# =============================================================================
# Variable Relationships and Cross-Validation
# =============================================================================

# Note: Cross-variable validation (e.g., health_check_timeout < health_check_interval)
# should be performed in locals or precondition blocks within resource definitions.
# Terraform variable validation blocks can only reference the variable being validated.
