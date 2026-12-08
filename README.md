# CIE Private S3 with Four VPCs

## Overview

This lab lets private EC2 instances in Singapore, Tokyo, and Ireland download files from two private S3 buckets in Singapore. Each spoke reaches its assigned S3 interface endpoint in the Singapore hub through VPC peering. The EC2 instances have no public IP addresses. The lab VPCs have no internet gateway or NAT gateway.

This version uses the SSM Agent already installed on the Amazon Linux 2023 AMI. Terraform uploads the sample file and the agent RPM to separate buckets. You can test both downloads manually from an EC2 Session Manager shell.

##CIDR
Singapore ->	ap-southeast-1 ->	10.10.1.0/24
Tokyo	    ->  ap-northeast-1 ->	172.16.1.0/24
Ireland	  ->  eu-west-1	     -> 192.168.1.0/24


An Ireland Session Manager shell uses the Ireland SSM endpoints in eu-west-1. A download started inside that shell uses the Ireland-assigned S3 endpoint in the Singapore hub and sends the S3 request to ap-southeast-1. Each hub endpoint’s security group allows TCP 443 from its assigned spoke CIDR. The endpoint policy and the EC2 role allow GetObject on the two designated objects.

## Project files

| File | Purpose |
| --- | --- |
| versions.tf | Declares the Terraform and AWS provider version requirements. |
| .terraform.lock.hcl | Records the selected provider version and checksums. |
| providers.tf | Configures the Singapore, Tokyo, and Ireland providers and declares the local RPM path input. |
| hub.tf | Defines the hub VPC, subnet, route table, spoke CIDRs, S3 endpoints, HTTPS rules, endpoint policy, and S3 endpoint URLs. |
| spokes.tf | Calls the spoke module once for each Region using the appropriate AWS provider. |
| storage-iam.tf | Creates the two private S3 buckets, sample object, RPM object, EC2 IAM role, policies, and instance profile. |
| modules/spoke/main.tf | Creates the spoke VPC, private subnet, peering, routes in both directions, SSM endpoints, and private EC2 instance. |
| modules/spoke/variables.tf | Declares the spoke module inputs. |
| outputs.tf | Prints Session Manager and S3 download commands, the RPM checksum, and network resource IDs. |
| .gitignore | Excludes local Terraform state, saved plans, and the downloaded RPM from Git. |
| README.md | Provides deployment and verification instructions. |

This version removes bootstrap.sh.tftpl, EC2 user data, and the associated module inputs. Each spoke’s explicit Region input lets Terraform determine whether a separate peering accepter is needed during planning. The endpoint URL expression strips a leading DNS wildcard before constructing the S3 bucket URL.

## 1. Prepare WSL

Use Terraform 1.12 or later, AWS CLI v2, the Session Manager plugin, Python 3, and curl. Use the same AWS account across the three Regions. In WSL, open the folder containing providers.tf. If you use a named AWS profile, export AWS_PROFILE before running AWS CLI or Terraform.

~~~bash
aws sts get-caller-identity
terraform version
aws --version
session-manager-plugin
python3 --version
~~~

**Updating an existing deployment?** Keep your existing project folder and Terraform state. Copy hub.tf, spokes.tf, outputs.tf, modules/spoke/main.tf, and modules/spoke/variables.tf from the no-bootstrap ZIP into that folder. You can remove the old template after replacing these files. Compare and merge any local changes. Review the plan for EC2 stop/start or replacement before applying.

## 2. Put the agent RPM in the project folder

Reuse your existing amazon-ssm-agent.rpm or download it from WSL. Terraform uploads this file to the agent bucket so you can test the download from an EC2 shell.

~~~bash
curl --fail --location --retry 3 \
  https://s3.ap-southeast-1.amazonaws.com/amazon-ssm-ap-southeast-1/latest/linux_amd64/amazon-ssm-agent.rpm \
  --output amazon-ssm-agent.rpm
ls -lh amazon-ssm-agent.rpm
~~~

## 3. Plan and deploy

~~~bash
terraform init
terraform validate
terraform plan -out=lab.tfplan
~~~

For a fresh deployment, expect four VPCs, three EC2 instances, three peering connections, two S3 buckets, and nine interface endpoints. Review the plan before applying.

~~~bash
terraform apply lab.tfplan
terraform output network
terraform output s3_interface_endpoint_urls
~~~

## 4. Download hellocloud.txt from Ireland

In **WSL**, print the commands containing your deployed instance ID, endpoint URL, and bucket name.

~~~bash
spoke=ireland
terraform output -json session_commands | python3 -c 'import json, sys; print(json.load(sys.stdin)[sys.argv[1]])' "$spoke"
terraform output -json download_sample_commands | python3 -c 'import json, sys; print(json.load(sys.stdin)[sys.argv[1]])' "$spoke"
~~~

1. Run the first printed command in **WSL** to open a Session Manager shell on the Ireland EC2.
2. Run the second printed command **inside that EC2 shell** to download the file.
3. Run these checks inside the same EC2 shell.

~~~bash
cat /tmp/hellocloud.txt
sudo systemctl is-active amazon-ssm-agent
~~~

Expect the message **Hello Cloud from the Singapore S3 interface endpoint!** and an agent status of **active**. To test the other spokes, change spoke=ireland to spoke=tokyo or spoke=singapore and repeat.

## 5. Verify the agent RPM download

Keep the EC2 session open. In another WSL terminal, print the Ireland RPM download command and the expected SHA-256 digest.

~~~bash
terraform output -json download_agent_commands | python3 -c 'import json, sys; print(json.load(sys.stdin)["ireland"])'
terraform output -raw agent_sha256
printf '\n'
~~~

Run the printed download command **inside the Ireland EC2 shell**. Then calculate the digest there.

~~~bash
sha256sum /tmp/amazon-ssm-agent.rpm
~~~

Compare the first field of the output with the SHA-256 digest printed in WSL. A match confirms that the downloaded RPM matches the file Terraform uploaded. You can finish this test with the preinstalled SSM Agent.

## 6. Verify the AWS network

Run terraform output network in WSL and use the returned IDs to find the resources in the AWS Console.

| Where to check | Expected result |
| --- | --- |
| Ireland EC2 | The instance is in the Ireland spoke VPC and has no public IPv4 address. |
| Ireland VPC peering | The connection to the Singapore hub is Active. |
| Ireland route table | 10.0.0.0/24 points to the Ireland-to-hub peering connection. |
| Singapore hub route table | 192.168.1.0/24 points back through the same peering connection. |
| Singapore VPC endpoints | The Ireland-assigned S3 interface endpoint is Available. |
| Ireland Session Manager | A shell opens successfully on the Ireland instance. |
| Ireland S3 download | The file downloads successfully through the Singapore endpoint. |

For TargetNotConnected, check the Region, EC2 role, and local SSM endpoints. For an S3 timeout, check the endpoint URL, peering status, routes in both directions, and TCP 443 security-group rules. For AccessDenied, check the endpoint policy, EC2 role, and object key.

## Cleanup

Lab resources can incur charges. When you are ready to remove the lab, review terraform plan -destroy from the same project folder and then run terraform destroy.


## Verification screenshot
File: Ses27_hub_spoke_ssmagent_interface_endpoint.docx


## Exclidraw diagram
File: hub-spoke-ssm-interface-endpoint.png