# Quick Start Guide: EC2 Web Server Infrastructure with ALB

**Feature Branch**: `001-ec2-alb-nginx`
**Date**: 2025-12-17
**Deployment Time**: ~10 minutes
**Cost**: ~$40-45/month (development environment)

## Overview

This guide walks you through deploying a highly available EC2-based web infrastructure with Application Load Balancer in AWS. The infrastructure consists of 2 Nginx web servers across 2 availability zones, fronted by an HTTPS-enabled ALB.

## Prerequisites

Before you begin, ensure you have:

### 1. HCP Terraform Access

- **Organization**: hashi-demos-apj
- **Project**: sandbox
- **Workspace**: sandbox_ec2demo-iac-agent
- **Access Level**: Plan & Apply permissions

Verify workspace exists:
```bash
# Using Terraform Cloud CLI
terraform workspace list
```

### 2. AWS Account Prerequisites

- **Region**: ap-southeast-2 (Sydney)
- **Default VPC**: Must exist with minimum 2 subnets in different AZs
- **IAM Permissions**: EC2, ELB, ACM, VPC (pre-configured in workspace)

Verify default VPC exists:
```bash
aws ec2 describe-vpcs --filters "Name=isDefault,Values=true" --region ap-southeast-2
```

### 3. Local Development Environment

- **Terraform**: >= 1.5.0
- **AWS CLI**: >= 2.0 (optional, for verification)
- **Git**: For version control
- **GitHub CLI**: For PR creation (optional)

Install Terraform:
```bash
# macOS
brew install terraform

# Linux
wget https://releases.hashicorp.com/terraform/1.6.0/terraform_1.6.0_linux_amd64.zip
unzip terraform_1.6.0_linux_amd64.zip
sudo mv terraform /usr/local/bin/

# Verify installation
terraform version
```

### 4. Environment Validation

Run the validation script:
```bash
.specify/scripts/bash/validate-env.sh
```

Expected output:
```
✓ Terraform installed: 1.6.0
✓ AWS CLI configured
✓ Default VPC exists in ap-southeast-2
✓ HCP Terraform credentials configured
✓ Workspace sandbox_ec2demo-iac-agent accessible
```

## Quick Start (5 Steps)

### Step 1: Clone Repository and Switch Branch

```bash
# Clone repository
git clone <repository-url>
cd <repository-name>

# Switch to feature branch
git checkout 001-ec2-alb-nginx

# Verify branch
git branch --show-current
# Expected: 001-ec2-alb-nginx
```

### Step 2: Configure Variables

Create `sandbox.auto.tfvars` file:

```bash
# Create variable file from example
cp sandbox.auto.tfvars.example sandbox.auto.tfvars

# Edit with your values
cat > sandbox.auto.tfvars <<EOF
# Required Variables
aws_region  = "ap-southeast-2"
environment = "dev"

# Optional Overrides (uncomment to customize)
# project_name = "my-web-app"
# instance_type = "t3.micro"
# common_tags = {
#   Owner      = "your-team"
#   CostCenter = "engineering"
# }
EOF
```

**Minimal Configuration** (uses all defaults):
```hcl
aws_region  = "ap-southeast-2"
environment = "dev"
```

### Step 3: Initialize Terraform

Configure HCP Terraform credentials:
```bash
# Set Terraform Cloud token
export TFE_TOKEN="your-hcp-terraform-token"

# Create credentials file
mkdir -p ~/.terraform.d
cat > ~/.terraform.d/credentials.tfrc.json <<EOF
{
  "credentials": {
    "app.terraform.io": {
      "token": "$TFE_TOKEN"
    }
  }
}
EOF
```

Initialize Terraform (uses cloud backend configured in `override.tf`):
```bash
terraform init
```

Expected output:
```
Initializing the backend...
Successfully configured the backend "cloud"!
Initializing provider plugins...
Terraform has been successfully initialized!
```

### Step 4: Review and Apply

Preview changes:
```bash
terraform plan
```

