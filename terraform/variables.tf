variable "aws_region" {
  description = "Region to deploy into"
  type        = string
  default     = "us-east-1"
}

variable "project_name" {
  description = "Prefix for resource names and the Project tag"
  type        = string
  default     = "monlab"
}

variable "instance_type" {
  description = "Size of the web server"
  type        = string
  default     = "t3.micro"
}
variable "alert_email" {
  description = "Address that receives alarm emails"
  type        = string
}