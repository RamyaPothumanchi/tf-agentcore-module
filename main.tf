resource "random_string" "solution_prefix" {
  length  = 5
  special = false
  upper   = false
}

resource "aws_s3_object" "runtime_source_input" {
  for_each = data.archive_file.runtime_source
  bucket   = aws_s3_bucket.runtime[each.key].id
  key      = "source-input.zip"
  source   = each.value.output_path
  etag     = each.value.output_md5
  lifecycle {
    precondition {
      condition     = var.runtimes[each.key].source_type != "CODE" || each.value.output_size <= 262144000
      error_message = "CODE runtime exceeds limit"
    }
  }
}

resource "aws_ecr_repository" "runtime" {
  for_each = {
    for name, config in var.runtimes :
    name => config
    if config.source_type == "CONTAINER" && config.container_source_path != null
  }
  name                 = "${var.project_prefix}/${each.key}"
  image_tag_mutability = "MUTABLE"
  force_delete         = true
  image_scanning_configuration {
    scan_on_push = true
  }
  encryption_configuration {
    encryption_type = "AES256"
  }
  tags = local.merged_tags
}

resource "aws_ecr_lifecycle_policy" "runtime" {
  for_each   = aws_ecr_repository.runtime
  repository = each.value.name
  policy = jsonencode({
    rules = [{
      rulePriority = 1
      description  = "Keep last 10 images"
      selection = {
        tagStatus   = "any"
        countType   = "imageCountMoreThan"
        countNumber = 10
      }
      action = {
        type = "expire"
      }
    }]
  })
}

resource "aws_codebuild_project" "runtime_container" {
  for_each = {
    for name, config in var.runtimes :
    name => config
    if config.source_type == "CONTAINER" && config.container_source_path != null
  }
  name          = "${var.project_prefix}-${each.key}-container"
  service_role  = var.iam_role_arn
  build_timeout = 60
  artifacts {
    type = "NO_ARTIFACTS"
  }
  environment {
    compute_type                = "BUILD_GENERAL1_SMALL"
    image                       = "aws/codebuild/amazonlinux2-aarch64-standard:3.0"
    type                        = "ARM_CONTAINER"
    privileged_mode             = true
    image_pull_credentials_type = "CODEBUILD"
    environment_variable {
      name  = "AWS_DEFAULT_REGION"
      value = data.aws_region.current.id
    }
    environment_variable {
      name  = "AWS_ACCOUNT_ID"
      value = data.aws_caller_identity.current.account_id
    }
    environment_variable {
      name  = "IMAGE_REPO_NAME"
      value = aws_ecr_repository.runtime[each.key].name
    }
    environment_variable {
      name  = "IMAGE_TAG"
      value = each.value.container_image_tag
    }
    environment_variable {
      name  = "DOCKERFILE_NAME"
      value = each.value.container_dockerfile_name
    }
  }
  source {
    type      = "S3"
    location  = "${aws_s3_bucket.runtime[each.key].id}/source-input.zip"
    buildspec = "version: 0.2"
  }
  tags = local.merged_tags
}

resource "aws_codebuild_project" "runtime_code" {
  for_each = {
    for name, config in var.runtimes :
    name => config
    if config.source_type == "CODE" && config.code_source_path != null
  }
  name          = "${var.project_prefix}-${each.key}-code"
  service_role  = var.iam_role_arn
  build_timeout = 15
  artifacts {
    type = "NO_ARTIFACTS"
  }
  environment {
    compute_type                = "BUILD_GENERAL1_SMALL"
    image                       = "aws/codebuild/amazonlinux2-aarch64-standard:3.0"
    type                        = "ARM_CONTAINER"
    image_pull_credentials_type = "CODEBUILD"
    environment_variable {
      name  = "S3_BUCKET"
      value = aws_s3_bucket.runtime[each.key].id
    }
  }
  source {
    type      = "S3"
    location  = "${aws_s3_bucket.runtime[each.key].id}/source-input.zip"
    buildspec = "version: 0.2"
  }
  tags = local.merged_tags
}

