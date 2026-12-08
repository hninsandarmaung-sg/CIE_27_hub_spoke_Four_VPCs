# CIE — Private S3 with four VPCs

## Project overview

Ireland၊ Tokyo နဲ့ Singapore private EC2 သုံးလုံးက Singapore private S3 buckets ထဲက ဖိုင်တွေကို VPC peering နဲ့ S3 interface endpoint တစ်ဆင့် download လုပ်နိုင်တာကို စမ်းသပ်တဲ့ lab ပါ။ EC2 တွေမှာ public IP မရှိပါ။ Lab VPC တွေမှာ internet gateway နဲ့ NAT gateway မပါပါ။

ဒီ version မှာ Amazon Linux 2023 AMI ထဲမှာ ပါပြီးသား SSM Agent နဲ့ Session Manager ဝင်ပါတယ်။ EC2 startup မှာ RPM download သို့မဟုတ် reinstall မလုပ်ပါ။ Terraform က sample ဖိုင်နဲ့ RPM ကို Singapore bucket နှစ်ခုထဲ တင်ပေးပြီး EC2 session ထဲကနေ download ကို ကိုယ်တိုင်စမ်းနိုင်ပါတယ်။

## Architecture

| VPC | Region | CIDR | Resources |
| --- | --- | --- | --- |
| Singapore hub | ap-southeast-1 | 10.0.0.0/24 | S3 interface endpoints သုံးခု |
| Singapore spoke | ap-southeast-1 | 10.10.1.0/24 | Private EC2၊ ssm နဲ့ ssmmessages |
| Tokyo spoke | ap-northeast-1 | 172.16.1.0/24 | Private EC2၊ ssm နဲ့ ssmmessages |
| Ireland spoke | eu-west-1 | 192.168.1.0/24 | Private EC2၊ ssm နဲ့ ssmmessages |

~~~mermaid
flowchart TB
  SG["Singapore spoke EC2"] -->|"VPC peering"| SGEP["Singapore hub · Singapore endpoint"]
  JP["Tokyo spoke EC2"] -->|"VPC peering"| JPEP["Singapore hub · Tokyo endpoint"]
  IE["Ireland spoke EC2"] -->|"VPC peering"| IEEP["Singapore hub · Ireland endpoint"]
  SGEP --> S3["Singapore S3 buckets · sample file and agent RPM"]
  JPEP --> S3
  IEEP --> S3
~~~

Ireland ရဲ့ Session Manager shell က eu-west-1 ရဲ့ SSM endpoints ကို သုံးပါတယ်။ S3 download က ap-southeast-1 မှာရှိတဲ့ S3 bucket ကို Singapore hub endpoint ကနေ ဆက်သွယ်ပါတယ်။ Spoke တစ်ခုစီအတွက် hub endpoint သီးသန့်ရှိပြီး security group က သက်ဆိုင်ရာ CIDR မှ TCP 443 ကို ခွင့်ပြုပါတယ်။ Endpoint policy နဲ့ EC2 IAM policy က သတ်မှတ်ထားတဲ့ object နှစ်ခုအတွက် GetObject ခွင့်ပေးပါတယ်။

## Files

| ဖိုင် | တာဝန် |
| --- | --- |
| versions.tf | Terraform နဲ့ AWS provider version requirements သတ်မှတ်တယ်။ |
| .terraform.lock.hcl | Terraform init ရွေးထားတဲ့ provider version နဲ့ checksums သိမ်းတယ်။ |
| providers.tf | Singapore၊ Tokyo နဲ့ Ireland provider တွေနဲ့ RPM path input သတ်မှတ်တယ်။ |
| hub.tf | Hub VPC၊ subnet၊ route table၊ spoke CIDR သုံးခု၊ S3 endpoints၊ HTTPS rules၊ endpoint policy နဲ့ DNS URL တည်ဆောက်တယ်။ |
| spokes.tf | Spoke module တစ်ခုစီကို သက်ဆိုင်ရာ regional provider နဲ့ ခေါ်တယ်။ |
| storage-iam.tf | Private S3 buckets နှစ်ခု၊ sample ဖိုင်၊ RPM၊ IAM role၊ policies နဲ့ instance profile တည်ဆောက်တယ်။ |
| modules/spoke/main.tf | Spoke VPC၊ subnet၊ peering၊ အသွားအပြန် routes၊ SSM endpoints နဲ့ private EC2 တည်ဆောက်တယ်။ |
| modules/spoke/variables.tf | Spoke module လိုအပ်တဲ့ inputs သတ်မှတ်တယ်။ |
| outputs.tf | Session commands၊ S3 download commands၊ RPM checksum နဲ့ network IDs ပြတယ်။ |
| .gitignore | Local Terraform state၊ plan နဲ့ RPM ကို Git ထဲ မတင်မိအောင် ဖယ်ထားတယ်။ |
| README.md | ဒီ deploy နဲ့ verification guide ပါ။ |

