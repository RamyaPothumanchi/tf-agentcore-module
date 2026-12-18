variable "project_prefix" {
  description = "Prefix for resources"
  type        = string
  default     = "agentcore"
}

variable "tags" {
  description = "Tags"
  type        = map(string)
  default     = {}
}

variable "debug" {
  description = "Debug"
  type        = bool
  default     = false
}

variable "iam_role_arn" {
  description = "Corporate-managed IAM Role ARN"
  type        = string
}

variable "vpc_security_group_ids" {
  description = "Corporate-managed VPC Security Group IDs"
  type        = list(string)
  default     = []
}

variable "subnet_ids" {
  description = "Corporate-managed Subnet IDs"
  type        = list(string)
  default     = []
}

variable "runtimes" {
  description = "Runtimes"
  type        = map(any)
  default     = {}
}

variable "memories" {
  description = "Memories"
  type        = map(any)
  default     = {}
}

variable "gateways" {
  description = "Gateways"
  type        = map(any)
  default     = {}
}

variable "gateway_targets" {
  description = "Gateway targets"
  type        = map(any)
  default     = {}
}

variable "browsers" {
  description = "Browsers"
  type        = map(any)
  default     = {}
}

variable "code_interpreters" {
  description = "Code interpreters"
  type        = map(any)
  default     = {}
}