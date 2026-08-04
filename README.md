# AI-Powered Allergen Compliance & Menu Translation System

> Built for the AUT AWS Workshop — deploy in ~20 minutes. Reusable by any student team.

## What This System Does

Cafe staff upload a weekly menu (PDF or photo) → the system automatically:

1. **Extracts text** from the menu using AWS Textract (OCR)
2. **Identifies allergens** using Amazon Bedrock Claude 3.5 + NZ PEAL compliance rules
3. **Translates** every dish into Spanish, German, Japanese, and Mandarin (Bedrock)
4. **Displays results** in a live dual-panel React interface with allergen badges and diet filters

Compliant with **FSANZ Standard 1.2.3 (NZ PEAL)** — the mandatory allergen labelling standard for NZ and Australia.

---

## Architecture

```
Browser (React)
    │
    ▼
AWS Amplify ──── HTTPS URL (auto-generated)
    │
    ▼
Amazon API Gateway ── Cognito JWT auth
    │
    ▼
AWS Lambda (3 functions)
    ├── Step 1: OCR Handler      → AWS Textract
    ├── Step 2: Allergen Handler → Bedrock Claude 3.5 + RAG Knowledge Base
    └── Step 3: Translate Handler→ Bedrock Claude 3.5 (ES / DE / JA / ZH)
    │
    ▼
Storage
    ├── Amazon S3       → raw PDFs, images, PEAL docs
    ├── Amazon DynamoDB → menus, allergens, translations, job status
    └── Amazon Cognito  → auth for 35 cafe branches
```

---

## Team Responsibilities

| Feature | AWS Service | Owner |
|---|---|---|
| Menu Ingestion & OCR | AWS Textract | Vedant |
| Allergen Extraction | Bedrock Claude 3.5 | Leo |
| Compliance Verification | Bedrock RAG + PEAL Rules | Leo |
| Multilingual Translation | Bedrock Claude 3.5 | Dat Dao / Banu |
| Menu API & Metadata | API Gateway + DynamoDB | Suresh |
| React Frontend UI | AWS Amplify | All |
| Infrastructure (Terraform) | All AWS Services | All |

---

## Prerequisites

Install these tools before starting:

```bash
# 1. Terraform >= 1.6
brew install terraform             # macOS
# or: https://developer.hashicorp.com/terraform/install

# 2. AWS CLI v2
brew install awscli                # macOS
# or: https://aws.amazon.com/cli/

# 3. Node.js >= 18
brew install node                  # macOS
# or: https://nodejs.org/

# 4. Python >= 3.12 (for Lambda local testing)
brew install python@3.12

# 5. Git
brew install git
```

---

## Step-by-Step Deployment

### Step 1 — AWS Account Setup

#### 1a. Configure AWS CLI

```bash
aws configure
# Enter:
#   AWS Access Key ID:     [your key]
#   AWS Secret Access Key: [your secret]
#   Default region:        us-east-1
#   Default output format: json
```

Verify it works:
```bash
aws sts get-caller-identity
```

#### 1b. Verify Bedrock Access

The AWS Model access page has been retired. Bedrock foundation models are now
**automatically available** in all commercial regions when first invoked — no
manual activation needed.

Verify Claude Sonnet 4.5 is available in your account:

```bash
aws bedrock list-foundation-models \
  --region us-east-1 \
  --query "modelSummaries[?contains(providerName,'Anthropic')].[modelId,modelName,modelLifecycle.status]" \
  --output table
```

You should see `anthropic.claude-sonnet-4-5-20250929-v1:0` with status `ACTIVE`:

```
+--------------------------------------------------+--------------------+---------+
|  anthropic.claude-sonnet-4-5-20250929-v1:0       |  Claude Sonnet 4.5 |  ACTIVE |
|  anthropic.claude-haiku-4-5-20251001-v1:0        |  Claude Haiku 4.5  |  ACTIVE |
+--------------------------------------------------+--------------------+---------+
```

This project uses **Claude Sonnet 4.5** (`anthropic.claude-sonnet-4-5-20250929-v1:0`) —
the best balance of accuracy and cost for allergen extraction and translation.

> **First-time Anthropic users only:** If you have never used an Anthropic model
> in this AWS account, the first API call may prompt you to submit a brief use case
> form. This appears inline in the console the first time you invoke the model —
> just fill it in and re-run. It only happens once per account.

