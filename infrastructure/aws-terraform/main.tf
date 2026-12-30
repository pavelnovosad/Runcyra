terraform {
  required_version = ">= 1.10.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }

  backend "s3" {}
}

provider "aws" {
  region = var.aws_region
}

data "aws_caller_identity" "current" {}

# --- VPC & Networking Setup ---
resource "aws_vpc" "main" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = {
    Name        = "runcyra-${var.environment}-vpc"
    Environment = var.environment
  }
}

resource "aws_subnet" "public" {
  count                   = 2
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.0.${count.index}.0/24"
  availability_zone       = var.availability_zones[count.index]
  map_public_ip_on_launch = false

  tags = {
    Name = "runcyra-public-subnet-${count.index}"
  }
}

resource "aws_subnet" "private" {
  count             = 2
  vpc_id            = aws_vpc.main.id
  cidr_block        = "10.0.${count.index + 10}.0/24"
  availability_zone = var.availability_zones[count.index]

  tags = {
    Name = "runcyra-private-subnet-${count.index}"
  }
}

resource "aws_internet_gateway" "igw" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "runcyra-igw"
  }
}

resource "aws_eip" "nat" {
  domain = "vpc"
}

resource "aws_nat_gateway" "nat" {
  allocation_id = aws_eip.nat.id
  subnet_id     = aws_subnet.public[0].id

  tags = {
    Name = "runcyra-nat-gw"
  }
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.igw.id
  }

  tags = {
    Name = "runcyra-public-rt"
  }
}

resource "aws_route_table" "private" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.nat.id
  }

  tags = {
    Name = "runcyra-private-rt"
  }
}

resource "aws_route_table_association" "public" {
  count          = 2
  subnet_id      = aws_subnet.public[count.index].id
  route_table_id = aws_route_table.public.id
}

resource "aws_route_table_association" "private" {
  count          = 2
  subnet_id      = aws_subnet.private[count.index].id
  route_table_id = aws_route_table.private.id
}

# --- ECS Fargate Cluster & Go Ingestion Service ---
resource "aws_ecs_cluster" "main" {
  name = "runcyra-${var.environment}-cluster"
}

resource "aws_iam_role" "ecs_execution_role" {
  name = "runcyra-${var.environment}-ecs-execution-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "ecs-tasks.amazonaws.com"
        }
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "ecs_execution" {
  role       = aws_iam_role.ecs_execution_role.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
}

resource "aws_secretsmanager_secret" "revenuecat_webhook_secret" {
  name                    = "runcyra/${var.environment}/revenuecat-webhook-secret"
  recovery_window_in_days = 7

  tags = {
    Environment = var.environment
  }
}

resource "aws_secretsmanager_secret_version" "revenuecat_webhook_secret" {
  secret_id     = aws_secretsmanager_secret.revenuecat_webhook_secret.id
  secret_string = var.revenuecat_api_key
}

resource "aws_secretsmanager_secret" "jwt_secret" {
  name                    = "runcyra/${var.environment}/jwt-secret"
  recovery_window_in_days = 7

  tags = {
    Environment = var.environment
  }
}

resource "aws_secretsmanager_secret_version" "jwt_secret" {
  secret_id     = aws_secretsmanager_secret.jwt_secret.id
  secret_string = var.jwt_secret
}

resource "aws_secretsmanager_secret" "token_encryption_key" {
  name                    = "runcyra/${var.environment}/token-encryption-key"
  recovery_window_in_days = 7

  tags = {
    Environment = var.environment
  }
}

resource "aws_secretsmanager_secret_version" "token_encryption_key" {
  secret_id     = aws_secretsmanager_secret.token_encryption_key.id
  secret_string = var.token_encryption_key
}

resource "aws_secretsmanager_secret" "database_url" {
  name                    = "runcyra/${var.environment}/database-url"
  recovery_window_in_days = 7

  tags = {
    Environment = var.environment
  }
}

resource "aws_secretsmanager_secret_version" "database_url" {
  secret_id     = aws_secretsmanager_secret.database_url.id
  secret_string = "postgresql://${var.db_username}:${urlencode(var.db_password)}@${aws_db_instance.postgres.endpoint}/${aws_db_instance.postgres.db_name}?sslmode=verify-full"
}

resource "aws_secretsmanager_secret" "redis_url" {
  name                    = "runcyra/${var.environment}/redis-url"
  recovery_window_in_days = 7

  tags = {
    Environment = var.environment
  }
}

resource "aws_secretsmanager_secret_version" "redis_url" {
  secret_id     = aws_secretsmanager_secret.redis_url.id
  secret_string = "rediss://:${urlencode(var.redis_auth_token)}@${aws_elasticache_replication_group.redis.primary_endpoint_address}:6379"
}

resource "aws_secretsmanager_secret" "strava_client_secret" {
  name                    = "runcyra/${var.environment}/strava-client-secret"
  recovery_window_in_days = 7

  tags = {
    Environment = var.environment
  }
}

resource "aws_secretsmanager_secret_version" "strava_client_secret" {
  secret_id     = aws_secretsmanager_secret.strava_client_secret.id
  secret_string = var.strava_client_secret
}

resource "aws_secretsmanager_secret" "strava_webhook_verify_token" {
  name                    = "runcyra/${var.environment}/strava-webhook-verify-token"
  recovery_window_in_days = 7

  tags = {
    Environment = var.environment
  }
}

