locals {
  hub_cidr = "10.0.0.0/24"
  spokes = {
    singapore = "10.10.1.0/24"
    tokyo     = "172.16.1.0/24"
    ireland   = "192.168.1.0/24"
  }
}

resource "aws_vpc" "hub" {
  cidr_block           = local.hub_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true
  tags                 = { Name = "cie-singapore-hub" }
}

resource "aws_subnet" "hub" {
  vpc_id     = aws_vpc.hub.id
  cidr_block = local.hub_cidr
  tags       = { Name = "cie-hub-endpoints" }
}

resource "aws_route_table" "hub" {
  vpc_id = aws_vpc.hub.id
}

resource "aws_route_table_association" "hub" {
  subnet_id      = aws_subnet.hub.id
  route_table_id = aws_route_table.hub.id
}

resource "aws_security_group" "s3_endpoint" {
  for_each = local.spokes
  name     = "cie-hub-s3-endpoint-${each.key}"
  vpc_id   = aws_vpc.hub.id
}

resource "aws_vpc_security_group_ingress_rule" "s3_from_spokes" {
  for_each          = local.spokes
  security_group_id = aws_security_group.s3_endpoint[each.key].id
  cidr_ipv4         = each.value
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
}

resource "aws_vpc_endpoint" "s3" {
  for_each            = local.spokes
  vpc_id              = aws_vpc.hub.id
  service_name        = "com.amazonaws.ap-southeast-1.s3"
  vpc_endpoint_type   = "Interface"
  private_dns_enabled = false
  subnet_ids          = [aws_subnet.hub.id]
  security_group_ids  = [aws_security_group.s3_endpoint[each.key].id]
  tags                = { Name = "cie-hub-s3-${each.key}" }

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = "*"
      Action    = ["s3:GetObject"]
      Resource  = local.object_arns
      Condition = {
        ArnEquals = {
          "aws:PrincipalArn" = aws_iam_role.session_manager.arn
        }
      }
    }]
  })
}

locals {
  s3_url_by_spoke = {
    for spoke, endpoint in aws_vpc_endpoint.s3 :
    spoke => "https://bucket.${trimprefix(endpoint.dns_entry[0].dns_name, "*.")}"
  }
}
