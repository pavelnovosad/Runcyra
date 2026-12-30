output "vpc_id" {
  value       = aws_vpc.main.id
  description = "The ID of the generated production VPC"
}

output "ecs_cluster_name" {
  value       = aws_ecs_cluster.main.name
  description = "The name of the production ECS cluster"
}

output "dynamodb_table_name" {
  value       = aws_dynamodb_table.athlete_profiles.name
  description = "The name of the DynamoDB user profile table"
}

output "aws_sync_endpoint" {
  value       = aws_apigatewayv2_api.http_api.api_endpoint
  description = "The serverless REST API base URL for syncing user progress and leaderboards"
}

output "redis_primary_endpoint" {
  value       = aws_elasticache_replication_group.redis.primary_endpoint_address
  description = "The connection endpoint for the Redis leaderboards cluster"
}

output "cloudfront_cdn_domain" {
  value       = var.enable_unity_assets_cdn ? aws_cloudfront_distribution.cdn[0].domain_name : null
  description = "The global CloudFront CDN domain name for Unity asset bundles (null when enable_unity_assets_cdn is false)"
}

output "rds_endpoint" {
  value       = aws_db_instance.postgres.endpoint
  description = "The connection endpoint for the RDS PostgreSQL database"
}

output "rds_hostname" {
  value       = aws_db_instance.postgres.address
  description = "The database hostname/address for the RDS PostgreSQL database"
}

output "rds_instance_identifier" {
  value       = aws_db_instance.postgres.identifier
  description = "The RDS PostgreSQL DB instance identifier for the active environment"
}

output "bedrock_guardrail_id" {
  value       = aws_bedrock_guardrail.ai_coach.guardrail_id
  description = "The Bedrock Guardrail ID for Runcyra AI Coach safety enforcement"
}

output "bedrock_guardrail_version" {
  value       = aws_bedrock_guardrail_version.ai_coach_v1.version
  description = "The published Bedrock Guardrail version for Runcyra AI Coach"
}

output "revenuecat_webhook_secret_arn" {
  value       = aws_secretsmanager_secret.revenuecat_webhook_secret.arn
  description = "Secrets Manager ARN carrying REVENUECAT_WEBHOOK_SECRET for ECS backend runtime"
}

output "ecs_backend_task_definition_arn" {
  value       = aws_ecs_task_definition.backend_api.arn
  description = "ECS Fargate Task Definition ARN binding REVENUECAT_WEBHOOK_SECRET and OIDC client IDs"
}

output "ecs_service_name" {
  value       = aws_ecs_service.backend_api.name
  description = "The name of the ECS Fargate backend API service"
}

output "ecs_private_subnet_ids" {
  value       = aws_subnet.private[*].id
  description = "Private subnet IDs used by ECS Fargate backend tasks and DB migrations"
}

output "ecs_backend_security_group_id" {
  value       = aws_security_group.ecs_backend_sg.id
  description = "Security group ID attached to ECS Fargate backend tasks and DB migrations"
}

output "backend_alb_dns_name" {
  value       = aws_lb.backend_alb.dns_name
  description = "DNS hostname of the HTTPS Application Load Balancer fronting the ECS backend API"
}