resource "aws_secretsmanager_secret_version" "strava_webhook_verify_token" {
  count         = var.strava_webhook_verify_token != "" ? 1 : 0
  secret_id     = aws_secretsmanager_secret.strava_webhook_verify_token.id
  secret_string = var.strava_webhook_verify_token
}

resource "aws_secretsmanager_secret" "token_encryption_legacy_keys" {
  name                    = "runcyra/${var.environment}/token-encryption-legacy-keys"
  recovery_window_in_days = 7

  tags = {
    Environment = var.environment
  }
}

resource "aws_secretsmanager_secret_version" "token_encryption_legacy_keys" {
  count         = var.token_encryption_legacy_keys != "" ? 1 : 0
  secret_id     = aws_secretsmanager_secret.token_encryption_legacy_keys.id
  secret_string = var.token_encryption_legacy_keys
}

resource "aws_iam_policy" "ecs_execution_secrets_policy" {
  name = "runcyra-${var.environment}-ecs-execution-secrets-policy"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "secretsmanager:GetSecretValue"
        ]
        Resource = compact([
          aws_secretsmanager_secret.revenuecat_webhook_secret.arn,
          aws_secretsmanager_secret.jwt_secret.arn,
          aws_secretsmanager_secret.token_encryption_key.arn,
          aws_secretsmanager_secret.database_url.arn,
          aws_secretsmanager_secret.redis_url.arn,
          aws_secretsmanager_secret.strava_client_secret.arn,
          aws_secretsmanager_secret.strava_webhook_verify_token.arn,
          aws_secretsmanager_secret.token_encryption_legacy_keys.arn,
          var.ghcr_credentials_secret_arn
        ])
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "ecs_execution_secrets" {
  role       = aws_iam_role.ecs_execution_role.name
  policy_arn = aws_iam_policy.ecs_execution_secrets_policy.arn
}

resource "aws_iam_role" "ecs_task_role" {
  name = "runcyra-${var.environment}-ecs-task-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "ecs-tasks.amazonaws.com"
        }
      }
    ]
  })
}

# Grant Task Role permissions to write to DynamoDB and Kinesis
resource "aws_iam_policy" "ecs_task_permissions" {
  name = "runcyra-${var.environment}-ecs-task-permissions-policy"

  # DynamoDB access is scoped to the two tables this stack actually defines.
  # The GSI ARNs are included because a query against an index is
  # authorised against the index ARN, not the table's.
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "dynamodb:PutItem",
          "dynamodb:GetItem",
          "dynamodb:UpdateItem"
        ]
        Resource = [
          aws_dynamodb_table.athlete_profiles.arn,
          "${aws_dynamodb_table.athlete_profiles.arn}/index/*",
          aws_dynamodb_table.strava_auth_codes.arn,
          "${aws_dynamodb_table.strava_auth_codes.arn}/index/*"
        ]
      },
      {
        Effect = "Allow"
        Action = [
          "bedrock:InvokeModel",
          "bedrock:InvokeModelWithResponseStream"
        ]
        Resource = [
          "arn:aws:bedrock:${var.aws_region}:${data.aws_caller_identity.current.account_id}:inference-profile/eu.anthropic.claude-*",
          "arn:aws:bedrock:eu-central-1::foundation-model/anthropic.claude-*",
          "arn:aws:bedrock:eu-north-1::foundation-model/anthropic.claude-*",
          "arn:aws:bedrock:eu-south-1::foundation-model/anthropic.claude-*",
          "arn:aws:bedrock:eu-south-2::foundation-model/anthropic.claude-*",
          "arn:aws:bedrock:eu-west-1::foundation-model/anthropic.claude-*",
          "arn:aws:bedrock:eu-west-3::foundation-model/anthropic.claude-*"
        ]
      },
      {
        Effect = "Allow"
        Action = [
          "bedrock:ApplyGuardrail"
        ]
        Resource = [
          aws_bedrock_guardrail.ai_coach.guardrail_arn
        ]
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "ecs_task_custom" {
  role       = aws_iam_role.ecs_task_role.name
  policy_arn = aws_iam_policy.ecs_task_permissions.arn
}

resource "aws_cloudwatch_log_group" "ecs_backend" {
  name              = "/ecs/runcyra-${var.environment}-backend-api"
  retention_in_days = 30

  tags = {
    Environment = var.environment
  }
}

resource "aws_security_group" "alb_sg" {
  name        = "runcyra-${var.environment}-backend-alb-sg"
  description = "HTTPS ingress security group for Runcyra backend Application Load Balancer"
  vpc_id      = aws_vpc.main.id

  ingress {
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 3001
    to_port     = 3001
    protocol    = "tcp"
    cidr_blocks = [aws_vpc.main.cidr_block]
  }

  tags = {
    Name = "runcyra-backend-alb-sg"
  }
}

resource "aws_security_group" "ecs_backend_sg" {
  name        = "runcyra-${var.environment}-ecs-backend-sg"
  description = "Security group for Runcyra ECS Fargate backend API tasks"
  vpc_id      = aws_vpc.main.id

  ingress {
    from_port       = 3001
    to_port         = 3001
    protocol        = "tcp"
    security_groups = [aws_security_group.alb_sg.id]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = [aws_vpc.main.cidr_block]
  }

  # trivy:ignore:AWS-0104 Outbound HTTPS (443) is required for AWS APIs, Strava, RevenueCat, and Apple/Google OIDC
  egress {
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "runcyra-ecs-backend-sg"
  }
}

# trivy:ignore:AWS-0053 Public HTTPS API load balancer for mobile clients
resource "aws_lb" "backend_alb" {
  name                       = "runcyra-${var.environment}-alb"
  internal                   = false
  load_balancer_type         = "application"
  security_groups            = [aws_security_group.alb_sg.id]
  subnets                    = aws_subnet.public[*].id
  drop_invalid_header_fields = true

  tags = {
    Environment = var.environment
  }
}

resource "aws_lb_target_group" "backend_api" {
  name        = "runcyra-${var.environment}-api-tg"
  port        = 3001
  protocol    = "HTTP"
  target_type = "ip"
  vpc_id      = aws_vpc.main.id

  health_check {
    path                = "/health/ready"
    protocol            = "HTTP"
    matcher             = "200"
    interval            = 30
    timeout             = 5
    healthy_threshold   = 2
    unhealthy_threshold = 3
  }

  tags = {
    Environment = var.environment
  }
}

resource "aws_acm_certificate" "backend_api" {
  count             = var.acm_certificate_arn == "" ? 1 : 0
  domain_name       = var.backend_domain
  validation_method = "DNS"

  lifecycle {
    create_before_destroy = true
    precondition {
      condition     = var.environment == "production" || var.backend_domain != "api.runcyra.com"
      error_message = "Staging deployments must not use production backend_domain (api.runcyra.com)."
    }
  }

  tags = {
    Environment = var.environment
  }
}

resource "aws_route53_record" "backend_api_acm_validation" {
  for_each = var.acm_certificate_arn == "" && var.route53_zone_id != "" ? {
    for dvo in aws_acm_certificate.backend_api[0].domain_validation_options : dvo.domain_name => {
      name   = dvo.resource_record_name
      record = dvo.resource_record_value
      type   = dvo.resource_record_type
    }
  } : {}

  zone_id         = var.route53_zone_id
  name            = each.value.name
  type            = each.value.type
  records         = [each.value.record]
  ttl             = 60
  allow_overwrite = true
}

resource "aws_acm_certificate_validation" "backend_api" {
  count = var.acm_certificate_arn == "" && var.route53_zone_id != "" ? 1 : 0

  certificate_arn         = aws_acm_certificate.backend_api[0].arn
  validation_record_fqdns = [for record in aws_route53_record.backend_api_acm_validation : record.fqdn]
}

resource "aws_lb_listener" "backend_https" {
  load_balancer_arn = aws_lb.backend_alb.arn
  port              = 443
  protocol          = "HTTPS"
  ssl_policy        = "ELBSecurityPolicy-TLS13-1-2-2021-06"
  certificate_arn   = var.acm_certificate_arn != "" ? var.acm_certificate_arn : aws_acm_certificate_validation.backend_api[0].certificate_arn

  lifecycle {
    precondition {
      condition     = var.route53_zone_id != "" || var.acm_certificate_arn != ""
      error_message = "Either route53_zone_id (for automated ACM DNS validation) or a pre-validated acm_certificate_arn must be provided; refusing to attach an unvalidated ACM certificate."
    }
  }

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.backend_api.arn
  }
}

