# Terraform Contracts: EC2 Web Server Infrastructure with ALB

**Feature Branch**: `001-ec2-alb-nginx`
**Date**: 2025-12-17
**Phase**: 1 - Design & Contracts

## Overview

This directory contains the interface contracts for the Terraform infrastructure module. These contracts define the inputs (variables) and outputs that the module accepts and provides, serving as the API specification for infrastructure consumers.

## Contract Files

### variables.tf

Defines all input variables accepted by the infrastructure module, including:

- **Required Variables**: Must be provided by the caller (aws_region, environment)
- **Optional Variables**: Have sensible defaults aligned with specification requirements
- **Validation Rules**: Enforce constraints and prevent invalid configurations
- **Documentation**: Comprehensive descriptions for each variable

**Usage**: Infrastructure consumers reference this file to understand what inputs they can provide and what constraints exist.

### outputs.tf

Defines all output values exported by the infrastructure module, including:

- **Resource Identifiers**: IDs, ARNs, and names of created resources
- **Network Information**: DNS names, IP addresses, and connectivity details
- **Security Information**: Security group IDs and certificate ARNs
- **Operational Metadata**: Deployment information and compliance summaries

**Usage**: Downstream systems, monitoring tools, and users reference these outputs to interact with the deployed infrastructure.

## Contract Design Principles

### 1. Explicit Over Implicit

All variables have explicit types and validation rules. No implicit type coercion or ambiguous configurations.

```hcl
# Good: Explicit type and validation
variable "environment" {
  type = string
  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "Environment must be one of: dev, staging, prod."
  }
}

# Bad: Implicit type, no validation
variable "environment" {}
```

### 2. Fail Fast with Validation

Variables include validation rules that catch configuration errors during `terraform plan`, before any resources are created.

```hcl
variable "aws_region" {
  type = string
  validation {
    condition     = var.aws_region == "ap-southeast-2"
    error_message = "AWS region must be ap-southeast-2 per constraint C-002."
  }
}
```

### 3. Documentation as Code

Every variable and output includes comprehensive descriptions explaining:
- **Purpose**: What the variable/output is for
- **Constraints**: What values are valid and why
- **Requirements**: References to specification requirements (e.g., FR-010)
- **Usage**: How to use the value in downstream systems

### 4. Secure by Default

Security-related variables default to secure configurations:
- IMDSv2 enforcement: Always enabled
- Public IPs: Always disabled
- TLS version: 1.2+ enforced
- Access logs: Disabled in dev, but easily enabled for production

### 5. Environment Awareness

Configuration variables account for environment differences:
- Development: Cost-optimized defaults (basic monitoring, no access logs)
- Production: Security-focused (can enable detailed monitoring, access logs)

## Variable Categories

### Required Variables

These must be provided by the caller. No defaults exist.

| Variable | Type | Purpose |
|----------|------|---------|
| aws_region | string | Target AWS region (must be ap-southeast-2) |
| environment | string | Environment name (dev/staging/prod) |

### Infrastructure Configuration

Control core infrastructure settings.

| Variable | Default | Purpose |
|----------|---------|---------|
| instance_type | t3.micro | EC2 instance type |
| instance_count | 2 | Number of EC2 instances (fixed per spec) |
| availability_zones | ["ap-southeast-2a", "ap-southeast-2b"] | Deployment AZs |

### Load Balancer Configuration

Control ALB behavior and security.

| Variable | Default | Purpose |
|----------|---------|---------|
| alb_internal | false | Internet-facing vs internal |
| alb_ssl_policy | ELBSecurityPolicy-TLS13-1-2-2021-06 | TLS security policy |
| enable_deletion_protection | false | Prevent accidental ALB deletion |
| enable_alb_access_logs | false | Enable S3 access logging |

### Health Check Configuration

Fine-tune health check behavior per FR-009.

