output "session_commands" {
  value = {
    singapore = module.singapore.session_command
    tokyo     = module.tokyo.session_command
    ireland   = module.ireland.session_command
  }
}

output "s3_interface_endpoint_urls" {
  value = local.s3_url_by_spoke
}

output "download_sample_commands" {
  value = {
    for spoke, url in local.s3_url_by_spoke :
    spoke => "aws s3api get-object --region ap-southeast-1 --endpoint-url '${url}' --bucket '${aws_s3_bucket.lab["sample"].id}' --key hellocloud.txt /tmp/hellocloud.txt"
  }
}

output "network" {
  value = {
    hub = {
      vpc_id          = aws_vpc.hub.id
      route_table_id  = aws_route_table.hub.id
      s3_endpoint_ids = { for spoke, endpoint in aws_vpc_endpoint.s3 : spoke => endpoint.id }
    }
    singapore = module.singapore.network
    tokyo     = module.tokyo.network
    ireland   = module.ireland.network
  }
}

output "download_agent_commands" {
  value = {
    for spoke, url in local.s3_url_by_spoke :
    spoke => "aws s3api get-object --region ap-southeast-1 --endpoint-url '${url}' --bucket '${aws_s3_bucket.lab["agent"].id}' --key '${aws_s3_object.agent.key}' /tmp/amazon-ssm-agent.rpm"
  }
}

output "agent_sha256" {
  value = filesha256(var.agent_rpm_path)
}