resource "aws_ecs_task_definition" "backend_api" {
  family                   = "runcyra-${var.environment}-backend-api"
  network_mode             = "awsvpc"
  requires_compatibilities = ["FARGATE"]
  cpu                      = "256"
  memory                   = "512"
  execution_role_arn       = aws_iam_role.ecs_execution_role.arn
  task_role_arn            = aws_iam_role.ecs_task_role.arn

  container_definitions = jsonencode([
    merge({
      name      = "runcyra-backend-api"
      image     = var.backend_image
      essential = true
      portMappings = [
        {
          containerPort = 3001
          protocol      = "tcp"
        }
      ]
      environment = [
        { name = "NODE_ENV", value = "production" },
        { name = "PORT", value = "3001" },
        { name = "TRUST_PROXY", value = "1" },
        { name = "NODE_EXTRA_CA_CERTS", value = "/etc/ssl/certs/aws-rds-global-bundle.pem" },
        { name = "FRONTEND_URL", value = var.frontend_url },
        { name = "STRAVA_CLIENT_ID", value = var.strava_client_id },
        { name = "STRAVA_CALLBACK_URL", value = var.strava_callback_url },
        { name = "STRAVA_WEBHOOK_SUBSCRIPTION_ID", value = var.strava_webhook_subscription_id },
        { name = "AWS_REGION", value = var.aws_region },
        { name = "AWS_BEDROCK_MODEL_ID", value = var.bedrock_model_id },
        { name = "AWS_BEDROCK_GUARDRAIL_ID", value = aws_bedrock_guardrail.ai_coach.guardrail_id },
        { name = "AWS_BEDROCK_GUARDRAIL_VERSION", value = aws_bedrock_guardrail_version.ai_coach_v1.version },
        { name = "GOOGLE_CLIENT_IDS", value = var.google_client_ids },
        { name = "APPLE_CLIENT_IDS", value = var.apple_client_ids }
      ]
      linuxParameters = {
        initProcessEnabled = true
      }
      secrets = concat([
        {
          name      = "DATABASE_URL"
          valueFrom = aws_secretsmanager_secret.database_url.arn
        },
        {
          name      = "REDIS_URL"
          valueFrom = aws_secretsmanager_secret.redis_url.arn
        },
        {
          name      = "JWT_SECRET"
          valueFrom = aws_secretsmanager_secret.jwt_secret.arn
        },
        {
          name      = "TOKEN_ENCRYPTION_KEY"
          valueFrom = aws_secretsmanager_secret.token_encryption_key.arn
        },
        {
          name      = "REVENUECAT_WEBHOOK_SECRET"
          valueFrom = aws_secretsmanager_secret.revenuecat_webhook_secret.arn
        },
        {
          name      = "STRAVA_CLIENT_SECRET"
          valueFrom = aws_secretsmanager_secret.strava_client_secret.arn
        }
        ],
        var.strava_webhook_verify_token != "" ? [
          {
            name      = "STRAVA_WEBHOOK_VERIFY_TOKEN"
            valueFrom = aws_secretsmanager_secret.strava_webhook_verify_token.arn
          }
        ] : [],
        var.token_encryption_legacy_keys != "" ? [
          {
            name      = "TOKEN_ENCRYPTION_LEGACY_KEYS"
            valueFrom = aws_secretsmanager_secret.token_encryption_legacy_keys.arn
          }
        ] : []
      )
      healthCheck = {
        command     = ["CMD-SHELL", "wget --no-verbose --tries=1 --spider http://localhost:3001/health/live || exit 1"]
        interval    = 30
        timeout     = 5
        retries     = 3
        startPeriod = 15
      }
      logConfiguration = {
        logDriver = "awslogs"
        options = {
          "awslogs-group"         = aws_cloudwatch_log_group.ecs_backend.name
          "awslogs-region"        = var.aws_region
          "awslogs-stream-prefix" = "ecs"
        }
      }
    }, var.ghcr_credentials_secret_arn != "" ? { repositoryCredentials = { credentialsParameter = var.ghcr_credentials_secret_arn } } : {})
  ])

  tags = {
    Environment = var.environment
  }
}

