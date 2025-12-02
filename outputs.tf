output "guardduty_detector_id" {
  description = "GuardDuty detector ID for this account and region."
  value       = aws_guardduty_detector.this.id
}

output "eventbridge_rule_arn" {
  description = "EventBridge rule ARN matching high and critical GuardDuty findings."
  value       = aws_cloudwatch_event_rule.high_findings.arn
}

output "sns_topic_arn" {
  description = "Encrypted SNS topic ARN for findings notifications."
  value       = aws_sns_topic.findings.arn
}

output "dead_letter_queue_url" {
  description = "SQS queue URL containing events that could not be delivered to SNS."
  value       = aws_sqs_queue.eventbridge_dlq.url
}

