################################################################################
# API Gateway Module
# REST API routing requests from Amplify frontend to Lambda functions
# Secured via Cognito authorizer
################################################################################

data "aws_region" "current" {}

# ── CloudWatch role for API Gateway account-level logging ─────────────────────
# This must be set once per AWS account before any stage can enable access logs.
resource "aws_iam_role" "api_gateway_cloudwatch" {
  name = "${var.project_name}-apigw-cw-role-${var.environment}"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Action    = "sts:AssumeRole"
      Principal = { Service = "apigateway.amazonaws.com" }
    }]
  })
}

resource "aws_iam_role_policy_attachment" "api_gateway_cloudwatch" {
  role       = aws_iam_role.api_gateway_cloudwatch.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonAPIGatewayPushToCloudWatchLogs"
}

# Sets the CloudWatch role ARN at the account level — required before any
# API Gateway stage can write access logs.
resource "aws_api_gateway_account" "main" {
  cloudwatch_role_arn = aws_iam_role.api_gateway_cloudwatch.arn

  depends_on = [aws_iam_role_policy_attachment.api_gateway_cloudwatch]
}

# Build correct Lambda invocation URIs from the plain ARNs passed in
locals {
  region = data.aws_region.current.name

  ocr_uri       = "arn:aws:apigateway:${local.region}:lambda:path/2015-03-31/functions/${var.ocr_lambda_invoke_arn}/invocations"
  allergen_uri  = "arn:aws:apigateway:${local.region}:lambda:path/2015-03-31/functions/${var.allergen_lambda_invoke_arn}/invocations"
  translate_uri = "arn:aws:apigateway:${local.region}:lambda:path/2015-03-31/functions/${var.translate_lambda_invoke_arn}/invocations"
}

resource "aws_api_gateway_rest_api" "main" {
  name        = "${var.project_name}-api-${var.environment}"
  description = "Allergen Compliance & Menu Translation API"

  endpoint_configuration {
    types = ["REGIONAL"]
  }

  tags = {
    Name        = "${var.project_name}-api"
    Environment = var.environment
    Project     = var.project_name
  }
}

# ── Cognito Authorizer ─────────────────────────────────────────────────────────
resource "aws_api_gateway_authorizer" "cognito" {
  name          = "${var.project_name}-cognito-authorizer"
  rest_api_id   = aws_api_gateway_rest_api.main.id
  type          = "COGNITO_USER_POOLS"
  provider_arns = [var.cognito_user_pool_arn]

  identity_source = "method.request.header.Authorization"
}

# ── /menus resource ────────────────────────────────────────────────────────────
resource "aws_api_gateway_resource" "menus" {
  rest_api_id = aws_api_gateway_rest_api.main.id
  parent_id   = aws_api_gateway_rest_api.main.root_resource_id
  path_part   = "menus"
}

resource "aws_api_gateway_resource" "menu_id" {
  rest_api_id = aws_api_gateway_rest_api.main.id
  parent_id   = aws_api_gateway_resource.menus.id
  path_part   = "{menuId}"
}

# ── /menus GET (list all menus for a cafe) ────────────────────────────────────
resource "aws_api_gateway_method" "get_menus" {
  rest_api_id   = aws_api_gateway_rest_api.main.id
  resource_id   = aws_api_gateway_resource.menus.id
  http_method   = "GET"
  authorization = "COGNITO_USER_POOLS"
  authorizer_id = aws_api_gateway_authorizer.cognito.id

  request_parameters = {
    "method.request.querystring.cafeId" = false
    "method.request.querystring.limit"  = false
  }
}

resource "aws_api_gateway_integration" "get_menus" {
  rest_api_id             = aws_api_gateway_rest_api.main.id
  resource_id             = aws_api_gateway_resource.menus.id
  http_method             = aws_api_gateway_method.get_menus.http_method
  integration_http_method = "POST"
  type                    = "AWS_PROXY"
  uri                     = local.allergen_uri
}

# ── /upload resource ───────────────────────────────────────────────────────────
resource "aws_api_gateway_resource" "upload" {
  rest_api_id = aws_api_gateway_rest_api.main.id
  parent_id   = aws_api_gateway_rest_api.main.root_resource_id
  path_part   = "upload"
}

