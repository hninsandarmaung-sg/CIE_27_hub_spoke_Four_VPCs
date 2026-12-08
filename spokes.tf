module "singapore" {
  source    = "./modules/spoke"
  providers = { aws = aws, aws.hub = aws }

  name                  = "singapore"
  region                = "ap-southeast-1"
  cidr                  = local.spokes["singapore"]
  hub_vpc_id            = aws_vpc.hub.id
  hub_cidr              = local.hub_cidr
  hub_route_table_id    = aws_route_table.hub.id
  instance_profile_name = aws_iam_instance_profile.ssm.name

  depends_on = [
    aws_iam_role_policy_attachment.ssm,
    aws_iam_role_policy.s3,
    aws_vpc_security_group_ingress_rule.s3_from_spokes,
    aws_s3_bucket_public_access_block.lab,
  ]
}

module "tokyo" {
  source    = "./modules/spoke"
  providers = { aws = aws.tokyo, aws.hub = aws }

  name                  = "tokyo"
  region                = "ap-northeast-1"
  cidr                  = local.spokes["tokyo"]
  hub_vpc_id            = aws_vpc.hub.id
  hub_cidr              = local.hub_cidr
  hub_route_table_id    = aws_route_table.hub.id
  instance_profile_name = aws_iam_instance_profile.ssm.name

  depends_on = [
    aws_iam_role_policy_attachment.ssm,
    aws_iam_role_policy.s3,
    aws_vpc_security_group_ingress_rule.s3_from_spokes,
    aws_s3_bucket_public_access_block.lab,
  ]
}

module "ireland" {
  source    = "./modules/spoke"
  providers = { aws = aws.ireland, aws.hub = aws }

  name                  = "ireland"
  region                = "eu-west-1"
  cidr                  = local.spokes["ireland"]
  hub_vpc_id            = aws_vpc.hub.id
  hub_cidr              = local.hub_cidr
  hub_route_table_id    = aws_route_table.hub.id
  instance_profile_name = aws_iam_instance_profile.ssm.name

  depends_on = [
    aws_iam_role_policy_attachment.ssm,
    aws_iam_role_policy.s3,
    aws_vpc_security_group_ingress_rule.s3_from_spokes,
    aws_s3_bucket_public_access_block.lab,
  ]
}
