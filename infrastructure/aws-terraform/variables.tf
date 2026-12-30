variable "aws_region" {
  type        = string
  default     = "eu-west-1"
  description = "The AWS region to deploy all resources in"
}

variable "bedrock_model_id" {
  type        = string
  default     = "eu.anthropic.claude-haiku-4-5-20251001-v1:0"
  description = "Active AWS Bedrock inference profile ID for AI Coach and Athlete Story"
}

variable "availability_zones" {
  type        = list(string)
  default     = ["eu-west-1a", "eu-west-1b"]
  description = "The target AWS availability zones for high availability"
}

variable "db_username" {
  type        = string
  default     = "runcyra_admin"
  description = "Master username for the RDS PostgreSQL database"
}

variable "db_password" {
  type        = string
  sensitive   = true
  description = "Master password for the RDS PostgreSQL database (inject via TF_VAR_db_password)"
}

variable "hmac_secret_key" {
  type        = string
  sensitive   = true
  description = "Cryptographic HMAC secret key shared between Lambda and mobile client (inject via TF_VAR_hmac_secret_key)"
}

variable "strava_client_secret" {
  type        = string
  sensitive   = true
  description = "Strava OAuth client secret for Lambda token exchange (inject via TF_VAR_strava_client_secret)"
}

variable "revenuecat_api_key" {
  type        = string
  sensitive   = true
  description = "RevenueCat webhook bearer token (inject via TF_VAR_revenuecat_api_key)"
}

variable "session_secret" {
  type        = string
  sensitive   = true
  description = "Distinct server-side HMAC key for deriving per-user session keys (inject via TF_VAR_session_secret)"
}

variable "google_client_ids" {
  type        = string
  default     = ""
  description = "Comma-separated Google OAuth client IDs permitted for POST /login audience checks"
}

variable "apple_client_ids" {
  type        = string
  default     = ""
  description = "Comma-separated Apple Sign-In service/bundle IDs permitted for POST /login audience checks"
}

variable "redis_auth_token" {
  type        = string
  sensitive   = true
  description = "ElastiCache Redis AUTH token (16-128 characters, inject via TF_VAR_redis_auth_token)"
}

variable "backend_image" {
  type        = string
  default     = "ghcr.io/pavelnovosad/runcyra/backend@sha256:0000000000000000000000000000000000000000000000000000000000000000"
  description = "Immutable digest image reference for the backend API container (inject via TF_VAR_backend_image)"
}

variable "jwt_secret" {
  type        = string
  sensitive   = true
  description = "HS256 JWT signing secret for backend API (inject via TF_VAR_jwt_secret)"
}

variable "token_encryption_key" {
  type        = string
  sensitive   = true
  description = "Dedicated AES-256-GCM key for PostgreSQL OAuth tokens (inject via TF_VAR_token_encryption_key)"
}

variable "backend_domain" {
  type        = string
  default     = "api.runcyra.com"
  description = "Primary TLS domain name for the ECS backend Application Load Balancer ACM certificate"
}

variable "environment" {
  type        = string
  default     = "production"
  description = "Deployment environment name used to isolate Terraform resources and state (staging or production)"

  validation {
    condition     = contains(["staging", "production"], var.environment)
    error_message = "environment must be either staging or production."
  }
}

variable "frontend_url" {
  type        = string
  default     = "https://app.runcyra.com"
  description = "Allowed origin URL for browser CORS requests (inject via TF_VAR_frontend_url)"
}

variable "strava_client_id" {
  type        = string
  default     = ""
  description = "Strava OAuth application client ID (inject via TF_VAR_strava_client_id)"
}

variable "strava_callback_url" {
  type        = string
  default     = "https://api.runcyra.com/api/v1/auth/strava/callback"
  description = "Strava OAuth callback redirect URI (inject via TF_VAR_strava_callback_url)"
}

variable "strava_webhook_verify_token" {
  type        = string
  sensitive   = true
  default     = ""
  description = "Strava webhook subscription verification token (inject via TF_VAR_strava_webhook_verify_token)"
}

variable "strava_webhook_subscription_id" {
  type        = string
  default     = ""
  description = "Strava webhook subscription ID for fail-closed webhook validation"
}

variable "token_encryption_legacy_keys" {
  type        = string
  sensitive   = true
  default     = ""
  description = "Optional comma-separated legacy keys for zero-downtime OAuth token key rotation"
}

variable "route53_zone_id" {
  type        = string
  default     = ""
  description = "Optional Route53 hosted zone ID for automated ACM DNS validation records"
}

variable "ghcr_credentials_secret_arn" {
  type        = string
  default     = ""
  description = "Optional Secrets Manager ARN with GHCR pull credentials for private container images"
}

variable "acm_certificate_arn" {
  type        = string
  default     = ""
  description = "Optional pre-validated ACM certificate ARN when Route53 DNS validation is managed externally"
}

variable "enable_unity_assets_cdn" {
  type        = bool
  default     = false
  description = "Opt-in flag to provision the Unity Assets S3 bucket, KMS key, and CloudFront OAC CDN (disabled by default until Unity Addressables are implemented)"
}