Review the plan output. You should see:
- 2 EC2 instances (one per AZ)
- 1 Application Load Balancer
- 1 Target Group with 2 attachments
- 2 Security Groups (ALB and EC2)
- 2 Listeners (HTTPS and HTTP redirect)
- 1 Self-signed certificate
- Various data sources

Apply changes:
```bash
terraform apply
```

Type `yes` when prompted.

**Deployment Progress**:
- TLS certificate generation: ~5 seconds
- Security groups: ~10 seconds
- EC2 instances: ~2 minutes
- ALB and target group: ~2 minutes
- Health checks converge: ~2 minutes
- **Total**: ~7-10 minutes

### Step 5: Verify Deployment

Get the ALB URL:
```bash
terraform output access_url
```

Test HTTPS access:
```bash
# Get URL from output
ALB_URL=$(terraform output -raw access_url)

# Test HTTPS endpoint (accept self-signed cert)
curl -k $ALB_URL

# Expected: HTML page with instance ID and AZ
```

Test in browser:
1. Copy the `access_url` output
2. Open in browser
3. Accept self-signed certificate warning
4. You should see: "EC2 Web Server - Running!" with instance details

## Post-Deployment Verification

### Verify Multi-AZ Deployment

```bash
# Check instance availability zones
terraform output instance_availability_zones
# Expected: ["ap-southeast-2a", "ap-southeast-2b"]
```

### Verify Load Balancing

Make multiple requests and observe different instance IDs:

```bash
# Make 10 requests and extract instance IDs
for i in {1..10}; do
  curl -sk $ALB_URL | grep -o "Instance ID: i-[a-z0-9]*"
done
```

You should see responses alternating between two instance IDs.

### Verify Health Checks

```bash
# Get target group ARN
TG_ARN=$(terraform output -raw target_group_arn)

# Check target health
aws elbv2 describe-target-health --target-group-arn $TG_ARN --region ap-southeast-2
```

Expected output:
```json
{
  "TargetHealthDescriptions": [
    {
      "Target": { "Id": "i-xxxxx", "Port": 80 },
      "HealthCheckPort": "80",
      "TargetHealth": { "State": "healthy" }
    },
    {
      "Target": { "Id": "i-yyyyy", "Port": 80 },
      "HealthCheckPort": "80",
      "TargetHealth": { "State": "healthy" }
    }
  ]
}
```

### Verify HTTP to HTTPS Redirect

```bash
# Test HTTP redirect
curl -v http://$(terraform output -raw alb_dns_name) 2>&1 | grep "< HTTP"
# Expected: HTTP/1.1 301 Moved Permanently
```

### Verify Security Isolation

```bash
# Get instance private IPs
terraform output instance_private_ips

# Attempt direct access (should timeout or fail)
curl --connect-timeout 5 http://<instance-private-ip>
# Expected: Connection timeout (no public IPs assigned)
```

## Testing Acceptance Scenarios

### User Story 1: HTTPS Access

**Scenario 1**: Access web application via HTTPS
```bash
ALB_URL=$(terraform output -raw access_url)
curl -sk $ALB_URL | grep -q "EC2 Web Server" && echo "✓ PASS" || echo "✗ FAIL"
```

**Scenario 2**: Verify load distribution
```bash
INSTANCE_IDS=$(for i in {1..10}; do curl -sk $ALB_URL | grep -o "i-[a-z0-9]*"; done | sort -u | wc -l)
[ $INSTANCE_IDS -eq 2 ] && echo "✓ OK: Traffic distributed across both instances" || echo "✗ FAIL"
```

**Scenario 3**: Verify HTTP redirect
```bash
HTTP_STATUS=$(curl -s -o /dev/null -w "%{http_code}" http://$(terraform output -raw alb_dns_name))
[ $HTTP_STATUS -eq 301 ] && echo "✓ OK: HTTP redirects to HTTPS" || echo "✗ FAIL"
```

### User Story 2: High Availability

