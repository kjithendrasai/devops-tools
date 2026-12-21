env                 = "dev"
vpc_cidr            = "10.60.0.0/16"
public_subnet_cidrs = ["10.60.1.0/24", "10.60.2.0/24"]
instance_type       = "t2.micro"
allowed_cidr        = "203.0.113.10/32" # replace with your public IP /32