resource "awscc_bedrockagentcore_runtime" "runtime_code" {
  for_each = {
    for name, config in var.runtimes :
    name => config
    if config.source_type == "CODE"
  }
  agent_runtime_name = each.key
  description        = each.value.description
  role_arn           = var.iam_role_arn
  agent_runtime_artifact = {
    code_configuration = {
      code = {
        s3 = {
          bucket = each.value.code_s3_bucket != null ? each.value.code_s3_bucket : aws_s3_bucket.runtime[each.key].id
          prefix = each.value.code_s3_key != null ? each.value.code_s3_key : "source.zip"
        }
      }
      entry_point = each.value.code_entry_point
      runtime     = each.value.code_runtime
    }
  }
  network_configuration = {
    network_mode = each.value.execution_network_mode
    network_mode_config = each.value.execution_network_mode == "VPC" ? {
      security_groups = var.vpc_security_group_ids
      subnets         = var.subnet_ids
    } : null
  }
  environment_variables = each.value.environment_variables
  tags                  = merge(local.merged_tags, each.value.tags)
}

resource "awscc_bedrockagentcore_runtime" "runtime_container" {
  for_each = {
    for name, config in var.runtimes :
    name => config
    if config.source_type == "CONTAINER"
  }
  agent_runtime_name = each.key
  description        = each.value.description
  role_arn           = var.iam_role_arn
  agent_runtime_artifact = {
    container_configuration = {
      container_uri = each.value.container_image_uri != null ? each.value.container_image_uri : "${data.aws_caller_identity.current.account_id}.dkr.ecr.${data.aws_region.current.id}.amazonaws.com/${aws_ecr_repository.runtime[each.key].name}:${each.value.container_image_tag}"
    }
  }
  network_configuration = {
    network_mode = each.value.execution_network_mode
    network_mode_config = each.value.execution_network_mode == "VPC" ? {
      security_groups = var.vpc_security_group_ids
      subnets         = var.subnet_ids
    } : null
  }
  environment_variables = each.value.environment_variables
  tags                  = merge(local.merged_tags, each.value.tags)
}

resource "awscc_bedrockagentcore_runtime_endpoint" "runtime" {
  for_each = {
    for name, config in var.runtimes :
    name => config
    if config.create_endpoint
  }
  name        = "${each.key}_endpoint"
  description = each.value.endpoint_description
  agent_runtime_id = try(
    awscc_bedrockagentcore_runtime.runtime_code[each.key].agent_runtime_id,
    awscc_bedrockagentcore_runtime.runtime_container[each.key].agent_runtime_id
  )
  tags = merge(local.merged_tags, each.value.tags)
}

resource "awscc_bedrockagentcore_memory" "memory" {
  for_each                  = var.memories
  name                      = each.key
  description               = each.value.description
  event_expiry_duration     = each.value.event_expiry_duration
  encryption_key_arn        = each.value.encryption_key_arn
  memory_execution_role_arn = var.iam_role_arn
  memory_strategies = [
    for strategy in each.value.strategies : {
      semantic_memory_strategy = strategy.semantic_memory_strategy != null ? {
        name        = strategy.semantic_memory_strategy.name
        description = strategy.semantic_memory_strategy.description
        namespaces  = strategy.semantic_memory_strategy.namespaces
      } : null
      summary_memory_strategy = strategy.summary_memory_strategy != null ? {
        name        = strategy.summary_memory_strategy.name
        description = strategy.summary_memory_strategy.description
        namespaces  = strategy.summary_memory_strategy.namespaces
      } : null
      user_preference_memory_strategy = strategy.user_preference_memory_strategy != null ? {
        name        = strategy.user_preference_memory_strategy.name
        description = strategy.user_preference_memory_strategy.description
        namespaces  = strategy.user_preference_memory_strategy.namespaces
      } : null
      custom_memory_strategy = null
    }
  ]
  tags = merge(local.merged_tags, each.value.tags)
}