**Scenario 1**: Simulate instance failure
```bash
# Get first instance ID
INSTANCE_ID=$(terraform output -json instance_ids | jq -r '.[0]')

# Stop instance
aws ec2 stop-instances --instance-ids $INSTANCE_ID --region ap-southeast-2

# Wait for health check to detect failure (up to 60 seconds)
sleep 60

# Verify application still accessible
curl -sk $ALB_URL && echo "✓ OK: Application remains available" || echo "✗ FAIL"

# Restart instance
aws ec2 start-instances --instance-ids $INSTANCE_ID --region ap-southeast-2
```

### User Story 3: Security Isolation

**Scenario 1**: Verify no direct instance access
```bash
# Get instance IDs
INSTANCES=$(terraform output -json instance_ids | jq -r '.[]')

# Check for public IPs (should be none)
for ID in $INSTANCES; do
  PUBLIC_IP=$(aws ec2 describe-instances --instance-ids $ID --region ap-southeast-2 --query 'Reservations[0].Instances[0].PublicIpAddress' --output text)
  [ "$PUBLIC_IP" == "None" ] && echo "✓ OK: $ID has no public IP" || echo "✗ FAIL: $ID has public IP"
done
```

**Scenario 2**: Verify security group rules
```bash
# Check EC2 security group allows only ALB traffic
SG_EC2=$(terraform output -raw security_group_ec2_id)
aws ec2 describe-security-groups --group-ids $SG_EC2 --region ap-southeast-2 --query 'SecurityGroups[0].IpPermissions'

# Expected: Single ingress rule from ALB security group on port 80
```

## Common Issues and Solutions

### Issue 1: Default VPC Not Found

**Error**: `No default VPC found in ap-southeast-2`

**Solution**:
```bash
# Create default VPC
aws ec2 create-default-vpc --region ap-southeast-2

# Verify creation
aws ec2 describe-vpcs --filters "Name=isDefault,Values=true" --region ap-southeast-2
```

### Issue 2: Insufficient Subnets in AZs

**Error**: `Insufficient subnets in specified availability zones`

**Solution**:
```bash
# Check available subnets
aws ec2 describe-subnets --filters "Name=default-for-az,Values=true" --region ap-southeast-2

# If < 2 subnets, create default subnets
aws ec2 create-default-subnet --availability-zone ap-southeast-2a
aws ec2 create-default-subnet --availability-zone ap-southeast-2b
```

### Issue 3: Health Checks Failing

**Error**: All targets showing `unhealthy` state after 5+ minutes

**Troubleshooting**:
```bash
# Check instance system status
INSTANCE_ID=$(terraform output -json instance_ids | jq -r '.[0]')
aws ec2 describe-instance-status --instance-ids $INSTANCE_ID --region ap-southeast-2

# Check security group rules
SG_EC2=$(terraform output -raw security_group_ec2_id)
aws ec2 describe-security-groups --group-ids $SG_EC2 --region ap-southeast-2

# SSH alternative: View instance console output
aws ec2 get-console-output --instance-id $INSTANCE_ID --region ap-southeast-2 --output text
```

**Common causes**:
- User data script failed (check console output)
- Security group rules incorrect (verify ALB → EC2 port 80)
- Nginx not started (verify in console output)

### Issue 4: Certificate Warnings in Browser

**Error**: "Your connection is not private" or "NET::ERR_CERT_AUTHORITY_INVALID"

**Solution**: This is expected for self-signed certificates in development.

**Options**:
1. Click "Advanced" → "Proceed to site" (safe for development)
2. Add certificate exception in browser
3. For production, migrate to ACM certificate with valid domain

### Issue 5: Terraform State Lock Error

**Error**: `Error acquiring the state lock`

**Solution**:
```bash
# View locks in HCP Terraform UI
# If lock is stale (no active operation):
terraform force-unlock <LOCK_ID>

# CAUTION: Only force unlock if you're certain no other operation is running
```

### Issue 6: Resource Creation Timeout

**Error**: `timeout while waiting for state to become 'available'`

**Solution**:
```bash
# Check AWS service health
aws health describe-events --region ap-southeast-2

# Retry deployment
terraform apply

# If persistent, check instance type availability
aws ec2 describe-instance-type-offerings --location-type availability-zone --filters Name=instance-type,Values=t3.micro --region ap-southeast-2
```

