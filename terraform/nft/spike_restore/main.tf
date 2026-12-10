terraform {
  required_version = "~>1.9.1"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.24"
    }
  }

  backend "s3" {
    bucket         = "prsdb-tfstate-nft"
    dynamodb_table = "tfstate-lock-nft"
    encrypt        = true
    key            = "prsdb-infra-nft-spike-restore"
    region         = "eu-west-2"
  }
}

provider "aws" {
  region              = "eu-west-2"
  allowed_account_ids = ["448120078528"]
}

data "aws_ecs_task_definition" "normal_restore" {
  task_definition = "prsdb-nft-vpc-restore-performance:3"
}

data "aws_iam_role" "orchestrator" {
  name = "nft-performance-test-orchestrator-access"
}

locals {
  account_id       = "448120078528"
  family           = "prsdb-nft-vpc-restore-spike-15m"
  bucket_arn       = "arn:aws:s3:::prsdb-seed-data-nft"
  dump_key         = "spike-seeds/pdjb-554/68c3b3e557183b82f2b1cb62fb138f1237eb385ee2b183036ec627c8a6d859af/seed-data.dump"
  dump_sha256      = "68c3b3e557183b82f2b1cb62fb138f1237eb385ee2b183036ec627c8a6d859af" # pragma: allowlist secret
  dump_bytes       = "1640429632"
  dump_version     = "zv2WNRUtLyGKfdMKVPj97DbkEOV91zfo" # pragma: allowlist secret
  seed_kms_key_arn = "arn:aws:kms:eu-west-2:448120078528:key/945ffde8-b667-4da3-bfe1-ab53a3bf188c"
  normal_container = one(jsondecode(data.aws_ecs_task_definition.normal_restore.container_definitions))
  normal_environment = {
    for entry in local.normal_container.environment : entry.name => entry.value
  }
  spike_environment = merge(local.normal_environment, {
    NFT_DUMP_KEY                 = local.dump_key
    NFT_DUMP_VERSION             = local.dump_version
    NFT_DUMP_BYTES               = local.dump_bytes
    NFT_DUMP_SHA256              = local.dump_sha256
    NFT_CERTIFICATE_DUMP_VERSION = local.dump_version
    NFT_CERTIFICATE_DUMP_BYTES   = local.dump_bytes
    NFT_CERTIFICATE_DUMP_SHA256  = local.dump_sha256
    NFT_RESTORE_TASK_FAMILY      = local.family
  })
  restore_script = file("${path.module}/../ecs_task_definition/nft_seed/performance_test_restore.sh")
  spike_script = replace(
    local.restore_script,
    "test \"$NFT_DUMP_KEY\" = seed-data.dump || fail",
    templatefile("${path.module}/spike_identity.sh.tftpl", {
      dump_version = local.dump_version
    })
  )
}

data "aws_iam_policy_document" "assume_task" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["ecs-tasks.amazonaws.com"]
    }
    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [local.account_id]
    }
    condition {
      test     = "ArnLike"
      variable = "aws:SourceArn"
      values   = ["arn:aws:ecs:eu-west-2:${local.account_id}:*"]
    }
  }
}

resource "aws_iam_role" "spike_restore" {
  name               = "nft-spike-15m-restore-task"
  assume_role_policy = data.aws_iam_policy_document.assume_task.json
}

data "aws_iam_policy_document" "spike_restore" {
  statement {
    actions   = ["s3:GetObjectVersion"]
    resources = ["${local.bucket_arn}/${local.dump_key}"]
    condition {
      test     = "StringEquals"
      variable = "s3:VersionId"
      values   = [local.dump_version]
    }
  }
  statement {
    actions   = ["kms:Decrypt"]
    resources = [local.seed_kms_key_arn]
    condition {
      test     = "StringEquals"
      variable = "kms:ViaService"
      values   = ["s3.eu-west-2.amazonaws.com"]
    }
    condition {
      test     = "StringEquals"
      variable = "kms:EncryptionContext:aws:s3:arn"
      values   = ["${local.bucket_arn}/${local.dump_key}"]
    }
  }
  statement {
    actions = ["ecs:DescribeServices"]
    resources = [
      for service in ["nft-app", "nft-one-login-simulator", "nft-async-worker"] :
      "arn:aws:ecs:eu-west-2:${local.account_id}:service/nft-app/${service}"
    ]
  }
  statement {
    actions = ["ecs:ListTasks"]
    # ListTasks requires "*"; the cluster condition scopes this read to NFT scheduled tasks.
    # tfsec:ignore:aws-iam-no-policy-wildcards
    resources = ["*"]
    condition {
      test     = "ArnEquals"
      variable = "ecs:cluster"
      values   = ["arn:aws:ecs:eu-west-2:${local.account_id}:cluster/nft-scheduled-tasks"]
    }
  }
}

