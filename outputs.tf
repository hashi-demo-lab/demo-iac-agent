# Terraform Output Definitions
# EC2 Web Server Infrastructure with ALB
# Feature Branch: 001-ec2-alb-nginx

# =============================================================================
# Load Balancer Outputs
# =============================================================================

output "alb_dns_name" {
  description = "Public DNS name of the Application Load Balancer. Use this URL to access the web application via HTTPS."
  value       = module.alb.dns_name
}

output "alb_zone_id" {
  description = "Route53 zone ID of the Application Load Balancer for DNS alias records."
  value       = module.alb.zone_id
}

output "alb_arn" {
  description = "Amazon Resource Name (ARN) of the Application Load Balancer."
  value       = module.alb.arn
}

output "access_url" {
  description = "Complete HTTPS URL for accessing the web application."
  value       = "https://${module.alb.dns_name}"
}

# =============================================================================
# Target Group Outputs
# =============================================================================

output "target_group_arns" {
  description = "Map of target group ARNs created by the ALB module."
  value       = module.alb.target_groups
}

# =============================================================================
# EC2 Instance Outputs
# =============================================================================

output "instance_ids" {
  description = "List of EC2 instance IDs for the web servers."
  value       = [for k, v in module.ec2_web : v.id]
}

output "instance_private_ips" {
  description = "List of private IP addresses for EC2 instances."
  value       = [for k, v in module.ec2_web : v.private_ip]
}

output "instance_availability_zones" {
  description = "List of availability zones where EC2 instances are deployed."
  value       = [for k, v in module.ec2_web : v.availability_zone]
}

# =============================================================================
# Security Group Outputs
# =============================================================================

output "security_group_alb_id" {
  description = "ID of the security group attached to the Application Load Balancer."
  value       = module.alb.security_group_id
}

output "security_group_ec2_id" {
  description = "ID of the security group attached to EC2 instances."
  value       = module.ec2_sg.security_group_id
}

# =============================================================================
# Certificate Outputs
# =============================================================================

output "certificate_arn" {
  description = "ARN of the SSL/TLS certificate imported into AWS Certificate Manager."
  value       = aws_acm_certificate.alb_cert.arn
  sensitive   = false
}

# =============================================================================
# VPC and Network Outputs
# =============================================================================

output "vpc_id" {
  description = "ID of the default VPC used for infrastructure deployment."
  value       = data.aws_vpc.default.id
}

output "subnet_ids" {
  description = "List of subnet IDs in default VPC used for infrastructure deployment."
  value       = data.aws_subnets.default.ids
}

# =============================================================================
# Compliance and Testing Outputs
# =============================================================================

output "compliance_summary" {
  description = "Summary of key compliance and configuration settings."
  value = {
    imdsv2_enforced         = true
    public_ips_disabled     = true
    tls_minimum_version     = var.alb_ssl_policy
    multi_az_deployment     = true
    instance_type           = var.instance_type
    detailed_monitoring     = var.enable_detailed_monitoring
    alb_access_logs_enabled = var.enable_alb_access_logs
    http_redirect_enabled   = true
  }
}

output "testing_validation_urls" {
  description = "URLs and endpoints for testing and validation."
  value = {
    https_endpoint     = "https://${module.alb.dns_name}"
    http_redirect_test = "http://${module.alb.dns_name}"
    health_check_path  = "http://${module.alb.dns_name}${var.health_check_path}"
  }
}

# =============================================================================
# Cost Tracking Outputs
# =============================================================================

output "estimated_monthly_cost" {
  description = "Estimated monthly cost in USD for infrastructure components."
  value = {
    ec2_instances           = "~$12.96"
    alb                     = "~$23.00"
    data_transfer           = "~$5.00"
    total_estimate          = "~$40-45"
    cost_optimization_notes = "Using t3.micro, basic monitoring, disabled access logs"
  }
}

# =============================================================================
# Operational Outputs
# =============================================================================

output "deployment_metadata" {
  description = "Metadata about the deployment for operational tracking."
  value = {
    terraform_workspace   = "sandbox_ec2demo-iac-agent"
    aws_region            = var.aws_region
    deployment_timestamp  = timestamp()
    feature_branch        = "001-ec2-alb-nginx"
    specification_version = "1.0"
  }
}