## Updating the Infrastructure

### Changing Instance Type

```bash
# Edit sandbox.auto.tfvars
cat >> sandbox.auto.tfvars <<EOF
instance_type = "t3.small"  # Upgrade from t3.micro
EOF

# Preview changes
terraform plan

# Apply changes (instances will be replaced)
terraform apply
```

**Note**: Changing instance type triggers instance replacement, causing brief downtime for affected instances.

### Adding Custom Tags

```bash
# Edit sandbox.auto.tfvars
cat >> sandbox.auto.tfvars <<EOF
common_tags = {
  Owner      = "platform-team"
  CostCenter = "infrastructure"
  Project    = "web-hosting"
}
EOF

# Apply changes (tags updated in-place, no downtime)
terraform apply
```

### Adjusting Health Check Parameters

```bash
# Edit sandbox.auto.tfvars for more aggressive health checks
cat >> sandbox.auto.tfvars <<EOF
health_check_interval            = 15  # Every 15 seconds
health_check_timeout             = 3   # 3 second timeout
health_check_healthy_threshold   = 3   # 3 consecutive successes
health_check_unhealthy_threshold = 2   # 2 consecutive failures
EOF

terraform apply
```

## Cleanup and Decommissioning

### Standard Cleanup

```bash
# Destroy all resources
terraform destroy

# Confirm destruction
# Type: yes
```

**Destruction time**: ~5 minutes

**Resources removed**:
1. Listeners and target group attachments
2. Load balancer
3. EC2 instances
4. Target group
5. Security groups
6. TLS certificate

### Verify Cleanup

```bash
# Verify no instances running
aws ec2 describe-instances --filters "Name=tag:Application,Values=ec2-web-infrastructure" "Name=instance-state-name,Values=running" --region ap-southeast-2

# Verify no load balancers
aws elbv2 describe-load-balancers --region ap-southeast-2 | grep ec2-web-alb || echo "ALB removed"
```

### Troubleshooting Cleanup Issues

**Issue**: Deletion protection enabled on ALB

**Solution**:
```bash
# Disable deletion protection
ALB_ARN=$(terraform output -raw alb_arn)
aws elbv2 modify-load-balancer-attributes --load-balancer-arn $ALB_ARN --attributes Key=deletion_protection.enabled,Value=false --region ap-southeast-2

# Retry destroy
terraform destroy
```

**Issue**: Security group deletion fails due to dependent resources

**Solution**:
```bash
# Wait a few minutes for AWS to process dependencies
sleep 180

# Retry destroy
terraform destroy
```

## Cost Management

### Cost Breakdown (ap-southeast-2 region)

| Resource | Quantity | Unit Cost | Monthly Cost |
|----------|----------|-----------|--------------|
| t3.micro instances | 2 | $0.0136/hour | $19.86 (On-Demand) |
| t3.micro Reserved (1yr) | 2 | $0.0088/hour | $12.86 (Reserved) |
| Application Load Balancer | 1 | ~$23/month | $23.00 |
| Data transfer (estimated) | ~50GB | $0.09/GB | $4.50 |
| **Total (On-Demand)** | | | **~$47.36** |
| **Total (Reserved 1yr)** | | | **~$40.36** |

**Cost Optimization Tips**:
1. Use Reserved Instances for long-term deployments (40% savings)
2. Use Savings Plans for flexible commitment
3. Stop instances during non-business hours (development only)
4. Monitor data transfer costs via CloudWatch
5. Enable ALB access logs only when needed (S3 storage costs)

### Monitoring Costs

```bash
# View current month costs (requires AWS Cost Explorer enabled)
aws ce get-cost-and-usage --time-period Start=2025-12-01,End=2025-12-31 --granularity MONTHLY --metrics BlendedCost --group-by Type=SERVICE --region us-east-1
```

### Setting Up Budget Alerts