# ── /upload POST (get presigned S3 URL) ───────────────────────────────────────
resource "aws_api_gateway_method" "post_upload" {
  rest_api_id   = aws_api_gateway_rest_api.main.id
  resource_id   = aws_api_gateway_resource.upload.id
  http_method   = "POST"
  authorization = "COGNITO_USER_POOLS"
  authorizer_id = aws_api_gateway_authorizer.cognito.id
}

resource "aws_api_gateway_integration" "post_upload" {
  rest_api_id             = aws_api_gateway_rest_api.main.id
  resource_id             = aws_api_gateway_resource.upload.id
  http_method             = aws_api_gateway_method.post_upload.http_method
  integration_http_method = "POST"
  type                    = "AWS_PROXY"
  uri                     = local.ocr_uri
}

# ── /jobs resource ─────────────────────────────────────────────────────────────
resource "aws_api_gateway_resource" "jobs" {
  rest_api_id = aws_api_gateway_rest_api.main.id
  parent_id   = aws_api_gateway_rest_api.main.root_resource_id
  path_part   = "jobs"
}

resource "aws_api_gateway_resource" "job_id" {
  rest_api_id = aws_api_gateway_rest_api.main.id
  parent_id   = aws_api_gateway_resource.jobs.id
  path_part   = "{jobId}"
}

# ── /jobs/{jobId} GET (poll pipeline status) ──────────────────────────────────
resource "aws_api_gateway_method" "get_job_status" {
  rest_api_id   = aws_api_gateway_rest_api.main.id
  resource_id   = aws_api_gateway_resource.job_id.id
  http_method   = "GET"
  authorization = "COGNITO_USER_POOLS"
  authorizer_id = aws_api_gateway_authorizer.cognito.id

  request_parameters = {
    "method.request.path.jobId" = true
  }
}

resource "aws_api_gateway_integration" "get_job_status" {
  rest_api_id             = aws_api_gateway_rest_api.main.id
  resource_id             = aws_api_gateway_resource.job_id.id
  http_method             = aws_api_gateway_method.get_job_status.http_method
  integration_http_method = "POST"
  type                    = "AWS_PROXY"
  uri                     = local.allergen_uri
}

# ── /translate resource ────────────────────────────────────────────────────────
resource "aws_api_gateway_resource" "translate" {
  rest_api_id = aws_api_gateway_rest_api.main.id
  parent_id   = aws_api_gateway_rest_api.main.root_resource_id
  path_part   = "translate"
}

resource "aws_api_gateway_method" "post_translate" {
  rest_api_id   = aws_api_gateway_rest_api.main.id
  resource_id   = aws_api_gateway_resource.translate.id
  http_method   = "POST"
  authorization = "COGNITO_USER_POOLS"
  authorizer_id = aws_api_gateway_authorizer.cognito.id
}

resource "aws_api_gateway_integration" "post_translate" {
  rest_api_id             = aws_api_gateway_rest_api.main.id
  resource_id             = aws_api_gateway_resource.translate.id
  http_method             = aws_api_gateway_method.post_translate.http_method
  integration_http_method = "POST"
  type                    = "AWS_PROXY"
  uri                     = local.translate_uri
}

# ── CORS (OPTIONS preflight for all resources) ────────────────────────────────
locals {
  cors_resources = [
    aws_api_gateway_resource.menus.id,
    aws_api_gateway_resource.upload.id,
    aws_api_gateway_resource.jobs.id,
    aws_api_gateway_resource.job_id.id,
    aws_api_gateway_resource.translate.id,
  ]
}

resource "aws_api_gateway_method" "options_menus" {
  rest_api_id   = aws_api_gateway_rest_api.main.id
  resource_id   = aws_api_gateway_resource.menus.id
  http_method   = "OPTIONS"
  authorization = "NONE"
}

resource "aws_api_gateway_integration" "options_menus" {
  rest_api_id = aws_api_gateway_rest_api.main.id
  resource_id = aws_api_gateway_resource.menus.id
  http_method = aws_api_gateway_method.options_menus.http_method
  type        = "MOCK"

  request_templates = {
    "application/json" = "{\"statusCode\": 200}"
  }
}

resource "aws_api_gateway_method_response" "options_menus" {
  rest_api_id = aws_api_gateway_rest_api.main.id
  resource_id = aws_api_gateway_resource.menus.id
  http_method = aws_api_gateway_method.options_menus.http_method
  status_code = "200"

  response_parameters = {
    "method.response.header.Access-Control-Allow-Headers" = true
    "method.response.header.Access-Control-Allow-Methods" = true
    "method.response.header.Access-Control-Allow-Origin"  = true
  }
}

