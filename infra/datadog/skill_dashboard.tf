# Manager view: pick a PR (and optionally skill) to see how Copilot worked on it.
resource "datadog_dashboard" "skill_runs" {
  title       = "Copilot building-block skills"
  description = "Time, loops and outcomes of Copilot skill runs. Pick a PR with the $pr variable."
  layout_type = "ordered"

  template_variable {
    name             = "pr"
    prefix           = "pr"
    available_values = []
    defaults         = ["*"]
  }
  template_variable {
    name     = "skill"
    prefix   = "skill"
    defaults = ["*"]
  }

  widget {
    query_value_definition {
      title = "Skill runs"
      request {
        q = "sum:bb.skill.run.count{$pr,$skill}.as_count()"
      }
      autoscale = true
      precision = 0
    }
  }
  widget {
    query_value_definition {
      title = "Failed runs"
      request {
        q = "sum:bb.skill.run.count{$pr,$skill,status:failed}.as_count()"
      }
      precision = 0
    }
  }
  widget {
    query_value_definition {
      title = "Total Copilot time (minutes)"
      request {
        q = "sum:bb.skill.run.duration_ms{$pr,$skill}.as_count()/60000"
      }
      precision = 1
    }
  }
  widget {
    query_value_definition {
      title = "Verification failures (loops)"
      request {
        q = "sum:bb.skill.verification_failed.count{$pr,$skill}.as_count()"
      }
      precision = 0
    }
  }
  widget {
    toplist_definition {
      title = "Time by skill (minutes)"
      request {
        q = "sum:bb.skill.run.duration_ms{$pr,$skill} by {skill}.as_count()/60000"
      }
    }
  }
  widget {
    toplist_definition {
      title = "Loops by skill"
      request {
        q = "sum:bb.skill.verification_failed.count{$pr,$skill} by {skill}.as_count()"
      }
    }
  }
  widget {
    timeseries_definition {
      title = "Duration percentiles by skill (ms)"
      request {
        q            = "p50:bb.skill.run.duration_ms{$pr,$skill} by {skill}"
        display_type = "line"
      }
      request {
        q            = "p90:bb.skill.run.duration_ms{$pr,$skill} by {skill}"
        display_type = "line"
      }
    }
  }
  widget {
    timeseries_definition {
      title = "Loops percentiles by skill"
      request {
        q            = "p50:bb.skill.run.loops{$pr,$skill} by {skill}"
        display_type = "line"
      }
      request {
        q            = "p90:bb.skill.run.loops{$pr,$skill} by {skill}"
        display_type = "line"
      }
    }
  }
  widget {
    log_stream_definition {
      title           = "Run timeline (raw log lines)"
      query           = "@skill:building-block-* @PR:$pr.value"
      columns         = ["@skill", "@status", "@attempt", "@elapsed_ms", "@duration_ms", "@loops", "@failing_checks", "@trace_guid"]
      message_display = "inline"
      sort {
        column = "time"
        order  = "asc"
      }
    }
  }
}

output "dashboard_url" {
  value = "https://app.${var.datadog_site}${datadog_dashboard.skill_runs.url}"
}