resource "aws_iam_role_policy" "spike_restore" {
  name   = "read-spike-seed-version"
  role   = aws_iam_role.spike_restore.id
  policy = data.aws_iam_policy_document.spike_restore.json
}

resource "aws_ecs_task_definition" "spike_restore" {
  skip_destroy             = true
  family                   = local.family
  cpu                      = data.aws_ecs_task_definition.normal_restore.cpu
  memory                   = data.aws_ecs_task_definition.normal_restore.memory
  execution_role_arn       = data.aws_ecs_task_definition.normal_restore.execution_role_arn
  task_role_arn            = aws_iam_role.spike_restore.arn
  network_mode             = "awsvpc"
  requires_compatibilities = ["FARGATE"]

  ephemeral_storage {
    size_in_gib = 21
  }

  container_definitions = jsonencode([merge(local.normal_container, {
    command = [local.spike_script]
    environment = [
      for name, value in local.spike_environment : { name = name, value = value }
    ]
  })])

  runtime_platform {
    operating_system_family = "LINUX"
    cpu_architecture        = "X86_64"
  }

  lifecycle {
    precondition {
      condition = (
        local.normal_environment.NFT_DUMP_KEY == "seed-data.dump" &&
        local.normal_environment.NFT_DUMP_VERSION == "B0Kvb0C8MyG0z0_tzexOWst_DG4OW9jl" &&
        local.normal_environment.NFT_CERTIFICATE_VERSION == "Slbxit8aPt6zL27XiKXCsUQGWx.vRNnO" &&
        local.normal_environment.POSTGRES_MAJOR_VERSION == "16" &&
        one(local.normal_container.command) == local.restore_script &&
        local.spike_script != local.restore_script
      )
      error_message = "Normal restore :3 must retain its approved seed/certificate and exact safeguarded script."
    }
  }

  tags = {
    Type = "spike-15m-restore-task"
  }
}

data "aws_iam_policy_document" "orchestrator" {
  statement {
    actions   = ["ecs:RunTask"]
    resources = [aws_ecs_task_definition.spike_restore.arn]
    condition {
      test     = "ArnEquals"
      variable = "ecs:cluster"
      values   = ["arn:aws:ecs:eu-west-2:${local.account_id}:cluster/nft-app"]
    }
  }
  statement {
    actions   = ["iam:PassRole"]
    resources = [aws_iam_role.spike_restore.arn]
    condition {
      test     = "StringEquals"
      variable = "iam:PassedToService"
      values   = ["ecs-tasks.amazonaws.com"]
    }
  }
  statement {
    actions   = ["s3:GetObjectVersion"]
    resources = ["${local.bucket_arn}/${local.dump_key}"]
    condition {
      test     = "StringEquals"
      variable = "s3:VersionId"
      values   = [local.dump_version]
    }
  }
  statement {
    actions   = ["kms:Decrypt"]
    resources = [local.seed_kms_key_arn]
    condition {
      test     = "StringEquals"
      variable = "kms:ViaService"
      values   = ["s3.eu-west-2.amazonaws.com"]
    }
    condition {
      test     = "StringEquals"
      variable = "kms:EncryptionContext:aws:s3:arn"
      values   = ["${local.bucket_arn}/${local.dump_key}"]
    }
  }
}

resource "aws_iam_role_policy" "spike_orchestrator" {
  name   = "spike-15m-restore"
  role   = data.aws_iam_role.orchestrator.name
  policy = data.aws_iam_policy_document.orchestrator.json
}

output "task_definition_arn" {
  description = "Exact spike-only restore task revision; never dispatch the unversioned family."
  value       = aws_ecs_task_definition.spike_restore.arn
}

output "dump_pin" {
  description = "Immutable spike archive identity."
  value = {
    bucket  = "prsdb-seed-data-nft"
    key     = local.dump_key
    version = local.dump_version
    bytes   = local.dump_bytes
    sha256  = local.dump_sha256
  }
}
