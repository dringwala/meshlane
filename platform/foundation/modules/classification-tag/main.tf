# The single definition of the classification LF-tag (ADR 007, ADR 017).
# Every domain account gets its own copy from this module.
#
# Read ADR 017 "Changing tags" before editing. AWS does not stop the removal of
# a value that is in use: everyone whose access came through it loses it.
resource "aws_lakeformation_lf_tag" "classification" {
  key    = "classification"
  values = ["public", "internal", "confidential", "restricted"]

  lifecycle {
    # Replacing or deleting the tag silently strips it from every resource.
    # To tear an account down, remove it from state first (see the README).
    prevent_destroy = true
  }
}
