resource "aws_iam_role" "example" {
  name = "agentcore-example-role"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action = "sts:AssumeRole"
      Effect = "Allow"
      Principal = {
        Service = "bedrock-agentcore.amazonaws.com"
      }
    }]
  })
}

module "agentcore" {
  source         = "../.."
  project_prefix = "example"
  iam_role_arn   = aws_iam_role.example.arn
  runtimes = {
    sample = {
      source_type            = "CODE"
      code_source_path       = null
      code_runtime           = "python3.11"
      code_entry_point       = "index.handler"
      execution_network_mode = "PUBLIC"
      create_endpoint        = false
      description            = "Sample runtime"
      environment_variables  = {}
      tags                   = {}
    }
  }
}