---

### Step 2 — Fork & Clone the Repository

```bash
# Fork this repo on GitHub first, then:
git clone https://github.com/YOUR_GITHUB_USERNAME/aws-allergen-system.git
cd aws-allergen-system
```

---

### Step 3 — Create a GitHub Personal Access Token

Amplify needs this to pull your repository on every deploy.

1. Go to **GitHub → Settings → Developer Settings → Personal access tokens → Tokens (classic)**
2. Click **Generate new token (classic)**
3. Give it a name: `amplify-allergen-deploy`
4. Select scope: ✅ `repo`
5. Click **Generate token**
6. Copy the token — you'll use it in the next step

---

### Step 4 — Configure Terraform Variables

```bash
cd terraform
cp terraform.tfvars.example terraform.tfvars
```

Open `terraform.tfvars` and fill in your values:

```hcl
project_name = "allergen-system"    # Change if deploying multiple instances
environment  = "dev"
aws_region   = "us-east-1"

github_repository   = "https://github.com/YOUR_USERNAME/aws-allergen-system"
github_access_token = "ghp_YOUR_TOKEN_HERE"    # From Step 3

# Leave these as-is for first deploy — update after you get the Amplify URL
cognito_callback_urls   = ["http://localhost:3000/callback"]
cognito_logout_urls     = ["http://localhost:3000"]
amplify_allowed_origins = ["http://localhost:3000"]
```

> ⚠️ **Never commit `terraform.tfvars`** — it contains your GitHub token. It is in `.gitignore` by default.

---

### Step 5 — Deploy Infrastructure with Terraform

```bash
# From the terraform/ directory
cd terraform

# Download providers
terraform init

# Preview what will be created (no changes made)
terraform plan

# Deploy everything (~10–15 minutes)
terraform apply
# Type 'yes' when prompted
```

At the end you will see outputs like:

```
amplify_app_url     = "https://main.d1abc23.amplifyapp.com"
api_gateway_endpoint = "https://xyz.execute-api.us-east-1.amazonaws.com/dev"
cognito_user_pool_id = "us-east-1_XXXXXXX"
menu_uploads_bucket  = "allergen-system-menu-uploads-dev-123456789"
peal_documents_bucket = "allergen-system-peal-docs-dev-123456789"
bedrock_knowledge_base_id = "XXXXXXXX"
```

**Copy the `amplify_app_url` — this is your live website.**

---

### Step 6 — Update Cognito Callback URLs

Now that you have your real Amplify URL, update the Cognito config:

1. Open `terraform/terraform.tfvars`
2. Replace the localhost URLs:

```hcl
cognito_callback_urls   = ["https://main.d1abc23.amplifyapp.com/callback"]
cognito_logout_urls     = ["https://main.d1abc23.amplifyapp.com"]
amplify_allowed_origins = ["https://main.d1abc23.amplifyapp.com"]
```

3. Re-apply Terraform:

```bash
terraform apply
```

---

### Step 7 — Upload PEAL Compliance Documents

The Bedrock Knowledge Base needs NZ PEAL/FSANZ documents to check compliance.

```bash
# Download FSANZ Standard 1.2.3 from the official website, then upload:
aws s3 cp your-peal-document.pdf s3://$(terraform output -raw peal_documents_bucket)/

# Sync the Knowledge Base to index the documents
cd ..
chmod +x scripts/sync_knowledge_base.sh
./scripts/sync_knowledge_base.sh
```

> **Note:** The system works without PEAL documents — allergen extraction still runs,
> but the RAG compliance cross-check will be skipped.

---

### Step 8 — Create Your First User

```bash
chmod +x scripts/create_test_user.sh
./scripts/create_test_user.sh your-email@aut.ac.nz TempPass123!
```

Or create users manually in the AWS Console:
1. Go to **Cognito → User Pools → allergen-system-user-pool**
2. Click **Create user**
3. Enter email and set a temporary password

---

### Step 9 — Push Frontend Code to Trigger Build

```bash
cd ..
git add .
git commit -m "Initial deployment"
git push origin main
```

Amplify will auto-build and deploy. Watch progress at:
**AWS Console → Amplify → allergen-system-dev → main branch**

