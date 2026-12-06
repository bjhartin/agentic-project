variable "datadog_site" {
  description = "Datadog site, e.g. datadoghq.com, us5.datadoghq.com, datadoghq.eu"
  type        = string
  default     = "datadoghq.com"
}

variable "env" {
  description = "Environment tag applied to all resources"
  type        = string
  default     = "dev"
}
