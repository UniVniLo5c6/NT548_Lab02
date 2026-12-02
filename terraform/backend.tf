terraform {
  backend "s3" {
    bucket       = "nt548-lab02-tfstate-20261202111057-19145"
    key          = "lab02/terraform.tfstate"
    region       = "us-east-1"
    encrypt      = true
    use_lockfile = true
  }
}