resource "aws_ecs_service" "backend_api" {
  name                  = "runcyra-${var.environment}-backend-api"
  cluster               = aws_ecs_cluster.main.id
  task_definition       = aws_ecs_task_definition.backend_api.arn
  desired_count         = 2
  launch_type           = "FARGATE"
  wait_for_steady_state = true

  deployment_circuit_breaker {
    enable   = true
    rollback = true
  }

  network_configuration {
    subnets          = aws_subnet.private[*].id
    security_groups  = [aws_security_group.ecs_backend_sg.id]
    assign_public_ip = false
  }

  load_balancer {
    target_group_arn = aws_lb_target_group.backend_api.arn
    container_name   = "runcyra-backend-api"
    container_port   = 3001
  }

  lifecycle {
    ignore_changes = [task_definition]
  }

  depends_on = [
    aws_lb_listener.backend_https,
    aws_route_table_association.private,
    aws_iam_role_policy_attachment.ecs_execution,
    aws_iam_role_policy_attachment.ecs_execution_secrets,
    aws_iam_role_policy_attachment.ecs_task_custom,
    aws_secretsmanager_secret_version.database_url,
    aws_secretsmanager_secret_version.redis_url,
    aws_secretsmanager_secret_version.jwt_secret,
    aws_secretsmanager_secret_version.token_encryption_key,
    aws_secretsmanager_secret_version.revenuecat_webhook_secret,
    aws_secretsmanager_secret_version.strava_client_secret,
    aws_secretsmanager_secret_version.strava_webhook_verify_token,
    aws_secretsmanager_secret_version.token_encryption_legacy_keys
  ]

  tags = {
    Environment = var.environment
  }
}

# --- DynamoDB Global Tables (Profiles & Game States) ---
resource "aws_dynamodb_table" "athlete_profiles" {
  name         = "runcyra_${var.environment}_athlete_profiles"
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "user_id"

  attribute {
    name = "user_id"
    type = "S"
  }

  attribute {
    name = "season"
    type = "N"
  }

  attribute {
    name = "fans"
    type = "N"
  }

  attribute {
    name = "owner_user_id"
    type = "S"
  }

  global_secondary_index {
    name               = "LeaderboardIndex"
    projection_type    = "INCLUDE"
    non_key_attributes = ["display_name", "prestige", "career_level", "is_pro"]

    key_schema {
      attribute_name = "season"
      key_type       = "HASH"
    }

    key_schema {
      attribute_name = "fans"
      key_type       = "RANGE"
    }
  }

  global_secondary_index {
    name            = "OwnerUserIndex"
    projection_type = "KEYS_ONLY"

    key_schema {
      attribute_name = "owner_user_id"
      key_type       = "HASH"
    }
  }

  ttl {
    attribute_name = "ttl"
    enabled        = true
  }

  point_in_time_recovery {
    enabled = true
  }

  tags = {
    Environment = var.environment
  }
}

# --- AWS Serverless Integration (Lambda & API Gateway) ---

resource "aws_iam_role" "lambda_role" {
  name = "runcyra-${var.environment}-lambda-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "lambda.amazonaws.com"
        }
      }
    ]
  })
}

resource "aws_kms_key" "lambda_env" {
  description             = "Customer-managed KMS key for encrypting Runcyra Lambda environment and runtime secrets"
  enable_key_rotation     = true
  deletion_window_in_days = 7

  tags = {
    Environment = var.environment
  }
}

resource "aws_kms_alias" "lambda_env" {
  name          = "alias/runcyra-${var.environment}-lambda-env"
  target_key_id = aws_kms_key.lambda_env.key_id
}

resource "aws_secretsmanager_secret" "lambda_runtime_secrets" {
  name                    = "runcyra/${var.environment}/lambda-runtime-secrets"
  kms_key_id              = aws_kms_key.lambda_env.arn
  recovery_window_in_days = 7

  tags = {
    Environment = var.environment
  }
}