ဒီ version မှာ bootstrap.sh.tftpl၊ EC2 user_data နဲ့ ဆက်စပ် spoke inputs တွေကို ဖြုတ်ထားပါတယ်။ Peering count ကို plan မှာ သိနိုင်အောင် Region input ကို ဆက်သုံးထားပြီး endpoint URL ထဲက wildcard prefix ဖယ်ထားပါတယ်။

## 1. WSL ပြင်ဆင်ပါ

Terraform 1.12+၊ AWS CLI v2၊ Session Manager plugin၊ Python 3 နဲ့ curl လိုပါတယ်။ Lab ရဲ့ AWS account တစ်ခုတည်းကို Region သုံးခုအတွက် သုံးပါ။ WSL ကို providers.tf ရှိတဲ့ folder မှာဖွင့်ပါ။ Named AWS profile သုံးရင် AWS_PROFILE ကို အရင် export လုပ်ပါ။

~~~bash
aws sts get-caller-identity
terraform version
aws --version
session-manager-plugin
python3 --version
~~~

တည်ဆောက်ပြီးသား lab ကို update လုပ်ရင် **လက်ရှိ project folder နဲ့ state ကို ဆက်သုံးပါ**။ ZIP ထဲမှ hub.tf၊ spokes.tf၊ outputs.tf နဲ့ modules/spoke/ ထဲက .tf ဖိုင်နှစ်ခုကို လက်ရှိ project ထဲ အစားထိုးပါ။ Template ဟောင်းကို ဖျက်နိုင်ပါတယ်။ ကိုယ်တိုင်ပြင်ထားတဲ့ code ရှိရင် diff ကြည့်ပြီး merge လုပ်ပါ။ Update plan မှာ EC2 stop/start သို့မဟုတ် replacement ရှိမရှိ စစ်ပါ။

## 2. RPM ကို WSL ထဲမှာ ထည့်ပါ

ရှိပြီးသား amazon-ssm-agent.rpm ကို ဆက်သုံးနိုင်ပါတယ်။ ဖိုင်မရှိသေးရင် project folder မှာ download လုပ်ပါ။ Terraform က ဒီဖိုင်ကို S3 bucket ထဲတင်ပြီး EC2 မှာ manual test လုပ်နိုင်အောင် ပြင်ဆင်ပေးပါတယ်။

~~~bash
curl --fail --location --retry 3 \
  https://s3.ap-southeast-1.amazonaws.com/amazon-ssm-ap-southeast-1/latest/linux_amd64/amazon-ssm-agent.rpm \
  --output amazon-ssm-agent.rpm
ls -lh amazon-ssm-agent.rpm
~~~

## 3. Terraform deploy လုပ်ပါ

~~~bash
terraform init
terraform validate
terraform plan -out=lab.tfplan
~~~

Fresh deployment မှာ VPC ၄ ခု၊ EC2 ၃ လုံး၊ peerings ၃ ခု၊ S3 buckets ၂ ခုနဲ့ interface endpoints ၉ ခုကို မျှော်လင့်နိုင်ပါတယ်။ Plan ကို စစ်ပြီးမှ apply လုပ်ပါ။

~~~bash
terraform apply lab.tfplan
terraform output network
terraform output s3_interface_endpoint_urls
~~~

## 4. Ireland EC2 ကနေ hellocloud.txt ကို စမ်းပါ

**WSL မှာ** ဒီ commands နှစ်ကြောင်းနဲ့ လက်ရှိ instance ID၊ endpoint URL နဲ့ bucket name ပါတဲ့ command အမှန်တွေ ထုတ်ပါ။

