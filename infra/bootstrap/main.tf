locals {
  repo       = "${var.github_owner}/${var.github_repository}"
  bucket_arn = aws_s3_bucket.state.arn
  state_arn  = "${local.bucket_arn}/${var.state_key_prefix}*"
  oidc_arn   = var.create_oidc_provider ? aws_iam_openid_connect_provider.github[0].arn : data.aws_iam_openid_connect_provider.github[0].arn
  oidc_host  = "token.actions.githubusercontent.com"
}

resource "aws_s3_bucket" "state" {
  bucket = var.state_bucket

  lifecycle {
    prevent_destroy = true
  }
}

resource "aws_s3_bucket_versioning" "state" {
  bucket = aws_s3_bucket.state.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "state" {
  bucket = aws_s3_bucket.state.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_public_access_block" "state" {
  bucket                  = aws_s3_bucket.state.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

data "aws_iam_policy_document" "tls_only" {
  statement {
    sid       = "DenyInsecureTransport"
    effect    = "Deny"
    actions   = ["s3:*"]
    resources = [local.bucket_arn, "${local.bucket_arn}/*"]
    principals {
      type        = "*"
      identifiers = ["*"]
    }
    condition {
      test     = "Bool"
      variable = "aws:SecureTransport"
      values   = ["false"]
    }
  }
}

resource "aws_s3_bucket_policy" "state" {
  bucket     = aws_s3_bucket.state.id
  policy     = data.aws_iam_policy_document.tls_only.json
  depends_on = [aws_s3_bucket_public_access_block.state]
}

resource "aws_iam_openid_connect_provider" "github" {
  count          = var.create_oidc_provider ? 1 : 0
  url            = "https://${local.oidc_host}"
  client_id_list = ["sts.amazonaws.com"]
}

data "aws_iam_openid_connect_provider" "github" {
  count = var.create_oidc_provider ? 0 : 1
  url   = "https://${local.oidc_host}"
}

# Two roles so a PR (untrusted until reviewed) can only read state, while apply needs the `infra` environment.
data "aws_iam_policy_document" "trust" {
  for_each = {
    plan  = "repo:${local.repo}:pull_request"
    apply = "repo:${local.repo}:environment:${var.apply_environment}"
  }

  statement {
    actions = ["sts:AssumeRoleWithWebIdentity"]
    principals {
      type        = "Federated"
      identifiers = [local.oidc_arn]
    }
    condition {
      test     = "StringEquals"
      variable = "${local.oidc_host}:aud"
      values   = ["sts.amazonaws.com"]
    }
    condition {
      test     = "StringEquals"
      variable = "${local.oidc_host}:sub"
      values   = [each.value]
    }
  }
}

resource "aws_iam_role" "ci" {
  for_each           = data.aws_iam_policy_document.trust
  name               = "${var.github_repository}-tf-${each.key}"
  assume_role_policy = each.value.json
}

# Plan runs with -lock=false, so read-only is enough; apply also writes state and creates/deletes the native
# lock file. Delete is limited to *.tflock so a state object can never be deleted (or hidden by a delete marker).
data "aws_iam_policy_document" "access" {
  for_each = {
    plan  = ["s3:GetObject"]
    apply = ["s3:GetObject", "s3:PutObject"]
  }

  statement {
    actions   = ["s3:ListBucket"]
    resources = [local.bucket_arn]
  }
  statement {
    actions   = each.value
    resources = [local.state_arn]
  }

  dynamic "statement" {
    for_each = each.key == "apply" ? [1] : []
    content {
      actions   = ["s3:DeleteObject"]
      resources = ["${local.state_arn}.tflock"]
    }
  }
}

resource "aws_iam_role_policy" "ci" {
  for_each = data.aws_iam_policy_document.access
  name     = "state-${each.key}"
  role     = aws_iam_role.ci[each.key].id
  policy   = each.value.json
}

output "state_bucket" {
  value = aws_s3_bucket.state.id
}

output "ci_role_arns" {
  value = { for k, r in aws_iam_role.ci : k => r.arn }
}
