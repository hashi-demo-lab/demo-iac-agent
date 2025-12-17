# Research: EC2 Web Server Infrastructure with ALB

**Feature Branch**: `001-ec2-alb-nginx`
**Date**: 2025-12-17
**Phase**: 0 - Research & Design Decisions

## Executive Summary

This document captures research findings and design decisions for deploying a highly available EC2-based web infrastructure with Application Load Balancer in AWS. The infrastructure uses standard AWS provider resources with a focus on security, cost optimization, and operational simplicity.

## Module Registry Search Results

**Search Conducted**: 2025-12-17 via Terraform MCP Tools
**Organization**: hashi-demos-apj
**Registry**: Private (app.terraform.io)
**Outcome**: ✅ All required modules verified and available

### Verified Private Modules

| Module | Version | Source | Status |
|--------|---------|--------|--------|
| **ALB** | 10.1.0 | `app.terraform.io/hashi-demos-apj/alb/aws` | ✅ Verified |
| **EC2 Instance** | 6.1.4 | `app.terraform.io/hashi-demos-apj/ec2-instance/aws` | ✅ Verified |
| **Security Group** | 5.3.1 | `app.terraform.io/hashi-demos-apj/security-group/aws` | ✅ Available |
| **ACM** | 6.1.1 | `app.terraform.io/hashi-demos-apj/acm/aws` | ✅ Available (production) |

**Decision**: Use private registry modules for all infrastructure. ALB and EC2-instance modules have built-in security group support, so standalone security-group module is optional.

### Module Capabilities Summary

#### ALB Module (v10.1.0)
- Creates Application/Network Load Balancers with integrated security groups
- Supports HTTPS listeners with certificate_arn
- Built-in HTTP-to-HTTPS redirect support
- Target group management with health checks
- AWS Provider requirement: >= 6.19

```hcl
module "alb" {
  source  = "app.terraform.io/hashi-demos-apj/alb/aws"
  version = "10.1.0"

  name               = "ec2-web-alb"
  vpc_id             = data.aws_default_vpc.default.id
  subnets            = data.aws_subnets.default.ids
  enable_deletion_protection = false

  security_group_ingress_rules = {
    all_https = { from_port = 443, to_port = 443, ip_protocol = "tcp", cidr_ipv4 = "0.0.0.0/0" }
    all_http  = { from_port = 80, to_port = 80, ip_protocol = "tcp", cidr_ipv4 = "0.0.0.0/0" }
  }
  security_group_egress_rules = {
    to_ec2 = { from_port = 80, to_port = 80, ip_protocol = "tcp", referenced_security_group_id = module.ec2_web["az1"].security_group_id }
  }

  listeners = {
    http_redirect = {
      port     = 80
      protocol = "HTTP"
      redirect = { port = "443", protocol = "HTTPS", status_code = "HTTP_301" }
    }
    https = {
      port            = 443
      protocol        = "HTTPS"
      ssl_policy      = "ELBSecurityPolicy-TLS13-1-2-2021-06"
      certificate_arn = aws_acm_certificate.alb_cert.arn
      forward         = { target_group_key = "web" }
    }
  }

  target_groups = {
    web = {
      name_prefix      = "web-"
      protocol         = "HTTP"
      port             = 80
      target_type      = "instance"
      deregistration_delay = 30
      health_check = {
        enabled             = true
        path                = "/"
        port                = "80"
        protocol            = "HTTP"
        healthy_threshold   = 2
        unhealthy_threshold = 2
        interval            = 30
        timeout             = 5
        matcher             = "200"
      }
    }
  }

  additional_target_group_attachments = {
    az1 = { target_group_key = "web", target_id = module.ec2_web["az1"].id, port = 80 }
    az2 = { target_group_key = "web", target_id = module.ec2_web["az2"].id, port = 80 }
  }

  tags = local.common_tags
}
```

#### EC2 Instance Module (v6.1.4)
- Creates EC2 instances with integrated security groups
- **IMDSv2 enforced by default** (http_tokens = "required")
- Default instance type: t3.micro
- AMI SSM parameter support for latest AL2023
- AWS Provider requirement: >= 6.0

