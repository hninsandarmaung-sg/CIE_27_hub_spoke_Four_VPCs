provider "aws" {
  region = "ap-southeast-1"
}

provider "aws" {
  alias  = "tokyo"
  region = "ap-northeast-1"
}

provider "aws" {
  alias  = "ireland"
  region = "eu-west-1"
}

variable "agent_rpm_path" {
  description = "Path to the official Linux x86_64 Amazon SSM Agent RPM on the Terraform runner."
  type        = string
  default     = "amazon-ssm-agent.rpm"
}
