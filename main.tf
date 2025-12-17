# Terraform Main Configuration
# EC2 Web Server Infrastructure with ALB
# Feature Branch: 001-ec2-alb-nginx
# Architecture: Module-First using HCP Terraform Private Registry

# =============================================================================
# Data Sources - VPC and Subnets
# =============================================================================

data "aws_vpc" "default" {
  default = true
}

data "aws_subnets" "default" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.default.id]
  }

  filter {
    name   = "availability-zone"
    values = var.availability_zones
  }
}

# =============================================================================
# TLS Certificate Resources
# =============================================================================

resource "tls_private_key" "alb_cert" {
  algorithm = "RSA"
  rsa_bits  = 2048
}

resource "tls_self_signed_cert" "alb_cert" {
  private_key_pem = tls_private_key.alb_cert.private_key_pem

  subject {
    common_name = var.certificate_common_name
  }

  validity_period_hours = var.certificate_validity_hours

  allowed_uses = [
    "key_encipherment",
    "digital_signature",
    "server_auth",
  ]
}

resource "aws_acm_certificate" "alb_cert" {
  private_key      = tls_private_key.alb_cert.private_key_pem
  certificate_body = tls_self_signed_cert.alb_cert.cert_pem

  lifecycle {
    create_before_destroy = true
  }

  tags = merge(local.common_tags, {
    Name = "${var.project_name}-alb-cert"
  })
}

# =============================================================================
# Module: EC2 Security Group
# =============================================================================

module "ec2_sg" {
  source  = "app.terraform.io/hashi-demos-apj/security-group/aws"
  version = "5.3.1"

  name        = "${var.project_name}-ec2-sg"
  description = "Security group for EC2 web instances - allows HTTP from ALB only"
  vpc_id      = data.aws_vpc.default.id

  # Ingress: HTTP from ALB security group only
  ingress_with_source_security_group_id = [
    {
      from_port                = 80
      to_port                  = 80
      protocol                 = "tcp"
      description              = "HTTP from ALB only"
      source_security_group_id = module.alb.security_group_id
    }
  ]

  # Egress: Allow all outbound for package installation
  egress_with_cidr_blocks = [
    {
      from_port   = 0
      to_port     = 0
      protocol    = "-1"
      description = "Allow all outbound for package installation"
      cidr_blocks = "0.0.0.0/0"
    }
  ]

  tags = local.common_tags
}

# =============================================================================
# Module: EC2 Instances
# =============================================================================

module "ec2_web" {
  source   = "app.terraform.io/hashi-demos-apj/ec2-instance/aws"
  version  = "6.1.4"
  for_each = toset(["az1", "az2"])

  name = local.instance_names[each.key]

  # AMI via SSM parameter (latest Amazon Linux 2023)
  ami_ssm_parameter = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"

  instance_type = var.instance_type
  subnet_id     = element(data.aws_subnets.default.ids, each.key == "az1" ? 0 : 1)

  # Security configuration
  # NOTE: Public IP required for package installation in default VPC without NAT Gateway
  # In production, use NAT Gateway or VPC endpoints instead
  associate_public_ip_address = true
  create_security_group       = false
  vpc_security_group_ids      = [module.ec2_sg.security_group_id]

  # IMDSv2 enforcement
  metadata_options = {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }

  # User data for Nginx installation
  user_data_base64 = base64encode(local.user_data_script)

  # Monitoring configuration
  monitoring = var.enable_detailed_monitoring

  tags = merge(local.common_tags, {
    Name = local.instance_names[each.key]
  })
}

# =============================================================================
# Module: Application Load Balancer
# =============================================================================

module "alb" {
  source  = "app.terraform.io/hashi-demos-apj/alb/aws"
  version = "10.1.0"

  name               = "${var.project_name}-alb"
  load_balancer_type = "application"
  vpc_id             = data.aws_vpc.default.id
  subnets            = data.aws_subnets.default.ids

  # Internet-facing load balancer
  internal = var.alb_internal

  # Security Group (integrated within ALB module)
  create_security_group = true
  security_group_ingress_rules = {
    https_from_internet = {
      from_port   = 443
      to_port     = 443
      ip_protocol = "tcp"
      cidr_ipv4   = "0.0.0.0/0"
      description = "HTTPS from internet"
    }
    http_from_internet = {
      from_port   = 80
      to_port     = 80
      ip_protocol = "tcp"
      cidr_ipv4   = "0.0.0.0/0"
      description = "HTTP from internet (redirect to HTTPS)"
    }
  }
  security_group_egress_rules = {
    http_to_targets = {
      from_port                    = 80
      to_port                      = 80
      ip_protocol                  = "tcp"
      referenced_security_group_id = module.ec2_sg.security_group_id
      description                  = "HTTP to EC2 targets"
    }
  }

  # Deletion protection
  enable_deletion_protection = var.enable_deletion_protection

  # Target Groups
  target_groups = {
    web = {
      name_prefix          = "web-"
      protocol             = "HTTP"
      port                 = 80
      target_type          = "instance"
      deregistration_delay = var.deregistration_delay
      create_attachment    = false # Disable internal attachments, use additional_target_group_attachments instead

      health_check = {
        enabled             = true
        healthy_threshold   = var.health_check_healthy_threshold
        unhealthy_threshold = var.health_check_unhealthy_threshold
        timeout             = var.health_check_timeout
        interval            = var.health_check_interval
        path                = var.health_check_path
        protocol            = "HTTP"
        matcher             = "200"
      }
    }
  }

  # Target group attachments (separate from target_groups definition)
  additional_target_group_attachments = {
    az1 = {
      target_group_key = "web"
      target_id        = module.ec2_web["az1"].id
      port             = 80
    }
    az2 = {
      target_group_key = "web"
      target_id        = module.ec2_web["az2"].id
      port             = 80
    }
  }

  # Listeners
  listeners = {
    # HTTPS listener with TLS termination
    https = {
      port            = 443
      protocol        = "HTTPS"
      ssl_policy      = var.alb_ssl_policy
      certificate_arn = aws_acm_certificate.alb_cert.arn

      forward = {
        target_group_key = "web"
      }
    }

    # HTTP listener with redirect to HTTPS
    http = {
      port     = 80
      protocol = "HTTP"

      redirect = {
        port        = "443"
        protocol    = "HTTPS"
        status_code = "HTTP_301"
      }
    }
  }

  tags = local.common_tags
}