```hcl
module "ec2_web" {
  source   = "app.terraform.io/hashi-demos-apj/ec2-instance/aws"
  version  = "6.1.4"
  for_each = toset(["az1", "az2"])

  name                        = "ec2-web-${each.key}"
  instance_type               = "t3.micro"
  subnet_id                   = data.aws_subnets.default.ids[index(["az1", "az2"], each.key)]
  associate_public_ip_address = false

  # IMDSv2 enforced by default in module - explicit for documentation
  metadata_options = {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }

  # Security group with ALB ingress only
  create_security_group = true
  security_group_ingress_rules = {
    http_from_alb = {
      from_port                    = 80
      to_port                      = 80
      ip_protocol                  = "tcp"
      referenced_security_group_id = module.alb.security_group_id
      description                  = "HTTP from ALB only"
    }
  }
  security_group_egress_rules = {
    https_out = {
      from_port   = 443
      to_port     = 443
      ip_protocol = "tcp"
      cidr_ipv4   = "0.0.0.0/0"
      description = "HTTPS for package installation"
    }
  }

  user_data = base64encode(local.user_data_script)

  tags = merge(local.common_tags, { Name = "ec2-web-${each.key}" })
}
```

#### Security Group Module (v5.3.1)
- Standalone security group management (optional - ALB/EC2 modules have built-in SG support)
- Predefined rules for common services (http-80-tcp, https-443-tcp)
- Computed rules support for dynamic references

**Decision**: NOT USED - ALB and EC2-instance modules have integrated security group creation which is simpler and avoids cross-module dependencies.

## Architecture Decisions

### Decision 1: Default VPC Usage

**Context**: Requirement FR-002 mandates using existing default VPC instead of creating new VPC infrastructure.

**Decision**: Use `aws_default_vpc` and `aws_default_subnet` data sources to reference existing infrastructure.

**Rationale**:
- Constraint C-001 explicitly requires using existing default VPC
- Reduces deployment time and infrastructure complexity
- Suitable for development/testing environments
- Default VPC includes pre-configured internet gateway and route tables

**Alternatives Considered**:
- Custom VPC creation: Rejected due to constraint C-001
- VPC module from public registry: Rejected due to constitution requirement for private registry modules

**Implementation**:
```hcl
data "aws_default_vpc" "default" {}
data "aws_subnets" "default" {
  filter {
    name   = "vpc-id"
    values = [data.aws_default_vpc.default.id]
  }
  filter {
    name   = "availability-zone"
    values = ["ap-southeast-2a", "ap-southeast-2b"]
  }
}
```

### Decision 2: AMI Selection Strategy

**Context**: Requirement FR-011 mandates Amazon Linux 2023 with IMDSv2 enforced.

**Decision**: Use `aws_ami` data source to dynamically fetch latest Amazon Linux 2023 AMI.

**Rationale**:
- Ensures instances always use the latest security patches
- Eliminates hardcoded AMI IDs that become outdated
- Amazon Linux 2023 includes systemd for service management
- IMDSv2 can be enforced via instance metadata options

**Alternatives Considered**:
- Hardcoded AMI ID: Rejected due to maintenance burden and security risks
- Amazon Linux 2: Rejected as spec explicitly requires AL2023

**Implementation**:
```hcl
data "aws_ami" "amazon_linux_2023" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-*-x86_64"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}
```

### Decision 3: SSL Certificate Strategy

**Context**: Requirement FR-004 mandates SSL/TLS termination at ALB with TLSv1.2 minimum.

**Decision**: Use self-signed certificate generated via `tls_private_key` and `tls_self_signed_cert` resources for development; document ACM migration path for production.

**Rationale**:
- Assumption A-003 states self-signed certificates acceptable for development
- Eliminates external dependencies on ACM or domain validation
- Enables fully automated deployment without manual certificate provisioning
- Security policy ELBSecurityPolicy-TLS13-1-2-2021-06 enforces TLSv1.2+ regardless of certificate type

**Alternatives Considered**:
- AWS ACM certificates: Rejected for development due to domain validation requirements (no custom domain per A-007)
- External certificate provider: Adds complexity and external dependencies