Build takes ~3–5 minutes.

---

### Step 10 — Open Your App

```bash
# Print your app URL
cd terraform
terraform output amplify_app_url
```

Open the URL → log in with your Cognito user → upload a menu PDF!

---

## Running Locally (Development)

### Frontend

```bash
cd frontend
npm install

# Create a local env file
cat > .env.local << EOF
REACT_APP_API_ENDPOINT=https://YOUR_API_ID.execute-api.us-east-1.amazonaws.com/dev
REACT_APP_AWS_REGION=us-east-1
REACT_APP_USER_POOL_ID=$(cd ../terraform && terraform output -raw cognito_user_pool_id)
REACT_APP_USER_POOL_CLIENT_ID=$(cd ../terraform && terraform output -raw cognito_user_pool_client_id)
REACT_APP_IDENTITY_POOL_ID=$(cd ../terraform && terraform output -raw cognito_identity_pool_id 2>/dev/null || echo "")
REACT_APP_S3_BUCKET=$(cd ../terraform && terraform output -raw menu_uploads_bucket)
REACT_APP_ENVIRONMENT=dev
EOF

npm start
# Opens at http://localhost:3000
```

### Lambda Functions (local testing)

```bash
cd backend/lambdas/ocr_handler
pip install -r requirements.txt

# Test with a sample event
python -c "
import json
from handler import lambda_handler

# Simulate an API Gateway request
event = {
    'httpMethod': 'POST',
    'body': json.dumps({
        'fileName': 'menu.pdf',
        'fileType': 'application/pdf',
        'cafeId': 'test-cafe'
    })
}
print(lambda_handler(event, None))
"
```

---

## How to Extend (For Students)

### Adding a New Language

1. Open `frontend/src/types/index.ts`
2. Add your language to `SUPPORTED_LANGUAGES`
3. Open `terraform/modules/lambda/main.tf`
4. Update the `translate_handler` environment variable: `TARGET_LANGUAGES = "es,de,ja,zh,fr,ko"`
5. Run `terraform apply`

### Adding a New Allergen

1. Open `backend/lambdas/allergen_handler/handler.py`
2. Add to `PEAL_ALLERGENS` list
3. Add to the `allergens` enum in `ALLERGEN_TOOL`
4. Open `frontend/src/types/index.ts`
5. Add to `AllergenType` and `ALLERGEN_CONFIG`
6. Redeploy Lambda: `terraform apply`

### Adding a New API Endpoint

1. Open `terraform/modules/api_gateway/main.tf` — add resource + method + integration
2. Create/update a Lambda handler in `backend/lambdas/`
3. Run `terraform apply`

### Connecting to Real Menu Images

Update `MenuCard.tsx` to use `item.imageUrl` if available, otherwise fall back to the placeholder emoji.

---

## Project File Structure

```
aws-allergen-system/
├── amplify.yml                        # Amplify build spec
├── .gitignore
├── scripts/
│   ├── create_test_user.sh            # Create Cognito users
│   └── sync_knowledge_base.sh        # Sync Bedrock KB with PEAL docs
│
├── terraform/                         # All infrastructure as code
│   ├── main.tf                        # Root — wires all modules
│   ├── variables.tf                   # Input variables
│   ├── outputs.tf                     # Printed after apply (URLs, IDs)
│   ├── terraform.tfvars.example       # Copy → terraform.tfvars
│   └── modules/
│       ├── vpc/          # Network isolation
│       ├── cognito/      # Auth (user pool, groups)
│       ├── s3/           # Two buckets: uploads + PEAL docs
│       ├── dynamodb/     # Four tables
│       ├── iam/          # Least-privilege Lambda + Amplify roles
│       ├── bedrock/      # Knowledge Base + OpenSearch Serverless
│       ├── lambda/       # Three pipeline functions
│       ├── api_gateway/  # REST API + Cognito auth + CORS
│       └── amplify/      # React hosting + branch deploys
│
├── backend/
│   └── lambdas/
│       ├── ocr_handler/               # Step 1: AWS Textract
│       │   ├── handler.py
│       │   └── requirements.txt
│       ├── allergen_handler/          # Step 2: Bedrock Claude 3.5
│       │   ├── handler.py
│       │   └── requirements.txt
│       └── translate_handler/         # Step 3: Bedrock translation
│           ├── handler.py
│           └── requirements.txt
│
└── frontend/
    ├── package.json
    ├── amplify.yml
    └── src/
        ├── App.tsx                    # Main layout + Cognito auth
        ├── index.tsx
        ├── types/index.ts             # Shared TypeScript types
        ├── services/api.ts            # API Gateway calls
        └── components/
            ├── UploadPanel/           # Left panel: drag-drop upload + pipeline steps
            ├── MenuPreview/           # Right panel: dish cards + search + grid
            ├── AllergenBadges/        # Allergen icon badges
            ├── DietFilter/            # Vegan/GF/Dairy-free/Keto filter dropdown
            └── LanguageSelector/      # Language picker (8 languages)
```

