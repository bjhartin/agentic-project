# Log-based metrics derived from bb-log.sh lines (see building-block-skill SKILL.md).
# Tags are the rollup dimensions; keep them low-cardinality (never trace_guid).
locals {
  bb_dims   = { skill = "@skill", pr = "@PR", product = "@product", user = "@user" }
  bb_finish = "@skill:building-block-* @status:(finished OR failed)"
}

resource "datadog_logs_metric" "run_duration" {
  name = "bb.skill.run.duration_ms"
  compute {
    aggregation_type    = "distribution"
    path                = "@duration_ms"
    include_percentiles = true
  }
  filter { query = local.bb_finish }
  dynamic "group_by" {
    for_each = local.bb_dims
    content {
      path     = group_by.value
      tag_name = group_by.key
    }
  }
}

resource "datadog_logs_metric" "run_loops" {
  name = "bb.skill.run.loops"
  compute {
    aggregation_type    = "distribution"
    path                = "@loops"
    include_percentiles = true
  }
  filter { query = local.bb_finish }
  dynamic "group_by" {
    for_each = local.bb_dims
    content {
      path     = group_by.value
      tag_name = group_by.key
    }
  }
}

resource "datadog_logs_metric" "run_count" {
  name = "bb.skill.run.count"
  compute { aggregation_type = "count" }
  filter { query = local.bb_finish }
  dynamic "group_by" {
    for_each = merge(local.bb_dims, { status = "@status" })
    content {
      path     = group_by.value
      tag_name = group_by.key
    }
  }
}

resource "datadog_logs_metric" "verification_failed" {
  name = "bb.skill.verification_failed.count"
  compute { aggregation_type = "count" }
  filter { query = "@skill:building-block-* @status:verification-failed" }
  dynamic "group_by" {
    for_each = local.bb_dims
    content {
      path     = group_by.value
      tag_name = group_by.key
    }
  }
}
