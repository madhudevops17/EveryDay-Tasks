# day one - my first try, commented out

# why i commented this:
# terraform reads all .tf files in same folder together.
# daytwo.tf also has provider "aws", so it will give duplicate provider error.

# my mistake on day one:
# i wrote  resource "aws instance" { }
# resource needs 2 labels -> type and name
# correct way:  resource "aws_instance" "my_ec2" { }
# type uses _ not space, and name also no spaces

# from next day i will create new folder for every day

# provider "aws" {
#   region = "ap-south-1"
# }
#
# resource "aws_instance" "my_ec2" {
#   ami           = "ami-xxxxxxxx"
#   instance_type = "t3.micro"
# }