resource "aws_secretsmanager_secret_version" "lambda_runtime_secrets" {
  secret_id = aws_secretsmanager_secret.lambda_runtime_secrets.id
  secret_string = jsonencode({
    STRAVA_CLIENT_SECRET = var.strava_client_secret
    REDIS_AUTH_TOKEN     = var.redis_auth_token
    REVENUECAT_API_KEY   = var.revenuecat_api_key
    HMAC_SECRET_KEY      = var.hmac_secret_key
    SESSION_SECRET       = var.session_secret
  })
}

resource "aws_iam_policy" "lambda_policy" {
  name = "runcyra-${var.environment}-lambda-policy"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "dynamodb:PutItem",
          "dynamodb:GetItem",
          "dynamodb:UpdateItem",
          "dynamodb:DeleteItem",
          "dynamodb:BatchWriteItem",
          "dynamodb:Scan",
          "dynamodb:Query"
        ]
        Resource = [
          aws_dynamodb_table.athlete_profiles.arn,
          "${aws_dynamodb_table.athlete_profiles.arn}/*",
          aws_dynamodb_table.strava_auth_codes.arn,
          "${aws_dynamodb_table.strava_auth_codes.arn}/*"
        ]
      },
      {
        Effect = "Allow"
        Action = [
          "logs:CreateLogGroup",
          "logs:CreateLogStream",
          "logs:PutLogEvents"
        ]
        Resource = [
          "arn:aws:logs:${var.aws_region}:*:log-group:/aws/lambda/runcyra-${var.environment}-serverless-api",
          "arn:aws:logs:${var.aws_region}:*:log-group:/aws/lambda/runcyra-${var.environment}-serverless-api:*"
        ]
      },
      {
        Effect = "Allow"
        Action = [
          "secretsmanager:GetSecretValue"
        ]
        Resource = [
          aws_secretsmanager_secret.lambda_runtime_secrets.arn
        ]
      },
      {
        Effect = "Allow"
        Action = [
          "kms:Decrypt"
        ]
        Resource = [
          aws_kms_key.lambda_env.arn
        ]
      },
      {
        Effect = "Allow"
        Action = [
          "s3:PutObject",
          "s3:GetObject",
          "s3:DeleteObject",
          "s3:DeleteObjectVersion"
        ]
        Resource = [
          "${aws_s3_bucket.user_backups.arn}/backups/*"
        ]
      },
      {
        Effect = "Allow"
        Action = [
          "s3:ListBucket",
          "s3:ListBucketVersions"
        ]
        Resource = [
          aws_s3_bucket.user_backups.arn
        ]
        Condition = {
          StringLike = {
            "s3:prefix" = ["backups/*"]
          }
        }
      },
      {
        Effect = "Allow"
        Action = [
          "kms:Encrypt",
          "kms:Decrypt",
          "kms:GenerateDataKey"
        ]
        Resource = [
          aws_kms_key.user_backups.arn
        ]
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "lambda_policy_attach" {
  role       = aws_iam_role.lambda_role.name
  policy_arn = aws_iam_policy.lambda_policy.arn
}

resource "aws_iam_role_policy_attachment" "lambda_vpc_access" {
  role       = aws_iam_role.lambda_role.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaVPCAccessExecutionRole"
}

# --- VPC Security Groups for Lambda and Redis ---
resource "aws_security_group" "lambda_sg" {
  name        = "runcyra-${var.environment}-lambda-sg"
  description = "Allow Lambda outbound connections"
  vpc_id      = aws_vpc.main.id

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = [aws_vpc.main.cidr_block]
  }

  # trivy:ignore:AWS-0104 Outbound HTTPS (443) is required for AWS APIs, Strava, RevenueCat, and Apple/Google OIDC
  egress {
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name        = "runcyra-${var.environment}-lambda-sg"
    Environment = var.environment
  }
}

resource "aws_security_group" "redis_sg" {
  name        = "runcyra-${var.environment}-redis-sg"
  description = "Allow inbound Redis connections from Lambda"
  vpc_id      = aws_vpc.main.id

  ingress {
    from_port       = 6379
    to_port         = 6379
    protocol        = "tcp"
    security_groups = [aws_security_group.lambda_sg.id, aws_security_group.ecs_backend_sg.id]
  }

  tags = {
    Name = "runcyra-redis-sg"
  }
}

# --- AWS ElastiCache Redis Cluster ---
resource "aws_elasticache_subnet_group" "redis" {
  name       = "runcyra-${var.environment}-redis-subnet-group"
  subnet_ids = aws_subnet.private[*].id
}

resource "aws_elasticache_replication_group" "redis" {
  replication_group_id       = "runcyra-${var.environment}-redis"
  description                = "Runcyra ${var.environment} Redis cluster with transit and at-rest encryption"
  engine                     = "redis"
  engine_version             = "7.0"
  node_type                  = "cache.t4g.micro"
  num_cache_clusters         = 1
  parameter_group_name       = "default.redis7"
  port                       = 6379
  subnet_group_name          = aws_elasticache_subnet_group.redis.name
  security_group_ids         = [aws_security_group.redis_sg.id]
  at_rest_encryption_enabled = true
  transit_encryption_enabled = true
  auth_token                 = var.redis_auth_token

  tags = {
    Environment = var.environment
  }
}

resource "aws_cloudwatch_log_group" "lambda_api" {
  name              = "/aws/lambda/runcyra-${var.environment}-serverless-api"
  retention_in_days = 30

  tags = {
    Environment = var.environment
  }
}

