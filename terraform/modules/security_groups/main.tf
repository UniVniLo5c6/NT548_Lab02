resource "aws_security_group" "public_ec2" {
  # checkov:skip=CKV2_AWS_5:EC2 attachment is passed through module outputs and verified in AWS.
  name        = "${var.name}-public-ec2-sg"
  description = "Allow SSH from my IP only"
  vpc_id      = var.vpc_id

  ingress {
    description     = "SSH from my IP"
    from_port       = 22
    to_port         = 22
    protocol        = "tcp"
    cidr_blocks     = [var.my_ip_cidr]
    prefix_list_ids = ["pl-0e4bcff02b13bef1e"]
  }
  egress {
    description = "SSH to private subnet"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = [var.private_subnet_cidr]
  }
  tags = { Name = "${var.name}-public-ec2-sg" }
}

resource "aws_security_group" "private_ec2" {
  # checkov:skip=CKV2_AWS_5:EC2 attachment is passed through module outputs and verified in AWS.
  name        = "${var.name}-private-ec2-sg"
  description = "Allow SSH from Public EC2 SG only"
  vpc_id      = var.vpc_id

  ingress {
    description     = "SSH from Public EC2"
    from_port       = 22
    to_port         = 22
    protocol        = "tcp"
    security_groups = [aws_security_group.public_ec2.id]
  }
  egress {
    description = "HTTPS through NAT Gateway"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
  tags = { Name = "${var.name}-private-ec2-sg" }
}
