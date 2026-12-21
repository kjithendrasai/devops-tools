output "vpc_id" {
  value = module.vpc.vpc_id
}

output "web_public_ip" {
  value = module.web.public_ip
}

output "web_url" {
  value = "http://${module.web.public_ip}"
}

output "artifacts_bucket" {
  value = module.artifacts.bucket_name
}