```bash
# Create budget alert at $50/month
aws budgets create-budget --account-id <account-id> --budget file://budget.json

# budget.json:
{
  "BudgetName": "ec2-web-infrastructure",
  "BudgetLimit": { "Amount": "50", "Unit": "USD" },
  "TimeUnit": "MONTHLY",
  "BudgetType": "COST"
}
```

## Security Best Practices

### Post-Deployment Security Audit

1. **Verify IMDSv2 Enforcement**:
```bash
for ID in $(terraform output -json instance_ids | jq -r '.[]'); do
  aws ec2 describe-instances --instance-ids $ID --region ap-southeast-2 --query 'Reservations[0].Instances[0].MetadataOptions.HttpTokens' --output text
done
# Expected: required (for all instances)
```

2. **Verify No Public IPs**:
```bash
terraform output instance_private_ips
# Should only show private IPs (10.x.x.x range)
```

3. **Verify TLS Policy**:
```bash
ALB_ARN=$(terraform output -raw alb_arn)
aws elbv2 describe-listeners --load-balancer-arn $ALB_ARN --region ap-southeast-2 --query 'Listeners[?Protocol==`HTTPS`].SslPolicy' --output text
# Expected: ELBSecurityPolicy-TLS13-1-2-2021-06
```

4. **Audit Security Groups**:
```bash
# Check for overly permissive rules (0.0.0.0/0 on non-standard ports)
aws ec2 describe-security-groups --filters "Name=tag:Application,Values=ec2-web-infrastructure" --region ap-southeast-2
```

### Migrating to Production

When promoting to production environment:

1. **Use ACM Certificates**:
   - Request certificate from AWS Certificate Manager
   - Validate domain ownership
   - Update `certificate_arn` to use ACM certificate instead of self-signed

2. **Enable Access Logs**:
```hcl
enable_alb_access_logs = true
```

3. **Enable Detailed Monitoring**:
```hcl
enable_detailed_monitoring = true
```

4. **Enable Deletion Protection**:
```hcl
enable_deletion_protection = true
```

5. **Configure CloudWatch Alarms**:
   - UnHealthyHostCount > 0
   - TargetResponseTime > 1 second
   - HTTPCode_Target_4XX_Count spike

## Next Steps

After successful deployment:

1. **Set up monitoring**: Configure CloudWatch dashboards and alarms
2. **Document runbooks**: Create operational procedures for common tasks
3. **Integrate CI/CD**: Connect GitHub Actions or other CI/CD pipeline
4. **Plan scaling**: Design auto-scaling strategy for production (currently out of scope)
5. **Custom domain**: Configure Route53 DNS for custom domain (currently out of scope)
6. **WAF integration**: Add web application firewall for production (currently out of scope)

## Support and Resources

### Documentation
- **Specification**: `/workspace/specs/001-ec2-alb-nginx/spec.md`
- **Data Model**: `/workspace/specs/001-ec2-alb-nginx/data-model.md`
- **Research**: `/workspace/specs/001-ec2-alb-nginx/research.md`
- **Contracts**: `/workspace/specs/001-ec2-alb-nginx/contracts/`

### Useful Commands

```bash
# View all outputs
terraform output

# Get specific output
terraform output access_url

# Format code
terraform fmt -recursive

# Validate configuration
terraform validate

# Show current state
terraform show

# List resources
terraform state list

# Import existing resource (if needed)
terraform import aws_instance.web[0] i-xxxxxxxxxxxxx
```

### AWS CLI Reference

```bash
# List EC2 instances
aws ec2 describe-instances --filters "Name=tag:Application,Values=ec2-web-infrastructure" --region ap-southeast-2

# List load balancers
aws elbv2 describe-load-balancers --region ap-southeast-2

# Check target health
aws elbv2 describe-target-health --target-group-arn <arn> --region ap-southeast-2

# View security groups
aws ec2 describe-security-groups --filters "Name=tag:Application,Values=ec2-web-infrastructure" --region ap-southeast-2
```

---

**Quick Start Version**: 1.0
**Last Updated**: 2025-12-17
**Estimated Completion Time**: 10 minutes
**Support**: Platform Team
