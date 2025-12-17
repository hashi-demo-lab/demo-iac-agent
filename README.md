# ai-iac-consumer-template
<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
|------|---------|
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.5.0 |
| <a name="requirement_aws"></a> [aws](#requirement\_aws) | 6.26.0 |
| <a name="requirement_tls"></a> [tls](#requirement\_tls) | ~> 4.0 |

## Providers

| Name | Version |
|------|---------|
| <a name="provider_aws"></a> [aws](#provider\_aws) | 6.26.0 |
| <a name="provider_tls"></a> [tls](#provider\_tls) | 4.1.0 |

## Modules

| Name | Source | Version |
|------|--------|---------|
| <a name="module_alb"></a> [alb](#module\_alb) | app.terraform.io/hashi-demos-apj/alb/aws | 10.1.0 |
| <a name="module_ec2_sg"></a> [ec2\_sg](#module\_ec2\_sg) | app.terraform.io/hashi-demos-apj/security-group/aws | 5.3.1 |
| <a name="module_ec2_web"></a> [ec2\_web](#module\_ec2\_web) | app.terraform.io/hashi-demos-apj/ec2-instance/aws | 6.1.4 |

## Resources

| Name | Type |
|------|------|
| [aws_acm_certificate.alb_cert](https://registry.terraform.io/providers/hashicorp/aws/6.26.0/docs/resources/acm_certificate) | resource |
| [tls_private_key.alb_cert](https://registry.terraform.io/providers/hashicorp/tls/latest/docs/resources/private_key) | resource |
| [tls_self_signed_cert.alb_cert](https://registry.terraform.io/providers/hashicorp/tls/latest/docs/resources/self_signed_cert) | resource |
| [aws_subnets.default](https://registry.terraform.io/providers/hashicorp/aws/6.26.0/docs/data-sources/subnets) | data source |
| [aws_vpc.default](https://registry.terraform.io/providers/hashicorp/aws/6.26.0/docs/data-sources/vpc) | data source |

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
| <a name="output_access_url"></a> [access\_url](#output\_access\_url) | Complete HTTPS URL for accessing the web application. |
| <a name="output_alb_arn"></a> [alb\_arn](#output\_alb\_arn) | Amazon Resource Name (ARN) of the Application Load Balancer. |
| <a name="output_alb_dns_name"></a> [alb\_dns\_name](#output\_alb\_dns\_name) | Public DNS name of the Application Load Balancer. Use this URL to access the web application via HTTPS. |
| <a name="output_alb_zone_id"></a> [alb\_zone\_id](#output\_alb\_zone\_id) | Route53 zone ID of the Application Load Balancer for DNS alias records. |
| <a name="output_certificate_arn"></a> [certificate\_arn](#output\_certificate\_arn) | ARN of the SSL/TLS certificate imported into AWS Certificate Manager. |
| <a name="output_compliance_summary"></a> [compliance\_summary](#output\_compliance\_summary) | Summary of key compliance and configuration settings. |
| <a name="output_deployment_metadata"></a> [deployment\_metadata](#output\_deployment\_metadata) | Metadata about the deployment for operational tracking. |
| <a name="output_estimated_monthly_cost"></a> [estimated\_monthly\_cost](#output\_estimated\_monthly\_cost) | Estimated monthly cost in USD for infrastructure components. |
| <a name="output_instance_availability_zones"></a> [instance\_availability\_zones](#output\_instance\_availability\_zones) | List of availability zones where EC2 instances are deployed. |
| <a name="output_instance_ids"></a> [instance\_ids](#output\_instance\_ids) | List of EC2 instance IDs for the web servers. |
| <a name="output_instance_private_ips"></a> [instance\_private\_ips](#output\_instance\_private\_ips) | List of private IP addresses for EC2 instances. |
| <a name="output_security_group_alb_id"></a> [security\_group\_alb\_id](#output\_security\_group\_alb\_id) | ID of the security group attached to the Application Load Balancer. |
| <a name="output_security_group_ec2_id"></a> [security\_group\_ec2\_id](#output\_security\_group\_ec2\_id) | ID of the security group attached to EC2 instances. |
| <a name="output_subnet_ids"></a> [subnet\_ids](#output\_subnet\_ids) | List of subnet IDs in default VPC used for infrastructure deployment. |
| <a name="output_target_group_arns"></a> [target\_group\_arns](#output\_target\_group\_arns) | Map of target group ARNs created by the ALB module. |
| <a name="output_testing_validation_urls"></a> [testing\_validation\_urls](#output\_testing\_validation\_urls) | URLs and endpoints for testing and validation. |
| <a name="output_vpc_id"></a> [vpc\_id](#output\_vpc\_id) | ID of the default VPC used for infrastructure deployment. |
<!-- END_TF_DOCS -->
