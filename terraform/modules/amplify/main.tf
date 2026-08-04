################################################################################
# Amplify Module
# Hosts the React frontend and provides the public HTTPS URL
################################################################################

resource "aws_amplify_app" "main" {
  name         = "${var.project_name}-${var.environment}"
  description  = "AI-Powered Allergen Compliance & Menu Translation System"
  repository   = var.github_repository
  access_token = var.github_access_token
  iam_service_role_arn = var.amplify_role_arn

  # Build settings — matches amplify.yml in the repo root
  build_spec = <<-EOT
    version: 1
    frontend:
      phases:
        preBuild:
          commands:
            - cd frontend
            - npm ci
        build:
          commands:
            - npm run build
      artifacts:
        baseDirectory: frontend/build
        files:
          - '**/*'
      cache:
        paths:
          - frontend/node_modules/**/*
  EOT

  # Environment variables injected into the React build
  environment_variables = {
    REACT_APP_API_ENDPOINT          = var.api_gateway_endpoint
    REACT_APP_AWS_REGION            = var.aws_region
    REACT_APP_USER_POOL_ID          = var.cognito_user_pool_id
    REACT_APP_USER_POOL_CLIENT_ID   = var.cognito_user_pool_client_id
    REACT_APP_IDENTITY_POOL_ID      = var.cognito_identity_pool_id
    REACT_APP_S3_BUCKET             = var.menu_uploads_bucket_name
    REACT_APP_ENVIRONMENT           = var.environment
    _LIVE_UPDATES                   = "[{\"name\":\"Amplify CLI\",\"pkg\":\"@aws-amplify/cli\",\"type\":\"npm\",\"version\":\"latest\"}]"
  }

  # Auto-deploy from main branch on every push
  auto_branch_creation_config {
    enable_auto_build = true
  }

  # Redirect all routes to index.html for React Router (SPA)
  custom_rule {
    source = "/<*>"
    status = "404-200"
    target = "/index.html"
  }

  # Note: Amplify enforces HTTPS automatically on amplifyapp.com URLs.
  # No explicit HTTP→HTTPS redirect rule is needed.

  tags = {
    Name        = "${var.project_name}-amplify"
    Environment = var.environment
    Project     = var.project_name
  }
}

# ── Main branch (production) ───────────────────────────────────────────────────
resource "aws_amplify_branch" "main" {
  app_id      = aws_amplify_app.main.id
  branch_name = "main"
  description = "Production branch — auto-deploys on push"

  framework = "React"
  stage     = var.environment == "prod" ? "PRODUCTION" : "DEVELOPMENT"

  enable_auto_build         = true
  enable_pull_request_preview = var.environment != "prod"

  environment_variables = {
    REACT_APP_ENVIRONMENT = var.environment
  }

  tags = {
    Name        = "${var.project_name}-main-branch"
    Environment = var.environment
  }
}

# ── Dev branch (for student experimentation) ──────────────────────────────────
resource "aws_amplify_branch" "dev" {
  app_id      = aws_amplify_app.main.id
  branch_name = "dev"
  description = "Development branch for student contributions"

  framework = "React"
  stage     = "DEVELOPMENT"

  enable_auto_build           = true
  enable_pull_request_preview = true

  tags = {
    Name        = "${var.project_name}-dev-branch"
    Environment = "dev"
  }
}

# ── Domain Association (optional custom domain) ───────────────────────────────
resource "aws_amplify_domain_association" "main" {
  count       = var.custom_domain != "" ? 1 : 0
  app_id      = aws_amplify_app.main.id
  domain_name = var.custom_domain

  sub_domain {
    branch_name = aws_amplify_branch.main.branch_name
    prefix      = ""
  }

  sub_domain {
    branch_name = aws_amplify_branch.main.branch_name
    prefix      = "www"
  }
}