---

## Tearing Down (Avoid AWS Charges)

When you're done with the workshop, use the destroy script — do **not** run `terraform destroy` directly, because versioned S3 buckets with uploaded files will cause a `BucketNotEmpty` error unless emptied first.

```bash
chmod +x scripts/destroy.sh
./scripts/destroy.sh
# Type 'yes' when prompted
```

What the script does in order:
1. Reads bucket names from Terraform outputs
2. Deletes **all object versions** from both S3 buckets (menu uploads + PEAL docs)
3. Deletes **all delete markers** (created by S3 versioning)
4. Runs `terraform destroy -auto-approve` — removes every AWS resource

This covers every scenario:
- Bucket is empty → destroy proceeds normally
- Bucket has files → script empties it first, then destroys
- Bucket has many versions of the same file → all versions removed
- Bucket was already manually deleted → script skips gracefully

> **How the auto-empty works during `terraform destroy`:**
> The `null_resource` in `terraform/modules/s3/main.tf` also runs the empty logic
> automatically via a `local-exec destroy` provisioner. So even if you run
> `terraform destroy` directly (not via the script), the buckets are emptied first.

After running, all resources are gone and AWS charges stop immediately.

---

## Estimated AWS Costs (Workshop Use)

| Service | Free Tier | Workshop Est. |
|---|---|---|
| Amplify | 1,000 build mins/month | $0 |
| Lambda | 1M requests/month | $0 |
| API Gateway | 1M calls/month | $0 |
| Textract | 1,000 pages/month | $0 |
| S3 | 5 GB | $0 |
| DynamoDB | 25 GB | $0 |
| Bedrock Claude 3.5 | Pay per token | ~$1–3 per demo |
| OpenSearch Serverless (KB) | No free tier | ~$3/day |
| Cognito | 50,000 MAU | $0 |

**Tear down after the workshop to avoid OpenSearch charges.**

---

## Troubleshooting

### "AccessDeniedException" from Bedrock

Model access not enabled. Follow Step 1b above.

### Amplify build fails

Check build logs in AWS Console → Amplify → your app → the failed build.
Most common cause: wrong `REACT_APP_*` environment variables.

### Lambda times out

Increase timeout in `terraform/modules/lambda/main.tf`:
```hcl
locals {
  lambda_timeout = 600  # 10 minutes
}
```
Then run `terraform apply`.

### "No dishes found" after upload

The menu OCR text may not contain descriptions.
Check `PROCESSING_JOBS_TABLE` in DynamoDB for the job status and error messages.

### CORS errors in browser

Make sure Amplify URL is added to:
- `amplify_allowed_origins` in `terraform.tfvars`
- `cognito_callback_urls` in `terraform.tfvars`

Then run `terraform apply`.

---

## References

- [FSANZ Standard 1.2.3 — Mandatory warning and advisory statements](https://www.foodstandards.gov.au/food-standards-code/food-standards-code-home)
- [NZ MPI PEAL (Pre-packaged food allergen labelling)](https://www.mpi.govt.nz/food-business/labelling-food-and-beverages/allergen-labelling/)
- [Amazon Bedrock Claude 3.5 Docs](https://docs.aws.amazon.com/bedrock/latest/userguide/model-ids.html)
- [AWS Textract AnalyzeDocument](https://docs.aws.amazon.com/textract/latest/dg/API_AnalyzeDocument.html)
- [Terraform AWS Provider Docs](https://registry.terraform.io/providers/hashicorp/aws/latest/docs)
