data "aws_caller_identity" "current" {}
data "aws_region" "current" {}
data "archive_file" "runtime_source" {
  for_each = {
    for name, config in var.runtimes :
    name => config
    if(config.source_type == "CODE" && config.code_source_path != null) ||
    (config.source_type == "CONTAINER" && config.container_source_path != null)
  }
  type        = "zip"
  source_dir  = "${path.root}/${each.value.source_type == "CODE" ? each.value.code_source_path : each.value.container_source_path}"
  output_path = "${path.module}/.terraform/tmp/${each.key}.zip"
}