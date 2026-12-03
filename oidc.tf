locals {
  github_oidc_repos           = concat(var.github_oidc_repos, var.oidc_repo != null ? [var.oidc_repo] : [])
  create_github_oidc_provider = var.enable_github_oidc && var.existing_github_oidc_provider_arn == null
  github_oidc_provider_arn    = try(aws_iam_openid_connect_provider.github[0].arn, var.existing_github_oidc_provider_arn)
}

data "tls_certificate" "github" {
  count = local.create_github_oidc_provider ? 1 : 0
  url   = "https://token.actions.githubusercontent.com/.well-known/openid-configuration"
}

resource "aws_iam_openid_connect_provider" "github" {
  count           = local.create_github_oidc_provider ? 1 : 0
  url             = "https://token.actions.githubusercontent.com"
  client_id_list  = ["sts.amazonaws.com"]
  thumbprint_list = [data.tls_certificate.github[0].certificates[0].sha1_fingerprint]
}

data "aws_iam_policy_document" "github_actions_assume_role" {
  count = var.enable_github_oidc ? 1 : 0

  statement {
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [local.github_oidc_provider_arn]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }

    condition {
      test     = "StringLike"
      variable = "token.actions.githubusercontent.com:sub"
      values   = local.github_oidc_repos
    }
  }
}