**Implementation**:
```hcl
resource "tls_private_key" "alb_cert" {
  algorithm = "RSA"
  rsa_bits  = 2048
}

resource "tls_self_signed_cert" "alb_cert" {
  private_key_pem = tls_private_key.alb_cert.private_key_pem

  subject {
    common_name = "alb.example.com"
  }

  validity_period_hours = 8760  # 1 year

  allowed_uses = [
    "key_encipherment",
    "digital_signature",
    "server_auth",
  ]
}

resource "aws_acm_certificate" "alb_cert" {
  private_key      = tls_private_key.alb_cert.private_key_pem
  certificate_body = tls_self_signed_cert.alb_cert.cert_pem
}
```

### Decision 4: Instance Placement Strategy

**Context**: Requirement FR-001 mandates exactly 2 EC2 instances across 2 different AZs.

**Decision**: Deploy one instance per AZ using explicit availability zone assignment in ap-southeast-2a and ap-southeast-2b.

**Rationale**:
- Simple, deterministic placement without auto-scaling complexity
- Satisfies high availability requirement (User Story 2)
- Each AZ failure affects only one instance, maintaining service availability
- Fixed instance count aligns with constraint C-006

**Alternatives Considered**:
- Auto Scaling Group: Rejected due to constraint C-006 (exactly 2 instances)
- Single AZ deployment: Rejected as violates FR-001 and high availability requirements

**Implementation**:
```hcl
resource "aws_instance" "web" {
  count                = 2
  ami                  = data.aws_ami.amazon_linux_2023.id
  instance_type        = "t3.micro"
  subnet_id            = data.aws_default_subnet.selected[count.index].id
  vpc_security_group_ids = [aws_security_group.ec2.id]

  metadata_options {
    http_tokens = "required"  # IMDSv2 enforcement
  }

  associate_public_ip_address = false  # FR-012
}
```

### Decision 5: Security Group Architecture

**Context**: Requirements FR-007 and FR-008 mandate security groups restricting EC2 access to ALB only, while allowing ALB internet access.

**Decision**: Create two separate security groups with explicit ingress/egress rules following least privilege principle.

**Rationale**:
- Separate security groups provide clear security boundaries
- ALB security group allows internet traffic on ports 80 and 443
- EC2 security group only accepts traffic from ALB security group on port 80
- Follows AWS best practices for load balancer architectures
- Satisfies constitution requirement 3.4 for least privilege

**Alternatives Considered**:
- Single security group: Rejected as violates separation of concerns
- Overly permissive rules: Rejected as violates least privilege principle

**Implementation**:
```hcl
resource "aws_security_group" "alb" {
  name_prefix = "alb-"
  description = "Security group for Application Load Balancer"
  vpc_id      = data.aws_default_vpc.default.id

  ingress {
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
    description = "HTTPS from internet"
  }

  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
    description = "HTTP redirect from internet"
  }

  egress {
    from_port       = 80
    to_port         = 80
    protocol        = "tcp"
    security_groups = [aws_security_group.ec2.id]
    description     = "HTTP to EC2 instances"
  }
}

resource "aws_security_group" "ec2" {
  name_prefix = "ec2-web-"
  description = "Security group for EC2 web instances"
  vpc_id      = data.aws_default_vpc.default.id

  ingress {
    from_port       = 80
    to_port         = 80
    protocol        = "tcp"
    security_groups = [aws_security_group.alb.id]
    description     = "HTTP from ALB only"
  }

  egress {
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
    description = "HTTPS for package installation"
  }
}
```

### Decision 6: User Data Script Design

**Context**: Requirements FR-005 and FR-006 mandate Nginx installation and static HTML page displaying instance metadata.

**Decision**: Use cloud-init user_data script with IMDSv2 token-based metadata retrieval.

**Rationale**:
- Cloud-init standard for AWS instance initialization
- IMDSv2 enforced per FR-011 requires token-based authentication
- Nginx installation from Amazon Linux 2023 repositories ensures compatibility
- Simple HTML page enables load balancing verification (User Story 1)

**Alternatives Considered**:
- Configuration management tools (Ansible, Chef): Rejected as adds complexity for simple use case
- Container-based deployment: Rejected per constraint C-009