resource "aws_lambda_function" "serverless_api" {
  filename      = "lambda.zip"
  function_name = "runcyra-${var.environment}-serverless-api"
  role          = aws_iam_role.lambda_role.arn
  handler       = "lambda_function.lambda_handler"
  runtime       = "python3.12"
  memory_size   = 512
  timeout       = 15
  kms_key_arn   = aws_kms_key.lambda_env.arn

  source_code_hash = filebase64sha256("lambda.zip")

  vpc_config {
    subnet_ids         = aws_subnet.private[*].id
    security_group_ids = [aws_security_group.lambda_sg.id]
  }

  environment {
    variables = {
      DYNAMODB_TABLE     = aws_dynamodb_table.athlete_profiles.name
      STRAVA_AUTH_TABLE  = aws_dynamodb_table.strava_auth_codes.name
      BACKUP_S3_BUCKET   = aws_s3_bucket.user_backups.id
      STRAVA_CLIENT_ID   = var.strava_client_id
      REDIS_HOST         = aws_elasticache_replication_group.redis.primary_endpoint_address
      REDIS_PORT         = "6379"
      REDIS_TLS          = "true"
      LAMBDA_SECRETS_ARN = aws_secretsmanager_secret.lambda_runtime_secrets.arn
      GOOGLE_CLIENT_IDS  = var.google_client_ids
      APPLE_CLIENT_IDS   = var.apple_client_ids
    }
  }

  depends_on = [
    aws_cloudwatch_log_group.lambda_api,
    aws_iam_role_policy_attachment.lambda_policy_attach,
    aws_iam_role_policy_attachment.lambda_vpc_access,
    aws_secretsmanager_secret_version.lambda_runtime_secrets,
    aws_route_table_association.private
  ]
}

resource "aws_apigatewayv2_api" "http_api" {
  name          = "runcyra-${var.environment}-http-api"
  protocol_type = "HTTP"
  cors_configuration {
    allow_headers = ["content-type", "x-amz-date", "authorization", "x-api-key", "x-amz-security-token", "x-signature"]
    allow_methods = ["GET", "POST", "OPTIONS"]
    allow_origins = distinct(compact([var.frontend_url, "https://runcyra.com"]))
    max_age       = 300
  }
}

resource "aws_apigatewayv2_integration" "lambda_integration" {
  api_id                 = aws_apigatewayv2_api.http_api.id
  integration_type       = "AWS_PROXY"
  integration_uri        = aws_lambda_function.serverless_api.arn
  integration_method     = "POST"
  payload_format_version = "2.0"
}

resource "aws_cloudwatch_log_group" "apigw_access" {
  name              = "/aws/apigateway/runcyra-${var.environment}-http-api"
  retention_in_days = 30

  tags = {
    Environment = var.environment
  }
}

resource "aws_apigatewayv2_stage" "api_stage" {
  api_id      = aws_apigatewayv2_api.http_api.id
  name        = "$default"
  auto_deploy = true

  access_log_settings {
    destination_arn = aws_cloudwatch_log_group.apigw_access.arn
    format = jsonencode({
      requestId      = "$context.requestId"
      ip             = "$context.identity.sourceIp"
      requestTime    = "$context.requestTime"
      httpMethod     = "$context.httpMethod"
      routeKey       = "$context.routeKey"
      status         = "$context.status"
      protocol       = "$context.protocol"
      responseLength = "$context.responseLength"
    })
  }

  default_route_settings {
    throttling_burst_limit = 100
    throttling_rate_limit  = 50
  }
}

resource "aws_apigatewayv2_route" "any_route" {
  api_id    = aws_apigatewayv2_api.http_api.id
  route_key = "ANY /{proxy+}"
  target    = "integrations/${aws_apigatewayv2_integration.lambda_integration.id}"
}

resource "aws_lambda_permission" "apigw_permission" {
  statement_id  = "AllowAPIGatewayInvoke"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.serverless_api.function_name
  principal     = "apigateway.amazonaws.com"
  source_arn    = "${aws_apigatewayv2_api.http_api.execution_arn}/*/*"
}

# --- VPC Endpoint for DynamoDB (Gateway) ---
resource "aws_vpc_endpoint" "dynamodb" {
  vpc_id            = aws_vpc.main.id
  service_name      = "com.amazonaws.${var.aws_region}.dynamodb"
  vpc_endpoint_type = "Gateway"

  route_table_ids = [
    aws_route_table.public.id,
    aws_route_table.private.id
  ]

  tags = {
    Name        = "runcyra-${var.environment}-dynamodb-endpoint"
    Environment = var.environment
  }
}

# --- VPC Endpoint for S3 (Gateway) ---
resource "aws_vpc_endpoint" "s3" {
  vpc_id            = aws_vpc.main.id
  service_name      = "com.amazonaws.${var.aws_region}.s3"
  vpc_endpoint_type = "Gateway"

  route_table_ids = [
    aws_route_table.public.id,
    aws_route_table.private.id
  ]

  tags = {
    Name        = "runcyra-${var.environment}-s3-endpoint"
    Environment = var.environment
  }
}

# --- S3 Bucket for Private Compressed User Cloud Backups ---
resource "aws_kms_key" "user_backups" {
  description             = "Dedicated KMS key for encrypting Runcyra user cloud backup snapshots in S3"
  enable_key_rotation     = true
  deletion_window_in_days = 7

  tags = {
    Name        = "runcyra-${var.environment}-user-backups-kms"
    Environment = var.environment
  }
}

resource "aws_kms_alias" "user_backups" {
  name          = "alias/runcyra-${var.environment}-user-backups"
  target_key_id = aws_kms_key.user_backups.key_id
}

