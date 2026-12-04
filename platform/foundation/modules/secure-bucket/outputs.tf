output "name" {
  value = aws_s3_bucket.this.bucket
}

output "arn" {
  value = "arn:${data.aws_partition.current.partition}:s3:::${local.name}"
}