resource "aws_api_gateway_integration_response" "options_menus" {
  rest_api_id = aws_api_gateway_rest_api.main.id
  resource_id = aws_api_gateway_resource.menus.id
  http_method = aws_api_gateway_method.options_menus.http_method
  status_code = "200"

  response_parameters = {
    "method.response.header.Access-Control-Allow-Headers" = "'Content-Type,X-Amz-Date,Authorization,X-Api-Key,X-Amz-Security-Token'"
    "method.response.header.Access-Control-Allow-Methods" = "'GET,OPTIONS,POST,PUT,DELETE'"
    "method.response.header.Access-Control-Allow-Origin"  = "'*'"
  }

  depends_on = [
    aws_api_gateway_integration.options_menus,
    aws_api_gateway_method_response.options_menus
  ]
}

# ── Lambda permissions for API Gateway invocations ────────────────────────────
resource "aws_lambda_permission" "apigw_ocr" {
  statement_id  = "AllowAPIGWInvokeOCR"
  action        = "lambda:InvokeFunction"
  function_name = var.ocr_lambda_name
  principal     = "apigateway.amazonaws.com"
  source_arn    = "${aws_api_gateway_rest_api.main.execution_arn}/*/*"
}

resource "aws_lambda_permission" "apigw_allergen" {
  statement_id  = "AllowAPIGWInvokeAllergen"
  action        = "lambda:InvokeFunction"
  function_name = var.allergen_lambda_name
  principal     = "apigateway.amazonaws.com"
  source_arn    = "${aws_api_gateway_rest_api.main.execution_arn}/*/*"
}

resource "aws_lambda_permission" "apigw_translate" {
  statement_id  = "AllowAPIGWInvokeTranslate"
  action        = "lambda:InvokeFunction"
  function_name = var.translate_lambda_name
  principal     = "apigateway.amazonaws.com"
  source_arn    = "${aws_api_gateway_rest_api.main.execution_arn}/*/*"
}

# ── Deployment & Stage ─────────────────────────────────────────────────────────
resource "aws_api_gateway_deployment" "main" {
  rest_api_id = aws_api_gateway_rest_api.main.id

  triggers = {
    redeployment = sha1(jsonencode([
      aws_api_gateway_resource.menus.id,
      aws_api_gateway_resource.upload.id,
      aws_api_gateway_resource.jobs.id,
      aws_api_gateway_resource.translate.id,
      aws_api_gateway_method.get_menus.id,
      aws_api_gateway_method.post_upload.id,
      aws_api_gateway_method.post_translate.id,
    ]))
  }

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_api_gateway_stage" "main" {
  deployment_id = aws_api_gateway_deployment.main.id
  rest_api_id   = aws_api_gateway_rest_api.main.id
  stage_name    = var.environment

  access_log_settings {
    destination_arn = aws_cloudwatch_log_group.api_gateway.arn
    format = jsonencode({
      requestId        = "$context.requestId"
      ip               = "$context.identity.sourceIp"
      caller           = "$context.identity.caller"
      user             = "$context.identity.user"
      requestTime      = "$context.requestTime"
      httpMethod       = "$context.httpMethod"
      resourcePath     = "$context.resourcePath"
      status           = "$context.status"
      protocol         = "$context.protocol"
      responseLength   = "$context.responseLength"
      errorMessage     = "$context.error.message"
      integrationError = "$context.integration.error"
    })
  }

  xray_tracing_enabled = true

  # Must wait for the account-level CloudWatch role to be set
  depends_on = [aws_api_gateway_account.main]

  tags = {
    Name        = "${var.project_name}-api-stage"
    Environment = var.environment
  }
}

resource "aws_cloudwatch_log_group" "api_gateway" {
  name              = "/aws/apigateway/${var.project_name}-${var.environment}"
  retention_in_days = 14
}

# ── Usage Plan & API Key (optional rate limiting) ─────────────────────────────
resource "aws_api_gateway_usage_plan" "main" {
  name        = "${var.project_name}-usage-plan-${var.environment}"
  description = "Usage plan for Allergen Compliance API"

  api_stages {
    api_id = aws_api_gateway_rest_api.main.id
    stage  = aws_api_gateway_stage.main.stage_name
  }

  throttle_settings {
    burst_limit = 50
    rate_limit  = 20
  }

  quota_settings {
    limit  = 10000
    period = "DAY"
  }
}