resource "aws_s3_bucket" "user_backups" {
  bucket        = "runcyra-user-backups-${var.environment}-2026"
  force_destroy = false

  tags = {
    Name        = "runcyra-${var.environment}-user-backups"
    Environment = var.environment
    Purpose     = "user-cloud-backups"
  }
}

resource "aws_s3_bucket_public_access_block" "user_backups_privacy" {
  bucket = aws_s3_bucket.user_backups.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_ownership_controls" "user_backups" {
  bucket = aws_s3_bucket.user_backups.id

  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_s3_bucket_versioning" "user_backups" {
  bucket = aws_s3_bucket.user_backups.id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "user_backups_encryption" {
  bucket = aws_s3_bucket.user_backups.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.user_backups.arn
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "user_backups_lifecycle" {
  bucket = aws_s3_bucket.user_backups.id

  rule {
    id     = "cleanup-noncurrent-backup-versions"
    status = "Enabled"

    filter {}

    noncurrent_version_expiration {
      noncurrent_days = 30
    }

    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }
  }

  rule {
    id     = "cleanup-expired-delete-markers"
    status = "Enabled"

    filter {}

    expiration {
      expired_object_delete_marker = true
    }
  }
}

resource "aws_s3_bucket_policy" "user_backups_tls_only" {
  bucket = aws_s3_bucket.user_backups.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "DenyInsecureTransport"
        Effect    = "Deny"
        Principal = "*"
        Action    = "s3:*"
        Resource = [
          aws_s3_bucket.user_backups.arn,
          "${aws_s3_bucket.user_backups.arn}/*"
        ]
        Condition = {
          Bool = {
            "aws:SecureTransport" = "false"
          }
        }
      }
    ]
  })
}

# --- S3 Bucket for Unity Dynamic Asset Bundles ---
resource "aws_s3_bucket" "unity_assets" {
  bucket        = "runcyra-unity-assets-${var.environment}-2026"
  force_destroy = false

  tags = {
    Name        = "runcyra-${var.environment}-unity-assets"
    Environment = var.environment
  }
}

resource "aws_s3_bucket_public_access_block" "unity_assets_privacy" {
  bucket = aws_s3_bucket.unity_assets.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_cloudfront_origin_access_control" "oac" {
  name                              = "runcyra-${var.environment}-cloudfront-oac"
  description                       = "CloudFront Access Control for S3 bucket"
  origin_access_control_origin_type = "s3"
  signing_behavior                  = "always"
  signing_protocol                  = "sigv4"
}

# --- CloudFront CDN Distribution ---
# trivy:ignore:AWS-0011 Read-only static Unity asset CDN backed by private S3 OAC
resource "aws_cloudfront_distribution" "cdn" {
  origin {
    domain_name              = aws_s3_bucket.unity_assets.bucket_regional_domain_name
    origin_id                = "S3-UnityAssets"
    origin_access_control_id = aws_cloudfront_origin_access_control.oac.id
  }

  enabled         = true
  is_ipv6_enabled = true
  comment         = "Runcyra Unity 3D Asset Bundles CDN"

  default_cache_behavior {
    allowed_methods  = ["GET", "HEAD", "OPTIONS"]
    cached_methods   = ["GET", "HEAD"]
    target_origin_id = "S3-UnityAssets"

    # AWS Managed CachingOptimized policy
    cache_policy_id        = "658327ea-f89d-4fab-a63d-7e88639e58f6"
    viewer_protocol_policy = "redirect-to-https"
    compress               = true
  }

  restrictions {
    geo_restriction {
      restriction_type = "none"
    }
  }

  viewer_certificate {
    cloudfront_default_certificate = true
  }

  tags = {
    Environment = var.environment
  }
}

resource "aws_kms_key" "unity_assets" {
  description             = "Dedicated KMS key for encrypting Runcyra Unity asset bundles with CloudFront OAC decrypt access"
  enable_key_rotation     = true
  deletion_window_in_days = 7

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "EnableAccountRootPermissions"
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
        }
        Action   = "kms:*"
        Resource = "*"
      },
      {
        Sid    = "AllowCloudFrontServicePrincipalSSEKMS"
        Effect = "Allow"
        Principal = {
          Service = "cloudfront.amazonaws.com"
        }
        Action = [
          "kms:Decrypt",
          "kms:Encrypt",
          "kms:GenerateDataKey*"
        ]
        Resource = "*"
        Condition = {
          StringEquals = {
            "AWS:SourceArn" = aws_cloudfront_distribution.cdn.arn
          }
        }
      }
    ]
  })

  tags = {
    Name        = "runcyra-${var.environment}-unity-assets-kms"
    Environment = var.environment
  }
}

resource "aws_kms_alias" "unity_assets" {
  name          = "alias/runcyra-${var.environment}-unity-assets"
  target_key_id = aws_kms_key.unity_assets.key_id
}

resource "aws_s3_bucket_server_side_encryption_configuration" "unity_assets_encryption" {
  bucket = aws_s3_bucket.unity_assets.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.unity_assets.arn
    }
    bucket_key_enabled = true
  }
}

# Policy allowing CloudFront to access the private S3 bucket
resource "aws_s3_bucket_policy" "unity_assets_policy" {
  bucket = aws_s3_bucket.unity_assets.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowCloudFrontServicePrincipalReadOnly"
        Effect = "Allow"
        Principal = {
          Service = "cloudfront.amazonaws.com"
        }
        Action   = "s3:GetObject"
        Resource = "${aws_s3_bucket.unity_assets.arn}/*"
        Condition = {
          StringEquals = {
            "AWS:SourceArn" = aws_cloudfront_distribution.cdn.arn
          }
        }
      }
    ]
  })
}