**Implementation**:
```bash
#!/bin/bash
set -e

# Update system packages
dnf update -y

# Install Nginx
dnf install -y nginx

# Retrieve instance metadata using IMDSv2
TOKEN=$(curl -X PUT "http://169.254.169.254/latest/api/token" -H "X-aws-ec2-metadata-token-ttl-seconds: 21600")
INSTANCE_ID=$(curl -H "X-aws-ec2-metadata-token: $TOKEN" http://169.254.169.254/latest/meta-data/instance-id)
AZ=$(curl -H "X-aws-ec2-metadata-token: $TOKEN" http://169.254.169.254/latest/meta-data/placement/availability-zone)

# Create custom HTML page
cat > /usr/share/nginx/html/index.html <<EOF
<!DOCTYPE html>
<html>
<head>
    <title>EC2 Web Server</title>
    <style>
        body { font-family: Arial, sans-serif; margin: 50px; }
        .info { background: #f0f0f0; padding: 20px; border-radius: 5px; }
    </style>
</head>
<body>
    <h1>EC2 Web Server - Running!</h1>
    <div class="info">
        <p><strong>Instance ID:</strong> $INSTANCE_ID</p>
        <p><strong>Availability Zone:</strong> $AZ</p>
        <p><strong>Timestamp:</strong> $(date)</p>
    </div>
</body>
</html>
EOF

# Enable and start Nginx
systemctl enable nginx
systemctl start nginx
```

### Decision 7: ALB Health Check Configuration

**Context**: Requirement FR-009 specifies health check parameters (interval 30s, timeout 5s, thresholds 2/2).

**Decision**: Implement specified health check parameters with path "/" on port 80.

**Rationale**:
- 30-second interval balances responsiveness and API call costs
- 5-second timeout adequate for simple HTML page response
- Threshold of 2 requires two consecutive checks (healthy or unhealthy) before state change
- Path "/" verifies Nginx is serving content (assumption A-008)
- Aligns with User Story 2 requirements for failure detection within 60 seconds

**Alternatives Considered**:
- Custom health check endpoint: Rejected per assumption A-008 (no custom endpoints required)
- More aggressive intervals: Rejected as increases costs without benefit for development environment

**Implementation**:
```hcl
resource "aws_lb_target_group" "web" {
  name     = "ec2-web-tg"
  port     = 80
  protocol = "HTTP"
  vpc_id   = data.aws_default_vpc.default.id

  health_check {
    enabled             = true
    healthy_threshold   = 2
    unhealthy_threshold = 2
    timeout             = 5
    interval            = 30
    path                = "/"
    protocol            = "HTTP"
    matcher             = "200"
  }

  deregistration_delay = 30  # FR-013
}
```

### Decision 8: HTTP to HTTPS Redirect Strategy

**Context**: Requirement FR-016 mandates ALB port 80 redirect to HTTPS using 301 permanent redirect.

**Decision**: Implement ALB listener on port 80 with redirect action to HTTPS port 443.

**Rationale**:
- 301 redirect signals permanent move to search engines
- Maintains user experience for HTTP traffic while enforcing HTTPS
- Standard pattern for secure web applications
- No custom certificate needed for redirect listener

**Alternatives Considered**:
- Disable port 80 entirely: Rejected as user experience issue for direct HTTP access
- 302 temporary redirect: Rejected as 301 is more appropriate for security redirect

**Implementation**:
```hcl
resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.web.arn
  port              = "80"
  protocol          = "HTTP"

  default_action {
    type = "redirect"

    redirect {
      port        = "443"
      protocol    = "HTTPS"
      status_code = "HTTP_301"
    }
  }
}
```

## Technology Stack

### Infrastructure as Code
- **Terraform**: Latest stable version (managed at workspace level)
- **AWS Provider**: Version ~> 5.0 (latest stable)
- **TLS Provider**: Version ~> 4.0 (for self-signed certificate generation)

### AWS Services
- **EC2**: t3.micro instances with Amazon Linux 2023
- **Application Load Balancer**: Layer 7 load balancer with HTTPS termination
- **VPC**: Default VPC with existing subnets and internet gateway
- **Security Groups**: Network access control
- **ACM**: Certificate management for ALB

### Web Server
- **Nginx**: Latest stable from Amazon Linux 2023 repositories
- **Version**: Determined by dnf package manager at deployment time
- **Service Manager**: systemd for service lifecycle management

## Best Practices Applied

