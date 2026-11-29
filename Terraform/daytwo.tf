terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

provider "aws" {
  region = "ap-south-1"
}

resource "aws_instance" "my_first_tf_ec2" {
  ami           = "ami-0fc046003f946a104"
  instance_type = "t3.small"

  tags = {
    Name = "madhu-ec2"
  }
}
