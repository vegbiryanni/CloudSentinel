# CloudSentinel

CloudSentinel is an AWS-native, Terraform-provisioned security monitoring baseline. It enables Amazon GuardDuty, routes high and critical findings through Amazon EventBridge, and sends notifications to an encrypted Amazon SNS topic. EventBridge uses an encrypted Amazon SQS dead-letter queue if SNS delivery fails.

The project contains Terraform configuration only. It does not deploy standalone application scripts, Lambda functions, or automatic containment actions. Alerts are informational; an operator investigates and responds.

## Architecture

![CloudSentinel architecture diagram](docs/cloudsentinel-architecture.svg)

[Open the standalone SVG architecture diagram](docs/cloudsentinel-architecture.svg).

```text
AWS activity and supported data sources
                 |
                 v
       Amazon GuardDuty detector
                 |  GuardDuty Finding events (severity >= 7)
                 v
       Amazon EventBridge rule
           |             |
           v             v
   Encrypted SNS      Encrypted SQS
   email topic         dead-letter queue
           |
           v
   Confirmed email subscriber
```

GuardDuty analyzes its supported AWS data sources. EventBridge receives GuardDuty finding events and filters to severity 7 or higher. SNS delivers a finding notification to the configured email address after the recipient confirms the subscription. EventBridge retries failed target delivery and stores undeliverable events in the SQS DLQ. No IAM user or role is created by this project; Terraform runs with the operator's existing AWS credentials.

## AWS resources

| Resource | Purpose | Cost notes |
| --- | --- | --- |
| GuardDuty detector | Threat detection in one AWS account and region | Main variable cost; billed by analyzed data and enabled protection plans. |
| EventBridge rule and target | Select high/critical findings and route them | Event charges may apply at volume. |
| SNS topic and email subscription | Encrypted-at-rest notification topic and email alert | SNS request charges may apply; email delivery support/limits apply. |
| SQS dead-letter queue | Encrypted-at-rest holding queue for failed target delivery | Low usage is typically small, but requests are billable. |

Terraform creates the GuardDuty detector and does not explicitly configure optional protection-plan features. Account-level GuardDuty auto-enablement or existing preferences may activate additional coverage, so review the GuardDuty console and regional pricing before deployment. GuardDuty is pay-as-you-go; do not assume the free trial applies. See [GuardDuty pricing](https://aws.amazon.com/guardduty/pricing/) and [GuardDuty pricing guidance](https://docs.aws.amazon.com/guardduty/latest/ug/guardduty-pricing.html).

## Repository structure

```text
.
├── versions.tf       Terraform and AWS provider constraints
├── variables.tf      Region, alert address, naming, and tags
├── main.tf           GuardDuty, EventBridge, SNS, SQS, and scoped policies
├── outputs.tf        Resource identifiers for operations
├── terraform.tfvars.example
├── README.md
└── docs/
    └── cloudsentinel-architecture.svg
```

## Prerequisites

- Terraform 1.6 or later
- AWS CLI v2 and credentials for a non-production or dedicated sandbox account
- An AWS region where GuardDuty is available
- Permission to enable GuardDuty and create the listed EventBridge, SNS, and SQS resources
- Access to the email inbox used for alerts

Before planning, check whether GuardDuty is already enabled in the target account and region. If a detector exists, import and review it into Terraform state or adapt the configuration; do not attempt to create a second detector.

The deployment does not create AWS credentials or grant itself permissions. Use a short-lived role/session and grant only the permissions required to manage the resources in this plan. Avoid access keys in files, shell history, or Terraform variables.

## Configure and deploy

From the repository root:

```sh
cp terraform.tfvars.example terraform.tfvars
# Edit terraform.tfvars and set alert_email to an address you control.
terraform fmt -check -recursive
terraform init
terraform validate
terraform plan -out=cloudsentinel.tfplan
terraform show cloudsentinel.tfplan
terraform apply cloudsentinel.tfplan
```

Review the plan carefully before applying. Enabling GuardDuty changes account-level monitoring in the selected region and can incur usage charges. Confirm the SNS subscription using the confirmation link sent to the configured address. Terraform cannot confirm an email subscription on the recipient's behalf.

## Verify alerts

After deployment and email subscription confirmation, create GuardDuty sample findings:

```sh
aws guardduty create-sample-findings \
  --detector-id "$(terraform output -raw guardduty_detector_id)" \
  --finding-types "Recon:EC2/PortProbeUnprotectedPort"
```

Then check the configured inbox for an alert. Sample findings use AWS's GuardDuty test mechanism and do not represent a real incident. If delivery fails, inspect the EventBridge rule's target metrics and the `cloudsentinel-dlq` queue. The DLQ is intentionally not wired to an automatic processor; inspect and redrive messages only after determining the cause.

To review resources without applying changes:

```sh
terraform plan
terraform output
```

## Security and operational boundaries

- No IAM policy grants resource mutation or automated containment.
- The SQS resource policy permits EventBridge to send only for this project's rule ARN and source account.
- The SNS resource policy permits EventBridge to publish only for this rule ARN and source account.
- SNS and SQS use the AWS-managed service keys for encryption at rest; no customer-managed KMS key or key policy is created.
- Alert recipients should be security operators. Treat finding emails as sensitive because they can include account, resource, and threat details.
- Terraform state can contain infrastructure metadata. Use an encrypted, access-controlled remote backend for team use; the default local state is ignored by Git.
- This is a single-account, single-region notification baseline, not a SIEM, compliance certification, or incident response system. Multi-account aggregation, long-term finding storage, automated remediation, and a formal on-call workflow are outside scope.

## Cleanup

First review what will be removed, then destroy only from this project and the same workspace:

```sh
terraform plan -destroy
terraform destroy
```

Destroying the managed detector disables GuardDuty in this region and removes its existing findings. Check the plan and account ownership before destroying, especially if you imported a detector used by other workloads. Afterward, delete the local state and plan files securely when no longer needed, and confirm there are no remaining billable resources.

## GitHub and validation

The repository contains only Terraform configuration and documentation. Keep `terraform.tfvars`, state files, plan files, credentials, and other sensitive data out of version control. Run `terraform fmt -check -recursive`, `terraform init`, and `terraform validate` before deployment. Initialization and validation do not connect to an AWS account or require AWS credentials; planning and deployment do.