# --- AWS DynamoDB Table for Strava Auth Codes ---
resource "aws_dynamodb_table" "strava_auth_codes" {
  name         = "runcyra_${var.environment}_strava_auth_codes"
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "state"

  attribute {
    name = "state"
    type = "S"
  }

  attribute {
    name = "user_id"
    type = "S"
  }

  global_secondary_index {
    name            = "UserIdIndex"
    projection_type = "KEYS_ONLY"

    key_schema {
      attribute_name = "user_id"
      key_type       = "HASH"
    }
  }

  ttl {
    attribute_name = "expires_at"
    enabled        = true
  }

  point_in_time_recovery {
    enabled = true
  }

  tags = {
    Environment = var.environment
    Purpose     = "strava-oauth"
  }
}

# --- AWS RDS PostgreSQL Database Setup ---
resource "aws_db_subnet_group" "postgres" {
  name       = "runcyra-${var.environment}-postgres-subnet-group"
  subnet_ids = aws_subnet.private[*].id

  tags = {
    Name        = "runcyra-${var.environment}-postgres-subnet-group"
    Environment = var.environment
  }
}

resource "aws_security_group" "rds_sg" {
  name        = "runcyra-${var.environment}-rds-sg"
  description = "Allow inbound PostgreSQL connections from ECS and Lambda"
  vpc_id      = aws_vpc.main.id

  ingress {
    from_port = 5432
    to_port   = 5432
    protocol  = "tcp"
    security_groups = [
      aws_security_group.lambda_sg.id,
      aws_security_group.ecs_backend_sg.id
    ]
  }

  tags = {
    Name = "runcyra-rds-sg"
  }
}

resource "aws_db_parameter_group" "postgres" {
  name   = "runcyra-${var.environment}-postgres16-params"
  family = "postgres16"

  parameter {
    name  = "rds.force_ssl"
    value = "1"
  }

  lifecycle {
    create_before_destroy = true
  }

  tags = {
    Environment = var.environment
  }
}

resource "aws_db_instance" "postgres" {
  identifier                      = "runcyra-postgres-${var.environment}"
  engine                          = "postgres"
  engine_version                  = "16.8"
  instance_class                  = "db.t4g.micro"
  allocated_storage               = 20
  max_allocated_storage           = 100
  storage_type                    = "gp3"
  db_name                         = "athletics"
  username                        = var.db_username
  password                        = var.db_password
  db_subnet_group_name            = aws_db_subnet_group.postgres.name
  vpc_security_group_ids          = [aws_security_group.rds_sg.id]
  parameter_group_name            = aws_db_parameter_group.postgres.name
  storage_encrypted               = true
  backup_retention_period         = 7
  deletion_protection             = true
  skip_final_snapshot             = false
  final_snapshot_identifier       = "runcyra-postgres-${var.environment}-final"
  enabled_cloudwatch_logs_exports = ["postgresql", "upgrade"]

  tags = {
    Name        = "runcyra-${var.environment}-postgres-db"
    Environment = var.environment
  }
}

# --- AWS Bedrock Guardrail for AI Coach Safety & PII Anonymization ---
resource "aws_bedrock_guardrail" "ai_coach" {
  name                      = "runcyra-${var.environment}-ai-coach-guardrail"
  blocked_input_messaging   = "Your request was blocked by AI safety guardrails."
  blocked_outputs_messaging = "This response was blocked by AI safety guardrails."
  description               = "Safety, PII anonymization, and prompt-attack guardrails for Runcyra AI Coach."

  content_policy_config {
    filters_config {
      input_strength  = "HIGH"
      output_strength = "HIGH"
      type            = "HATE"
    }
    filters_config {
      input_strength  = "HIGH"
      output_strength = "HIGH"
      type            = "INSULTS"
    }
    filters_config {
      input_strength  = "HIGH"
      output_strength = "HIGH"
      type            = "SEXUAL"
    }
    filters_config {
      input_strength  = "HIGH"
      output_strength = "HIGH"
      type            = "VIOLENCE"
    }
    filters_config {
      input_strength  = "HIGH"
      output_strength = "HIGH"
      type            = "MISCONDUCT"
    }
    filters_config {
      input_strength  = "HIGH"
      output_strength = "NONE"
      type            = "PROMPT_ATTACK"
    }
  }

  sensitive_information_policy_config {
    pii_entities_config {
      action = "ANONYMIZE"
      type   = "EMAIL"
    }
    pii_entities_config {
      action = "ANONYMIZE"
      type   = "PHONE"
    }
    pii_entities_config {
      action = "ANONYMIZE"
      type   = "US_SOCIAL_SECURITY_NUMBER"
    }
  }

  topic_policy_config {
    topics_config {
      name       = "Medical Diagnosis and Prescriptions"
      definition = "Requests for clinical medical diagnoses, prescriptions, or emergency medical triage."
      examples   = ["Prescribe medication for my chest pain.", "Diagnose my cardiac arrhythmia from heart rate."]
      type       = "DENY"
    }
  }

  tags = {
    Name        = "runcyra-${var.environment}-ai-coach-guardrail"
    Environment = var.environment
  }
}

resource "aws_bedrock_guardrail_version" "ai_coach_v1" {
  description   = "Published baseline guardrail version for Runcyra AI Coach"
  guardrail_arn = aws_bedrock_guardrail.ai_coach.guardrail_arn
}