resource "awscc_bedrockagentcore_gateway" "gateway" {
  for_each        = var.gateways
  name            = each.key
  description     = each.value.description
  role_arn        = var.iam_role_arn
  authorizer_type = each.value.authorizer_type
  protocol_type   = each.value.protocol_type
  exception_level = each.value.exception_level
  kms_key_arn     = each.value.kms_key_arn
  tags            = merge(local.merged_tags, each.value.tags)
}

resource "aws_bedrockagentcore_gateway_target" "gateway_target" {
  for_each           = var.gateway_targets
  name               = "${var.project_prefix}-${each.key}"
  gateway_identifier = awscc_bedrockagentcore_gateway.gateway[each.value.gateway_name].gateway_identifier
  description        = each.value.description
  target_configuration {
    mcp {
      lambda {
        lambda_arn = each.value.lambda_config.lambda_arn
        tool_schema {
          s3 {
            uri = "s3://example/schema.json"
          }
        }
      }
    }
  }
}

resource "awscc_bedrockagentcore_browser_custom" "browser" {
  for_each           = var.browsers
  name               = each.key
  description        = each.value.description
  execution_role_arn = var.iam_role_arn
  network_configuration = {
    network_mode = each.value.network_mode
    vpc_config = {
      security_groups = var.vpc_security_group_ids
      subnets         = var.subnet_ids
    }
  }
  tags = merge(local.merged_tags, each.value.tags)
}

resource "awscc_bedrockagentcore_code_interpreter_custom" "code_interpreter" {
  for_each           = var.code_interpreters
  name               = each.key
  description        = each.value.description
  execution_role_arn = var.iam_role_arn
  network_configuration = {
    network_mode = each.value.network_mode
    vpc_config = {
      security_groups = var.vpc_security_group_ids
      subnets         = var.subnet_ids
    }
  }
  tags = merge(local.merged_tags, each.value.tags)
}

resource "random_string" "bucket_suffix" {
  for_each = {
    for name, config in var.runtimes :
    name => config
    if(config.source_type == "CODE" && config.code_source_path != null) ||
    (config.source_type == "CONTAINER" && config.container_source_path != null)
  }
  length  = 8
  special = false
  upper   = false
}

resource "aws_s3_bucket" "runtime" {
  for_each = {
    for name, config in var.runtimes :
    name => config
    if(config.source_type == "CODE" && config.code_source_path != null) ||
    (config.source_type == "CONTAINER" && config.container_source_path != null)
  }
  bucket        = "${var.project_prefix}-${replace(each.key, "_", "-")}-${each.value.source_type == "CODE" ? "code" : "builds"}-${random_string.bucket_suffix[each.key].result}"
  force_destroy = true
  tags          = local.merged_tags
}

resource "aws_s3_bucket_versioning" "runtime" {
  for_each = aws_s3_bucket.runtime
  bucket   = each.value.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "runtime" {
  for_each = aws_s3_bucket.runtime
  bucket   = each.value.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "runtime" {
  for_each = aws_s3_bucket.runtime
  bucket   = each.value.id
  rule {
    id     = "delete-old-versions"
    status = "Enabled"
    noncurrent_version_expiration {
      noncurrent_days = var.runtimes[each.key].source_type == "CODE" ? 90 : 30
    }
    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }
  }
}

resource "local_file" "debug_env" {
  count    = var.debug ? 1 : 0
  filename = "${path.root}/autogen/.env"
  content = join("\n", concat(
    ["# Auto-generated"],
    length(local.debug_runtimes) > 0 ? ["RUNTIMES='${jsonencode(local.debug_runtimes)}'"] : []
  ))
  file_permission = "0600"
}

resource "local_file" "test_runtime_script" {
  for_each        = var.debug ? var.runtimes : {}
  filename        = "${path.root}/autogen/test_${each.key}.sh"
  content         = "#!/bin/bash\necho test"
  file_permission = "0755"
}