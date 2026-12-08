resource "aws_s3_bucket" "lab" {
  for_each      = toset(["agent", "sample"])
  bucket_prefix = "cie-${each.key}-"
}

resource "aws_s3_bucket_public_access_block" "lab" {
  for_each                = aws_s3_bucket.lab
  bucket                  = each.value.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_object" "agent" {
  bucket      = aws_s3_bucket.lab["agent"].id
  key         = "amazon-ssm-agent.rpm"
  source      = var.agent_rpm_path
  source_hash = filemd5(var.agent_rpm_path)
}

resource "aws_s3_object" "sample" {
  bucket  = aws_s3_bucket.lab["sample"].id
  key     = "hellocloud.txt"
  content = "Hello Cloud from the Singapore S3 interface endpoint!"
}

locals {
  object_arns = [
    "${aws_s3_bucket.lab["agent"].arn}/${aws_s3_object.agent.key}",
    "${aws_s3_bucket.lab["sample"].arn}/${aws_s3_object.sample.key}",
  ]
}

resource "aws_iam_role" "session_manager" {
  name_prefix = "cie-ssm-"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Action    = "sts:AssumeRole"
      Principal = { Service = "ec2.amazonaws.com" }
    }]
  })
}

resource "aws_iam_role_policy_attachment" "ssm" {
  role       = aws_iam_role.session_manager.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_role_policy" "s3" {
  role = aws_iam_role.session_manager.name
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = "s3:GetObject"
      Resource = local.object_arns
    }]
  })
}

resource "aws_iam_instance_profile" "ssm" {
  name_prefix = "cie-ssm-"
  role        = aws_iam_role.session_manager.name
}
