locals {
  module_version = "1.0.0"
  merged_tags = merge(
    var.tags,
    { ModuleVersion = local.module_version }
  )
  debug_runtimes = merge(
    {
      for name, config in var.runtimes : name => {
        id           = awscc_bedrockagentcore_runtime.runtime_code[name].agent_runtime_id
        arn          = awscc_bedrockagentcore_runtime.runtime_code[name].agent_runtime_arn
        version      = awscc_bedrockagentcore_runtime.runtime_code[name].agent_runtime_version
        endpoint_id  = try(awscc_bedrockagentcore_runtime_endpoint.runtime[name].id, null)
        endpoint_arn = try(awscc_bedrockagentcore_runtime_endpoint.runtime[name].agent_runtime_endpoint_arn, null)
        env_vars     = config.environment_variables
      }
      if config.source_type == "CODE"
    },
    {
      for name, config in var.runtimes : name => {
        id           = awscc_bedrockagentcore_runtime.runtime_container[name].agent_runtime_id
        arn          = awscc_bedrockagentcore_runtime.runtime_container[name].agent_runtime_arn
        version      = awscc_bedrockagentcore_runtime.runtime_container[name].agent_runtime_version
        endpoint_id  = try(awscc_bedrockagentcore_runtime_endpoint.runtime[name].id, null)
        endpoint_arn = try(awscc_bedrockagentcore_runtime_endpoint.runtime[name].agent_runtime_endpoint_arn, null)
        env_vars     = config.environment_variables
      }
      if config.source_type == "CONTAINER"
    }
  )
  debug_memories = {
    for name, config in var.memories : name => {
      id  = awscc_bedrockagentcore_memory.memory[name].id
      arn = awscc_bedrockagentcore_memory.memory[name].memory_arn
    }
  }
  debug_gateways = {
    for name, config in var.gateways : name => {
      id  = awscc_bedrockagentcore_gateway.gateway[name].id
      arn = awscc_bedrockagentcore_gateway.gateway[name].gateway_arn
      url = awscc_bedrockagentcore_gateway.gateway[name].gateway_url
    }
  }
  debug_browsers = {
    for name, config in var.browsers : name => {
      id  = awscc_bedrockagentcore_browser_custom.browser[name].id
      arn = awscc_bedrockagentcore_browser_custom.browser[name].browser_arn
    }
  }
  debug_code_interpreters = {
    for name, config in var.code_interpreters : name => {
      id  = awscc_bedrockagentcore_code_interpreter_custom.code_interpreter[name].id
      arn = awscc_bedrockagentcore_code_interpreter_custom.code_interpreter[name].code_interpreter_arn
    }
  }
  debug_gateway_targets = {
    for name, config in var.gateway_targets : name => {
      target_id = aws_bedrockagentcore_gateway_target.gateway_target[name].target_id
      name      = aws_bedrockagentcore_gateway_target.gateway_target[name].name
    }
  }
  debug_ecr_repositories = {
    for name, config in var.runtimes : name => aws_ecr_repository.runtime[name].repository_url
    if config.source_type == "CONTAINER" && config.container_source_path != null
  }
}