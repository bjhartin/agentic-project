# Terraform has no resource for Logs Explorer saved views or facets, so the managed "view" is a
# dashboard with a log stream whose columns are the structured fields emitted by bb-log.sh.
locals {
  bb_fields = ["@product", "@repo", "@branch", "@PR", "@user", "@skill", "@trace_guid"]
}

resource "datadog_dashboard" "building_block_runs" {
  title       = "Building-block skill runs"
  description = "Start/finish logs from building-block-* skills. Managed by Terraform."
  layout_type = "ordered"

  template_variable {
    name             = "skill"
    prefix           = "skill"
    available_values = []
  }

  template_variable {
    name   = "repo"
    prefix = "repo"
  }

  widget {
    list_stream_definition {
      title = "Runs (filter with the skill / repo variables or search @trace_guid)"

      request {
        response_format = "event_list"
        columns {
          field = "timestamp"
          width = "auto"
        }
        columns {
          field = "message"
          width = "auto"
        }
        dynamic "columns" {
          for_each = local.bb_fields
          content {
            field = columns.value
            width = "auto"
          }
        }
        query {
          data_source  = "logs_stream"
          query_string = "@skill:building-block-* $skill $repo"
          storage      = "hot"
        }
      }
    }
  }
}

output "building_block_runs_url" {
  value = "https://app.${var.datadog_site}${datadog_dashboard.building_block_runs.url}"
}
