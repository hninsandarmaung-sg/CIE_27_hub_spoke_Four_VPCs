terraform {
  required_providers {
    aws = {
      source                = "hashicorp/aws"
      configuration_aliases = [aws.hub]
    }
  }
}

data "aws_ssm_parameter" "ami" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
}

locals {
  prefix            = "cie-${var.name}-spoke"
  active_peering_id = var.region == "ap-southeast-1" ? aws_vpc_peering_connection.hub.id : aws_vpc_peering_connection_accepter.hub[0].id
}

resource "aws_vpc" "spoke" {
  cidr_block           = var.cidr
  enable_dns_support   = true
  enable_dns_hostnames = true
  tags                 = { Name = local.prefix }
}

resource "aws_subnet" "private" {
  vpc_id     = aws_vpc.spoke.id
  cidr_block = var.cidr
  tags       = { Name = "${local.prefix}-private" }
}

resource "aws_route_table" "private" {
  vpc_id = aws_vpc.spoke.id
}

resource "aws_route_table_association" "private" {
  subnet_id      = aws_subnet.private.id
  route_table_id = aws_route_table.private.id
}

resource "aws_vpc_peering_connection" "hub" {
  vpc_id      = aws_vpc.spoke.id
  peer_vpc_id = var.hub_vpc_id
  peer_region = var.region == "ap-southeast-1" ? null : "ap-southeast-1"
  auto_accept = var.region == "ap-southeast-1"
  tags        = { Name = "${local.prefix}-to-hub" }
}

resource "aws_vpc_peering_connection_accepter" "hub" {
  count                     = var.region == "ap-southeast-1" ? 0 : 1
  provider                  = aws.hub
  vpc_peering_connection_id = aws_vpc_peering_connection.hub.id
  auto_accept               = true
  tags                      = { Name = "${local.prefix}-to-hub" }
}

resource "aws_route" "to_hub" {
  route_table_id            = aws_route_table.private.id
  destination_cidr_block    = var.hub_cidr
  vpc_peering_connection_id = local.active_peering_id
}

resource "aws_route" "from_hub" {
  provider                  = aws.hub
  route_table_id            = var.hub_route_table_id
  destination_cidr_block    = var.cidr
  vpc_peering_connection_id = local.active_peering_id
}

resource "aws_security_group" "instance" {
  name   = "${local.prefix}-instance"
  vpc_id = aws_vpc.spoke.id
}

resource "aws_security_group" "ssm" {
  name   = "${local.prefix}-ssm"
  vpc_id = aws_vpc.spoke.id
}

resource "aws_vpc_security_group_ingress_rule" "ssm" {
  security_group_id            = aws_security_group.ssm.id
  referenced_security_group_id = aws_security_group.instance.id
  ip_protocol                  = "tcp"
  from_port                    = 443
  to_port                      = 443
}

resource "aws_vpc_security_group_egress_rule" "ssm" {
  security_group_id            = aws_security_group.instance.id
  referenced_security_group_id = aws_security_group.ssm.id
  ip_protocol                  = "tcp"
  from_port                    = 443
  to_port                      = 443
}

resource "aws_vpc_security_group_egress_rule" "s3" {
  security_group_id = aws_security_group.instance.id
  cidr_ipv4         = var.hub_cidr
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
}

resource "aws_vpc_endpoint" "ssm" {
  for_each            = toset(["ssm", "ssmmessages"])
  vpc_id              = aws_vpc.spoke.id
  service_name        = "com.amazonaws.${var.region}.${each.key}"
  vpc_endpoint_type   = "Interface"
  private_dns_enabled = true
  subnet_ids          = [aws_subnet.private.id]
  security_group_ids  = [aws_security_group.ssm.id]
}

resource "aws_instance" "private" {
  ami                         = data.aws_ssm_parameter.ami.value
  instance_type               = "t3.micro"
  subnet_id                   = aws_subnet.private.id
  associate_public_ip_address = false
  iam_instance_profile        = var.instance_profile_name
  vpc_security_group_ids      = [aws_security_group.instance.id]

  metadata_options {
    http_tokens = "required"
  }

  tags = { Name = local.prefix }

  depends_on = [
    aws_route.from_hub,
    aws_route.to_hub,
    aws_route_table_association.private,
    aws_vpc_endpoint.ssm,
    aws_vpc_security_group_egress_rule.s3,
    aws_vpc_security_group_egress_rule.ssm,
    aws_vpc_security_group_ingress_rule.ssm,
  ]
}

output "session_command" {
  value = "aws ssm start-session --region ${var.region} --target ${aws_instance.private.id}"
}

output "network" {
  value = {
    vpc_id         = aws_vpc.spoke.id
    route_table_id = aws_route_table.private.id
    peering_id     = local.active_peering_id
    instance_id    = aws_instance.private.id
  }
}
