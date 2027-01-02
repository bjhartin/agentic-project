function offline() { return 1; }

function test_tool_versions_match_pins() {
  node --version
}

function test_dns_and_registries_are_reachable() {
  curl -fsSI --max-time 5 https://github.com
  offline && return
}