### Security
1. **IMDSv2 Enforcement**: All EC2 instances require IMDSv2 for metadata access (http_tokens=required)
2. **No Public IPs**: EC2 instances do not receive public IP addresses, forcing traffic through ALB
3. **Least Privilege Security Groups**: Minimal necessary access rules
4. **TLS 1.2+ Only**: ALB security policy ELBSecurityPolicy-TLS13-1-2-2021-06
5. **Encrypted Communication**: HTTPS termination at ALB with enforced encryption

### High Availability
1. **Multi-AZ Deployment**: Instances distributed across two availability zones
2. **Health Checking**: Active health monitoring with automatic traffic routing to healthy instances
3. **Connection Draining**: 30-second deregistration delay for graceful shutdowns

### Cost Optimization
1. **Right-Sized Instances**: t3.micro appropriate for development workloads
2. **Basic Monitoring**: CloudWatch basic monitoring instead of detailed (FR-017)
3. **Disabled Access Logs**: ALB access logs disabled for development environment (FR-18)
4. **Minimal Instance Count**: Fixed 2-instance deployment without auto-scaling

### Operational Excellence
1. **Automated Deployment**: Fully automated via Terraform with no manual steps
2. **Dynamic AMI Selection**: Always uses latest Amazon Linux 2023 AMI
3. **Idempotent User Data**: Instance initialization script designed for repeatability
4. **Infrastructure as Code**: All infrastructure defined in version-controlled Terraform

### Tagging Strategy
All resources tagged with:
- **Environment**: Development/Staging/Production
- **ManagedBy**: Terraform
- **Application**: ec2-web-infrastructure
- **Owner**: Platform team identifier

## Performance Considerations

### Expected Performance
- **Response Time**: < 100ms for static HTML page (local Nginx response)
- **ALB Health Check**: 60-second maximum detection time for instance failures (2 checks at 30s interval)
- **Instance Recovery**: < 30 seconds traffic shift on instance failure (deregistration delay)
- **Deployment Time**: < 10 minutes for complete infrastructure provisioning (SC-002)

### Scalability Limitations
- Fixed 2-instance deployment per constraint C-006
- No auto-scaling capability
- Maximum throughput limited by 2x t3.micro capacity
- Suitable for development/testing, not production scale

## Dependencies and Prerequisites

### AWS Account Prerequisites
- Default VPC must exist in ap-southeast-2 region (D-003)
- Minimum 2 subnets in different AZs within default VPC
- Internet gateway attached to default VPC (A-004)
- AWS credentials configured in HCP Terraform workspace (A-001)

### HCP Terraform Configuration
- **Organization**: hashi-demos-apj (C-003)
- **Project**: sandbox (C-003)
- **Workspace**: sandbox_ec2demo-iac-agent (C-004, FR-014)
- **Region**: ap-southeast-2 (C-002)

### IAM Permissions Required
- ec2:DescribeImages, ec2:RunInstances, ec2:DescribeInstances
- ec2:CreateSecurityGroup, ec2:AuthorizeSecurityGroupIngress, ec2:AuthorizeSecurityGroupEgress
- elasticloadbalancing:CreateLoadBalancer, elasticloadbalancing:CreateTargetGroup
- elasticloadbalancing:CreateListener, elasticloadbalancing:RegisterTargets
- acm:ImportCertificate, acm:DescribeCertificate
- vpc:DescribeVpcs, vpc:DescribeSubnets

## Risk Assessment

### Technical Risks

| Risk | Impact | Probability | Mitigation |
|------|--------|-------------|------------|
| Default VPC missing in region | High | Low | Pre-deployment validation check in validate-env.sh |
| Insufficient subnets in different AZs | High | Low | Terraform plan will fail with clear error message |
| User data script fails to install Nginx | Medium | Low | Instance fails health checks; manual troubleshooting via EC2 console logs |
| t3.micro insufficient capacity | Medium | Medium | Monitor CloudWatch metrics; document upgrade path in README |
| IMDSv2 metadata retrieval failure | Low | Low | Fallback HTML page with error message; health checks still pass |
| Self-signed certificate browser warnings | Low | High | Expected for development; document ACM migration for production |

### Security Risks

