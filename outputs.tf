output "runtime_ids" {
  value = merge(
    { for k, v in awscc_bedrockagentcore_runtime.runtime_code : k => v.agent_runtime_id },
    { for k, v in awscc_bedrockagentcore_runtime.runtime_container : k => v.agent_runtime_id }
  )
}

output "runtime_arns" {
  value = merge(
    { for k, v in awscc_bedrockagentcore_runtime.runtime_code : k => v.agent_runtime_arn },
    { for k, v in awscc_bedrockagentcore_runtime.runtime_container : k => v.agent_runtime_arn }
  )
}

output "ecr_repository_urls" {
  value = { for k, v in aws_ecr_repository.runtime : k => v.repository_url }
}

output "s3_bucket_names" {
  value = { for k, v in aws_s3_bucket.runtime : k => v.id }
}