~~~bash
spoke=ireland
terraform output -json session_commands | python3 -c 'import json, sys; print(json.load(sys.stdin)[sys.argv[1]])' "$spoke"
terraform output -json download_sample_commands | python3 -c 'import json, sys; print(json.load(sys.stdin)[sys.argv[1]])' "$spoke"
~~~

1. ပထမဆုံး ထွက်လာတဲ့ aws ssm start-session command ကို **WSL မှာ** run ပါ။
2. Session ဖွင့်ပြီးသွားရင် ဒုတိယ ထွက်လာတဲ့ aws s3api get-object command ကို **EC2 shell ထဲမှာ** run ပါ။
3. **EC2 shell ထဲမှာ** အောက်က checks လုပ်ပါ။

~~~bash
cat /tmp/hellocloud.txt
sudo systemctl is-active amazon-ssm-agent
~~~

မျှော်လင့်ရမယ့် output က Hello Cloud from the Singapore S3 interface endpoint! နဲ့ active ပါ။ Tokyo နဲ့ Singapore ကို စမ်းချင်ရင် WSL မှာ spoke=tokyo သို့မဟုတ် spoke=singapore ပြောင်းပြီး တူညီတဲ့အဆင့်တွေ လုပ်ပါ။

## 5. RPM download နဲ့ checksum စစ်ပါ

EC2 session ကို ဖွင့်ထားပြီး WSL terminal နောက်တစ်ခုမှာ အောက်ကအတိုင်း download command နဲ့ expected SHA-256 ကို ထုတ်ပါ။

~~~bash
terraform output -json download_agent_commands | python3 -c 'import json, sys; print(json.load(sys.stdin)["ireland"])'
terraform output -raw agent_sha256
printf '\n'
~~~

ထွက်လာတဲ့ download command ကို **Ireland EC2 shell** မှာ run ပါ။ ပြီးရင် EC2 shell မှာ checksum ထုတ်ပါ။

~~~bash
sha256sum /tmp/amazon-ssm-agent.rpm
~~~

EC2 မှာပြတဲ့ ပထမဆုံးစာလုံးတွဲကို WSL က expected SHA-256 နဲ့ တိုက်စစ်ပါ။ တူရင် RPM download အောင်မြင်ပြီး ဖိုင်ကိုက်ညီပါတယ်။ ဒီ test အတွက် RPM ကို install လုပ်စရာ မလိုပါ။

## 6. AWS network verification

WSL မှာ terraform output network က VPC၊ route table၊ peering နဲ့ endpoint IDs တွေကို သုံးပြီး AWS Console မှာ စစ်ပါ။

| ဘယ်မှာစစ်မလဲ | မျှော်လင့်ရမယ့်ရလဒ် |
| --- | --- |
| Ireland EC2 console | Instance က Ireland spoke VPC ထဲမှာ ရှိပြီး public IPv4 မရှိပါ။ |
| Ireland VPC Peering | Hub peering status က Active ဖြစ်ပါတယ်။ |
| Ireland route table | 10.0.0.0/24 ကို Ireland peering ID ဆီ route လုပ်ပါတယ်။ |
| Singapore hub route table | 192.168.1.0/24 ကို တူညီတဲ့ Ireland peering ID ဆီ route လုပ်ပါတယ်။ |
| Singapore VPC Endpoints | Ireland အတွက် S3 interface endpoint က Available ဖြစ်ပါတယ်။ |
| Ireland SSM session | Shell ဖွင့်နိုင်ရင် Ireland ရဲ့ SSM ချိတ်ဆက်မှု အလုပ်လုပ်ပါတယ်။ |
| Ireland S3 download | ဖိုင်ရရင် Ireland ကနေ Singapore S3 ဆီ private path အလုပ်လုပ်ပါတယ်။ |

TargetNotConnected ဖြစ်ရင် Region၊ EC2 instance role နဲ့ spoke SSM endpoints စစ်ပါ။ S3 timeout ဖြစ်ရင် endpoint URL၊ peering၊ routes နဲ့ TCP 443 rules စစ်ပါ။ AccessDenied ဖြစ်ရင် endpoint policy၊ EC2 role နဲ့ object key စစ်ပါ။

## Cleanup

Lab resources တွေက charges ဖြစ်နိုင်ပါတယ်။ Lab ဖျက်မယ်ဆိုရင် လက်ရှိ Terraform folder မှာ terraform plan -destroy ကို review လုပ်ပြီး terraform destroy ကို run ပါ။
