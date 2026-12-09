terraform {
  required_version = ">= 1.10, < 2.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.100.0, < 6.0"
    }
  }
}

variable "function" {
  description = "Infrastructure settings of an existing ZIP Lambda function. Deployment code and environment values are owned by the application."
  type = object({
    name          = string
    description   = string
    role_arn      = string
    runtime       = string
    handler       = string
    architectures = list(string)
    memory_size   = number
    timeout       = number
    concurrency   = number
    log_group     = string
    tags          = map(string)
    vpc = optional(object({
      subnet_ids                  = list(string)
      security_group_ids          = list(string)
      ipv6_allowed_for_dual_stack = bool
    }))
  })
}

resource "aws_lambda_function" "this" {
  function_name                  = var.function.name
  description                    = var.function.description
  role                           = var.function.role_arn
  runtime                        = var.function.runtime
  handler                        = var.function.handler
  architectures                  = var.function.architectures
  memory_size                    = var.function.memory_size
  timeout                        = var.function.timeout
  reserved_concurrent_executions = var.function.concurrency
  package_type                   = "Zip"
  publish                        = false
  tags                           = var.function.tags

  # The AWS provider requires a code source in configuration. This path is
  # deliberately absent. Application pipelines own the actual deployment ZIP.
  filename = "IMPORT_ONLY_NO_DEPLOYMENT_PACKAGE.zip"

  logging_config {
    log_format = "Text"
    log_group  = var.function.log_group
  }

  dynamic "vpc_config" {
    for_each = var.function.vpc == null ? [] : [var.function.vpc]
    content {
      subnet_ids                  = vpc_config.value.subnet_ids
      security_group_ids          = vpc_config.value.security_group_ids
      ipv6_allowed_for_dual_stack = vpc_config.value.ipv6_allowed_for_dual_stack
    }
  }

  lifecycle {
    prevent_destroy = true
    ignore_changes  = [filename, source_code_hash, environment]
  }
}