| Risk | Impact | Probability | Mitigation |
|------|--------|-------------|------------|
| Security group misconfiguration | High | Low | Terraform plan review; automated testing in ephemeral workspace |
| IMDSv1 fallback exposure | Medium | Low | Explicit http_tokens=required enforcement |
| Unencrypted data in transit | High | Low | TLS 1.2+ enforced at ALB with strict security policy |
| Overly permissive egress rules | Medium | Low | Explicit egress rules only for necessary ports |

### Operational Risks

| Risk | Impact | Probability | Mitigation |
|------|--------|-------------|------------|
| Both instances fail simultaneously | High | Low | Multi-AZ deployment reduces correlation; health checks detect failures |
| Extended deployment time | Low | Low | Success criteria SC-002 validates < 10 minute deployment |
| Manual intervention required | Medium | Low | Fully automated deployment with no manual steps |

## Testing Strategy

### Infrastructure Validation
1. **Terraform Validate**: Syntax and configuration validation
2. **Terraform Plan Review**: Resource creation preview in ephemeral workspace
3. **Ephemeral Workspace Testing**: Full apply in sandbox environment
4. **Health Check Verification**: Confirm all instances pass ALB health checks

### Functional Testing
1. **HTTPS Access Test**: Verify ALB DNS name returns HTML page over HTTPS (User Story 1, Scenario 1)
2. **Load Distribution Test**: Multiple requests show different instance IDs (User Story 1, Scenario 2)
3. **HTTP Redirect Test**: Port 80 access redirects to port 443 with 301 status (User Story 1, Scenario 3)
4. **Instance Failure Test**: Stop one instance, verify traffic routes to healthy instance (User Story 2, Scenario 1)
5. **Security Isolation Test**: Verify no direct internet access to EC2 instances (User Story 3, Scenario 1)

### Security Testing
1. **Security Group Rules**: Verify EC2 security group only allows ALB traffic
2. **IMDSv2 Verification**: Confirm IMDSv1 requests fail on EC2 instances
3. **TLS Version Test**: Verify ALB only accepts TLS 1.2+ connections
4. **Public IP Test**: Confirm EC2 instances have no public IP addresses

## Success Metrics

Aligning with success criteria from specification:

- **SC-001**: Page load time < 3 seconds
- **SC-002**: Infrastructure deployment < 10 minutes
- **SC-003**: Traffic distribution across both AZs verified
- **SC-004**: Zero user errors during instance failure within 30 seconds
- **SC-005**: Unhealthy instance detection within 60 seconds
- **SC-006**: 100% failure rate for direct EC2 access attempts
- **SC-007**: Pass Terraform validation and HCP Terraform Sentinel policies
- **SC-008**: Monthly cost < $50 (2x t3.micro + ALB)
- **SC-009**: TLS 1.2+ enforcement verified
- **SC-010**: 100% Nginx startup success rate
- **SC-011**: HTTP to HTTPS redirect with 301 status
- **SC-012**: IMDSv2 enforcement verified

## Future Enhancements (Out of Scope)

The following enhancements are documented for future consideration but explicitly out of scope for this implementation:

1. **Auto Scaling Group**: Dynamic capacity based on load (OS-002)
2. **Custom Domain**: Route53 DNS with custom domain (OS-003)
3. **CloudWatch Dashboards**: Advanced monitoring and alerting (OS-004)
4. **WAF Integration**: Web application firewall for security (OS-005)
5. **CloudFront CDN**: Global content delivery (OS-006)
6. **Multi-Region Deployment**: Disaster recovery across regions (OS-008)
7. **SSH Bastion**: Secure instance access for troubleshooting (OS-011)

## References

- [AWS ALB Documentation](https://docs.aws.amazon.com/elasticloadbalancing/latest/application/)
- [Amazon Linux 2023 Documentation](https://docs.aws.amazon.com/linux/al2023/)
- [Terraform AWS Provider](https://registry.terraform.io/providers/hashicorp/aws/latest/docs)
- [IMDSv2 Best Practices](https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/configuring-instance-metadata-service.html)
- [ALB Security Policies](https://docs.aws.amazon.com/elasticloadbalancing/latest/application/create-https-listener.html#describe-ssl-policies)
- [Nginx Documentation](https://nginx.org/en/docs/)

---

**Research Completed**: 2025-12-17
**Next Phase**: Phase 1 - Design & Contracts (data-model.md, contracts/, quickstart.md)