| Variable | Default | Purpose |
|----------|---------|---------|
| health_check_path | / | HTTP path for health checks |
| health_check_interval | 30 | Interval between checks (seconds) |
| health_check_timeout | 5 | Health check timeout (seconds) |
| health_check_healthy_threshold | 2 | Consecutive successes for healthy |
| health_check_unhealthy_threshold | 2 | Consecutive failures for unhealthy |
| deregistration_delay | 30 | Connection draining timeout (seconds) |

### Certificate Configuration

Control SSL certificate generation.

| Variable | Default | Purpose |
|----------|---------|---------|
| certificate_common_name | alb.example.com | CN for self-signed certificate |
| certificate_validity_hours | 8760 | Certificate validity (1 year) |

### Tagging and Naming

Control resource naming and tagging.

| Variable | Default | Purpose |
|----------|---------|---------|
| project_name | ec2-web | Prefix for resource names |
| common_tags | {} | Additional tags for all resources |

## Output Categories

### Access and Connectivity

Primary endpoints for accessing the infrastructure.

| Output | Purpose |
|--------|---------|
| access_url | Complete HTTPS URL for web application |
| alb_dns_name | ALB DNS name (without https:// prefix) |
| alb_zone_id | Route53 zone ID for alias records |

### Resource Identifiers

IDs and ARNs for resource management.

| Output | Purpose |
|--------|---------|
| alb_arn | ALB ARN for monitoring and policies |
| target_group_arn | Target group ARN for additional targets |
| instance_ids | EC2 instance IDs for management |
| security_group_alb_id | ALB security group ID |
| security_group_ec2_id | EC2 security group ID |
| certificate_arn | ACM certificate ARN |

### Operational Information

Data for troubleshooting and monitoring.

| Output | Purpose |
|--------|---------|
| instance_private_ips | Private IPs for debugging |
| instance_availability_zones | Verify multi-AZ deployment |
| instance_ami_id | Track AMI version |
| compliance_summary | Configuration compliance status |
| deployment_metadata | Deployment tracking information |

### Testing and Validation

URLs and data for testing acceptance scenarios.

| Output | Purpose |
|--------|---------|
| testing_validation_urls | Endpoints for functional testing |
| estimated_monthly_cost | Cost tracking and optimization |

## Usage Examples

### Example 1: Minimal Configuration (Development)

```hcl
module "ec2_web_infrastructure" {
  source = "./terraform"

  # Required variables
  aws_region  = "ap-southeast-2"
  environment = "dev"

  # All other variables use defaults optimized for development
}

# Access the application
output "app_url" {
  value = module.ec2_web_infrastructure.access_url
}
```

### Example 2: Production Configuration

```hcl
module "ec2_web_infrastructure" {
  source = "./terraform"

  # Required variables
  aws_region  = "ap-southeast-2"
  environment = "prod"

  # Production overrides
  enable_deletion_protection = true  # Prevent accidental deletion
  enable_alb_access_logs    = true   # Enable access logging
  enable_detailed_monitoring = true  # Detailed CloudWatch metrics

  # Custom tagging
  common_tags = {
    Owner       = "platform-team"
    CostCenter  = "infrastructure"
    Compliance  = "pci-dss"
  }
}
```

### Example 3: Custom Health Check Configuration

```hcl
module "ec2_web_infrastructure" {
  source = "./terraform"

  aws_region  = "ap-southeast-2"
  environment = "staging"

  # More aggressive health checking
  health_check_interval            = 15  # Check every 15 seconds
  health_check_timeout             = 3   # 3 second timeout
  health_check_healthy_threshold   = 3   # 3 consecutive successes
  health_check_unhealthy_threshold = 2   # 2 consecutive failures
  deregistration_delay             = 60  # 60 second draining
}
```

### Example 4: Accessing Outputs

```hcl
# After deploying the module, access outputs:

# Get the application URL
output "application_url" {
  value       = module.ec2_web_infrastructure.access_url
  description = "Access the application at this URL"
}

# Get instance IDs for monitoring
output "instances_to_monitor" {
  value = module.ec2_web_infrastructure.instance_ids
}

# Verify multi-AZ deployment
output "deployment_zones" {
  value = module.ec2_web_infrastructure.instance_availability_zones
}

# Check compliance status
output "security_compliance" {
  value = module.ec2_web_infrastructure.compliance_summary
}
```

## Variable Validation Rules

### Cross-Variable Validation

Some validations require checking relationships between multiple variables. These are implemented in resource `lifecycle` blocks with `precondition`:

```hcl
# Example: Health check timeout must be less than interval
resource "aws_lb_target_group" "web" {
  # ... other configuration ...

  lifecycle {
    precondition {
      condition     = var.health_check_timeout < var.health_check_interval
      error_message = "health_check_timeout must be less than health_check_interval."
    }
  }
}
```

### Region-Specific Validation

```hcl
# Availability zones must exist in the specified region
validation {
  condition = alltrue([
    for az in var.availability_zones :
    can(regex("^${var.aws_region}[a-z]$", az))
  ])
  error_message = "All availability zones must be in the specified AWS region."
}
```

### Type Constraints

```hcl
# Instance type must be from t3 family
validation {
  condition     = can(regex("^t3\\.", var.instance_type))
  error_message = "Instance type must be from t3 family for cost optimization."
}
```

## Security Considerations

### Sensitive Variables

Currently, this infrastructure does not require sensitive input variables:
- AWS credentials: Provided by HCP Terraform workspace variable sets
- Certificate private key: Generated automatically by Terraform
- No application secrets or passwords required

### Sensitive Outputs

No outputs are marked as `sensitive = true` because:
- Resource IDs and ARNs are not sensitive
- Certificate ARNs are public identifiers
- Private keys are never exposed as outputs

### Least Privilege Defaults

All security-related variables default to most secure configuration:
- `alb_internal = false` (but security groups restrict access)
- IMDSv2 enforcement: Always enabled (not configurable)
- Public IPs: Always disabled (not configurable)
- TLS 1.2+: Always enforced via SSL policy

## Extending the Contracts

### Adding New Variables

When adding new variables, follow this template:

```hcl
variable "new_variable_name" {
  description = "Comprehensive description including purpose, constraints, and specification references."
  type        = string  # or appropriate type
  default     = "sensible-default"  # Optional

  validation {
    condition     = <validation-expression>
    error_message = "Clear error message explaining what's wrong and what's expected."
  }
}
```

### Adding New Outputs

When adding new outputs, follow this template:

```hcl
output "new_output_name" {
  description = "Comprehensive description including purpose, usage examples, and downstream consumers."
  value       = <resource-reference>
  sensitive   = false  # Or true if contains secrets
}
```

## Testing Contracts

### Validation Testing

Test variable validation rules by providing invalid values:

```bash
# Test invalid region
terraform plan -var="aws_region=us-east-1"
# Expected: Error with validation message

# Test invalid environment
terraform plan -var="environment=production"
# Expected: Error (must be dev/staging/prod)

# Test invalid instance count
terraform plan -var="instance_count=3"
# Expected: Error (must be exactly 2)
```

### Output Testing

Verify outputs after deployment:

```bash
# Get all outputs
terraform output

# Get specific output
terraform output access_url

# Get output in JSON format
terraform output -json compliance_summary
```

## Relationship to Specification

Every variable and output maps to specific requirements:

| Specification Ref | Variable/Output | Purpose |
|------------------|----------------|---------|
| FR-001 | availability_zones, instance_count | 2 instances across 2 AZs |
| FR-002 | N/A (uses data source) | Default VPC usage |
| FR-003, FR-004 | alb_internal, alb_ssl_policy | ALB HTTPS configuration |
| FR-009 | health_check_* variables | Health check parameters |
| FR-010 | instance_type | t3.micro cost optimization |
| FR-011 | N/A (hardcoded in resource) | IMDSv2 enforcement |
| FR-012 | N/A (hardcoded in resource) | No public IPs |
| FR-013 | deregistration_delay | 30s connection draining |
| FR-017 | enable_detailed_monitoring | Basic monitoring default |
| FR-018 | enable_alb_access_logs | Access logs disabled in dev |
| C-002 | aws_region validation | ap-southeast-2 required |
| C-004 | N/A (workspace config) | sandbox_ec2demo-iac-agent |
| C-005 | instance_type validation | t3.micro required |
| C-006 | instance_count validation | Exactly 2 instances |

## Version Compatibility

- **Terraform Version**: >= 1.5.0 (for validation features)
- **AWS Provider**: ~> 5.0 (latest stable)
- **TLS Provider**: ~> 4.0 (for certificate generation)

## Change Management

When modifying contracts:

1. **Document Breaking Changes**: Variable renames, type changes, or removed defaults
2. **Version Bump**: Update specification version in deployment_metadata output
3. **Migration Guide**: Provide upgrade instructions for existing deployments
4. **Backward Compatibility**: Use variable defaults to maintain compatibility when possible

## Support and Feedback

For questions about these contracts:
- **Feature Branch**: 001-ec2-alb-nginx
- **Specification**: /workspace/specs/001-ec2-alb-nginx/spec.md
- **Data Model**: /workspace/specs/001-ec2-alb-nginx/data-model.md
- **Research**: /workspace/specs/001-ec2-alb-nginx/research.md

---

**Contract Version**: 1.0
**Last Updated**: 2025-12-17
**Next Document**: quickstart.md (Deployment instructions)

<!-- BEGIN_TF_DOCS -->
## Requirements

No requirements.

## Providers

No providers.

## Modules

No modules.

## Resources

No resources.

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| <a name="input_alb_internal"></a> [alb\_internal](#input\_alb\_internal) | Whether the ALB is internal or internet-facing. Default false (internet-facing) per FR-003. | `bool` | `false` | no |
| <a name="input_alb_ssl_policy"></a> [alb\_ssl\_policy](#input\_alb\_ssl\_policy) | ALB SSL security policy. Default ELBSecurityPolicy-TLS13-1-2-2021-06 enforces TLS 1.2+ per FR-004. | `string` | `"ELBSecurityPolicy-TLS13-1-2-2021-06"` | no |
| <a name="input_availability_zones"></a> [availability\_zones](#input\_availability\_zones) | List of availability zones for multi-AZ deployment. Must contain exactly 2 AZs in ap-southeast-2 region per FR-001. | `list(string)` | <pre>[<br/>  "ap-southeast-2a",<br/>  "ap-southeast-2b"<br/>]</pre> | no |
| <a name="input_aws_region"></a> [aws\_region](#input\_aws\_region) | AWS region for infrastructure deployment. Must be ap-southeast-2 per project requirements. | `string` | n/a | yes |
| <a name="input_certificate_common_name"></a> [certificate\_common\_name](#input\_certificate\_common\_name) | Common name (CN) for self-signed SSL certificate. Default alb.example.com. For production, use ACM certificate with valid domain. | `string` | `"alb.example.com"` | no |
| <a name="input_certificate_validity_hours"></a> [certificate\_validity\_hours](#input\_certificate\_validity\_hours) | Validity period in hours for self-signed certificate. Default 8760 (1 year). For production, use ACM certificates with auto-renewal. | `number` | `8760` | no |
| <a name="input_common_tags"></a> [common\_tags](#input\_common\_tags) | Common tags to apply to all resources. These are merged with default tags (Environment, ManagedBy, Application). | `map(string)` | `{}` | no |
| <a name="input_deregistration_delay"></a> [deregistration\_delay](#input\_deregistration\_delay) | Time in seconds for connection draining during target deregistration. Default 30 per FR-013. Valid range 0-3600 seconds. | `number` | `30` | no |
| <a name="input_enable_alb_access_logs"></a> [enable\_alb\_access\_logs](#input\_enable\_alb\_access\_logs) | Enable ALB access logs to S3. Default false per FR-018 for cost optimization in development. | `bool` | `false` | no |
| <a name="input_enable_deletion_protection"></a> [enable\_deletion\_protection](#input\_enable\_deletion\_protection) | Enable deletion protection on ALB. Default false for development environments to allow easy cleanup. | `bool` | `false` | no |
| <a name="input_enable_detailed_monitoring"></a> [enable\_detailed\_monitoring](#input\_enable\_detailed\_monitoring) | Enable detailed CloudWatch monitoring for EC2 instances. Default false per FR-017 for cost optimization in development. | `bool` | `false` | no |
| <a name="input_environment"></a> [environment](#input\_environment) | Deployment environment name. Determines workspace selection and resource tagging. Valid values: dev, staging, prod. | `string` | n/a | yes |
| <a name="input_health_check_healthy_threshold"></a> [health\_check\_healthy\_threshold](#input\_health\_check\_healthy\_threshold) | Number of consecutive successful health checks before marking instance healthy. Default 2 per FR-009. | `number` | `2` | no |
| <a name="input_health_check_interval"></a> [health\_check\_interval](#input\_health\_check\_interval) | Health check interval in seconds. Default 30 per FR-009. Valid range 5-300 seconds. | `number` | `30` | no |
| <a name="input_health_check_path"></a> [health\_check\_path](#input\_health\_check\_path) | HTTP path for ALB health checks. Default / per FR-009 and assumption A-008. | `string` | `"/"` | no |
| <a name="input_health_check_timeout"></a> [health\_check\_timeout](#input\_health\_check\_timeout) | Health check timeout in seconds. Default 5 per FR-009. Must be less than health\_check\_interval. | `number` | `5` | no |
| <a name="input_health_check_unhealthy_threshold"></a> [health\_check\_unhealthy\_threshold](#input\_health\_check\_unhealthy\_threshold) | Number of consecutive failed health checks before marking instance unhealthy. Default 2 per FR-009. | `number` | `2` | no |
| <a name="input_instance_count"></a> [instance\_count](#input\_instance\_count) | Number of EC2 instances to deploy. Fixed at 2 per constraint C-006. This variable exists for documentation purposes and should not be changed. | `number` | `2` | no |
| <a name="input_instance_type"></a> [instance\_type](#input\_instance\_type) | EC2 instance type for web servers. Default t3.micro is suitable for development per FR-010. For production, consider larger instance types based on load testing. | `string` | `"t3.micro"` | no |
| <a name="input_project_name"></a> [project\_name](#input\_project\_name) | Project name for resource naming and tagging. Used as prefix for resource names. | `string` | `"ec2-web"` | no |

## Outputs

| Name | Description |
|------|-------------|
| <a name="output_access_url"></a> [access\_url](#output\_access\_url) | Complete HTTPS URL for accessing the web application. This is a convenience output combining https:// prefix with ALB DNS name. Share this URL with users for testing. |
| <a name="output_alb_arn"></a> [alb\_arn](#output\_alb\_arn) | Amazon Resource Name (ARN) of the Application Load Balancer. Use this for CloudWatch monitoring, IAM policies, or WAF integration (WAF currently out of scope per OS-005). |
| <a name="output_alb_dns_name"></a> [alb\_dns\_name](#output\_alb\_dns\_name) | Public DNS name of the Application Load Balancer. Use this URL to access the web application via HTTPS (https://<dns-name>). This is the primary endpoint for end users per User Story 1. |
| <a name="output_alb_zone_id"></a> [alb\_zone\_id](#output\_alb\_zone\_id) | Route53 zone ID of the Application Load Balancer. Use this for creating Route53 alias records in future DNS configuration. Useful for custom domain setup (currently out of scope per OS-003). |
| <a name="output_certificate_arn"></a> [certificate\_arn](#output\_certificate\_arn) | ARN of the SSL/TLS certificate imported into AWS Certificate Manager. This is a self-signed certificate for development per assumption A-003. For production, replace with ACM-issued certificate with proper domain validation. |
| <a name="output_certificate_expiration"></a> [certificate\_expiration](#output\_certificate\_expiration) | Expiration timestamp of the SSL certificate. Self-signed certificates have 1-year validity per research.md. Monitor this for certificate renewal in development environments. |
| <a name="output_cloudwatch_log_group_name"></a> [cloudwatch\_log\_group\_name](#output\_cloudwatch\_log\_group\_name) | Name of CloudWatch log group for ALB access logs (if enabled). Currently disabled per FR-018 for cost optimization. To enable, set enable\_alb\_access\_logs variable to true. |
| <a name="output_compliance_summary"></a> [compliance\_summary](#output\_compliance\_summary) | Summary of key compliance and configuration settings for audit and documentation purposes. |
| <a name="output_deployment_metadata"></a> [deployment\_metadata](#output\_deployment\_metadata) | Metadata about the deployment for operational tracking and troubleshooting. |
| <a name="output_estimated_monthly_cost"></a> [estimated\_monthly\_cost](#output\_estimated\_monthly\_cost) | Estimated monthly cost in USD for infrastructure components. Based on ap-southeast-2 pricing as of 2025-12-17. Actual costs may vary based on data transfer and usage patterns. Target: <$50/month per SC-008. |
| <a name="output_instance_ami_id"></a> [instance\_ami\_id](#output\_instance\_ami\_id) | Amazon Machine Image (AMI) ID used for EC2 instances. This is the latest Amazon Linux 2023 AMI at deployment time per FR-011. Document this for change tracking and rollback scenarios. |
| <a name="output_instance_availability_zones"></a> [instance\_availability\_zones](#output\_instance\_availability\_zones) | List of availability zones where EC2 instances are deployed. Verify multi-AZ deployment per FR-001. Expected values: ap-southeast-2a, ap-southeast-2b. |
| <a name="output_instance_ids"></a> [instance\_ids](#output\_instance\_ids) | List of EC2 instance IDs for the web servers. Use these IDs for AWS CLI operations, Systems Manager access, or troubleshooting via EC2 console. Order matches availability zone ordering. |
| <a name="output_instance_private_ips"></a> [instance\_private\_ips](#output\_instance\_private\_ips) | List of private IP addresses for EC2 instances. These IPs are only accessible within the VPC. Useful for direct debugging or VPN-based troubleshooting (instances have no public IPs per FR-012). |
| <a name="output_security_group_alb_id"></a> [security\_group\_alb\_id](#output\_security\_group\_alb\_id) | ID of the security group attached to the Application Load Balancer. Rules: Allow inbound 443 (HTTPS) and 80 (HTTP) from internet, outbound 80 to EC2 security group per FR-008. |
| <a name="output_security_group_alb_name"></a> [security\_group\_alb\_name](#output\_security\_group\_alb\_name) | Name of the ALB security group. Useful for AWS console search and documentation. |
| <a name="output_security_group_ec2_id"></a> [security\_group\_ec2\_id](#output\_security\_group\_ec2\_id) | ID of the security group attached to EC2 instances. Rules: Allow inbound 80 (HTTP) from ALB security group only, outbound 443 (HTTPS) for package installation per FR-007. |
| <a name="output_security_group_ec2_name"></a> [security\_group\_ec2\_name](#output\_security\_group\_ec2\_name) | Name of the EC2 security group. Useful for AWS console search and documentation. |
| <a name="output_subnet_ids"></a> [subnet\_ids](#output\_subnet\_ids) | List of subnet IDs in default VPC used for infrastructure deployment. These subnets span two availability zones per FR-001. Subnets are pre-existing and not managed by this configuration. |
| <a name="output_target_group_arn"></a> [target\_group\_arn](#output\_target\_group\_arn) | ARN of the ALB target group. Use this for registering additional targets or integrating with auto-scaling groups in future enhancements (ASG currently out of scope per OS-002). |
| <a name="output_target_group_name"></a> [target\_group\_name](#output\_target\_group\_name) | Name of the ALB target group. Useful for CloudWatch metrics queries and AWS CLI operations. |
| <a name="output_testing_validation_urls"></a> [testing\_validation\_urls](#output\_testing\_validation\_urls) | URLs and endpoints for testing and validation per acceptance scenarios in spec.md. Use these for functional testing after deployment. |
| <a name="output_vpc_id"></a> [vpc\_id](#output\_vpc\_id) | ID of the default VPC used for infrastructure deployment per constraint C-001. This VPC is pre-existing and not managed by this Terraform configuration. |
<!-- END_TF_DOCS -->
