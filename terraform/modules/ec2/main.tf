data "aws_ami" "al2023" {
  most_recent = true
  owners      = ["amazon"]
  filter {
    name   = "name"
    values = ["al2023-ami-2023.*-x86_64"]
  }
  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

resource "aws_instance" "this" {
  # checkov:skip=CKV2_AWS_41:Learner Lab denies IAM role creation and EC2 profile association.
  ami                         = data.aws_ami.al2023.id
  instance_type               = var.instance_type
  subnet_id                   = var.subnet_id
  vpc_security_group_ids      = [var.security_group_id]
  key_name                    = var.key_name
  associate_public_ip_address = var.associate_public_ip


  metadata_options {
    http_tokens = "required" # bắt buộc IMDSv2
  }
  root_block_device {
    encrypted = true
  }
  ebs_optimized = true

  tags = { Name = var.name }

  monitoring = true

  lifecycle {
    ignore_changes = [ami, ebs_optimized] # không thay EC2 khi AWS ra AMI mới
  }
}
