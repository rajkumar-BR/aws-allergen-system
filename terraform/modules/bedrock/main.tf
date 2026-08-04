################################################################################
# Bedrock Module
#
# The Knowledge Base (OpenSearch Serverless + RAG) is OPTIONAL.
# Set var.enable_knowledge_base = true to deploy it.
# Set var.enable_knowledge_base = false (default) to skip it — the allergen
# Lambda already handles an empty BEDROCK_KNOWLEDGE_BASE_ID gracefully and
# skips the PEAL compliance cross-check step.
#
# Core allergen extraction and translation work without the KB.
################################################################################

# ── IAM Role (always created — Lambda needs it regardless of KB) ──────────────
data "aws_iam_policy_document" "bedrock_kb_assume_role" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["bedrock.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [var.account_id]
    }
  }
}

resource "aws_iam_role" "bedrock_kb" {
  name               = "${var.project_name}-bedrock-kb-role-${var.environment}"
  assume_role_policy = data.aws_iam_policy_document.bedrock_kb_assume_role.json

  tags = {
    Name        = "${var.project_name}-bedrock-kb-role"
    Environment = var.environment
  }
}

resource "aws_iam_role_policy" "bedrock_kb" {
  name = "${var.project_name}-bedrock-kb-policy-${var.environment}"
  role = aws_iam_role.bedrock_kb.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "S3PEALDocsAccess"
        Effect = "Allow"
        Action = ["s3:GetObject", "s3:ListBucket"]
        Resource = [
          var.peal_documents_bucket_arn,
          "${var.peal_documents_bucket_arn}/*"
        ]
      },
      {
        Sid    = "BedrockEmbeddingModel"
        Effect = "Allow"
        Action = ["bedrock:InvokeModel"]
        Resource = [
          "arn:aws:bedrock:${var.aws_region}::foundation-model/amazon.titan-embed-text-v2:0"
        ]
      },
      {
        Sid    = "OpenSearchServerlessAccess"
        Effect = "Allow"
        Action = ["aoss:APIAccessAll"]
        Resource = "arn:aws:aoss:${var.aws_region}:${var.account_id}:collection/*"
      }
    ]
  })
}

# ══════════════════════════════════════════════════════════════════════════════
# OPTIONAL: Full Knowledge Base with OpenSearch Serverless
# Only deployed when var.enable_knowledge_base = true
# ══════════════════════════════════════════════════════════════════════════════

resource "aws_opensearchserverless_security_policy" "kb_encryption" {
  count       = var.enable_knowledge_base ? 1 : 0
  name        = "${var.project_name}-kb-enc-${var.environment}"
  type        = "encryption"
  description = "Encryption policy for Bedrock KB vector store"

  policy = jsonencode({
    Rules = [
      {
        Resource     = ["collection/${var.project_name}-kb-${var.environment}"]
        ResourceType = "collection"
      }
    ]
    AWSOwnedKey = true
  })
}

resource "aws_opensearchserverless_security_policy" "kb_network" {
  count       = var.enable_knowledge_base ? 1 : 0
  name        = "${var.project_name}-kb-net-${var.environment}"
  type        = "network"
  description = "Network policy for Bedrock KB vector store"

  # Network policies only support ResourceType: collection or dashboard
  policy = jsonencode([
    {
      Rules = [
        {
          Resource     = ["collection/${var.project_name}-kb-${var.environment}"]
          ResourceType = "collection"
        }
      ]
      AllowFromPublic = true
    }
  ])
}

resource "aws_opensearchserverless_access_policy" "kb" {
  count       = var.enable_knowledge_base ? 1 : 0
  name        = "${var.project_name}-kb-access-${var.environment}"
  type        = "data"
  description = "Data access policy for Bedrock KB"

  depends_on = [aws_iam_role.bedrock_kb]

  policy = jsonencode([
    {
      Rules = [
        {
          Resource = ["collection/${var.project_name}-kb-${var.environment}"]
          Permission = [
            "aoss:CreateCollectionItems",
            "aoss:DeleteCollectionItems",
            "aoss:UpdateCollectionItems",
            "aoss:DescribeCollectionItems"
          ]
          ResourceType = "collection"
        },
        {
          Resource = ["index/${var.project_name}-kb-${var.environment}/*"]
          Permission = [
            "aoss:CreateIndex",
            "aoss:DeleteIndex",
            "aoss:UpdateIndex",
            "aoss:DescribeIndex",
            "aoss:ReadDocument",
            "aoss:WriteDocument"
          ]
          ResourceType = "index"
        }
      ]
      Principal = [
        aws_iam_role.bedrock_kb.arn,
        "arn:aws:iam::${var.account_id}:root"
      ]
    }
  ])
}

resource "aws_opensearchserverless_collection" "kb" {
  count       = var.enable_knowledge_base ? 1 : 0
  name        = "${var.project_name}-kb-${var.environment}"
  type        = "VECTORSEARCH"
  description = "Vector store for Bedrock PEAL Knowledge Base"

  depends_on = [
    aws_opensearchserverless_security_policy.kb_encryption,
    aws_opensearchserverless_security_policy.kb_network,
    aws_opensearchserverless_access_policy.kb
  ]

  tags = {
    Name        = "${var.project_name}-kb-collection"
    Environment = var.environment
  }
}

resource "aws_bedrockagent_knowledge_base" "peal" {
  count       = var.enable_knowledge_base ? 1 : 0
  name        = "${var.project_name}-peal-kb-${var.environment}"
  description = "NZ MPI PEAL FSANZ Standard 1.2.3 knowledge base for allergen compliance RAG"
  role_arn    = aws_iam_role.bedrock_kb.arn

  knowledge_base_configuration {
    type = "VECTOR"

    vector_knowledge_base_configuration {
      embedding_model_arn = "arn:aws:bedrock:${var.aws_region}::foundation-model/amazon.titan-embed-text-v2:0"
    }
  }

  storage_configuration {
    type = "OPENSEARCH_SERVERLESS"

    opensearch_serverless_configuration {
      collection_arn    = aws_opensearchserverless_collection.kb[0].arn
      vector_index_name = "peal-allergen-index"

      field_mapping {
        vector_field   = "embedding"
        text_field     = "text"
        metadata_field = "metadata"
      }
    }
  }

  depends_on = [
    aws_opensearchserverless_collection.kb,
    aws_iam_role_policy.bedrock_kb
  ]

  tags = {
    Name        = "${var.project_name}-peal-kb"
    Environment = var.environment
    Purpose     = "NZ PEAL allergen compliance RAG"
  }
}

resource "aws_bedrockagent_data_source" "peal_docs" {
  count             = var.enable_knowledge_base ? 1 : 0
  knowledge_base_id = aws_bedrockagent_knowledge_base.peal[0].id
  name              = "${var.project_name}-peal-docs-source"
  description       = "FSANZ Standard 1.2.3 and NZ MPI PEAL guidelines"

  data_source_configuration {
    type = "S3"

    s3_configuration {
      bucket_arn = var.peal_documents_bucket_arn
    }
  }

  vector_ingestion_configuration {
    chunking_configuration {
      chunking_strategy = "FIXED_SIZE"

      fixed_size_chunking_configuration {
        max_tokens         = 512
        overlap_percentage = 20
      }
    }
  }
}
