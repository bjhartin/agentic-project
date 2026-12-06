# Changelog

## 0.3.0
- bb-log.sh enforces one start/finish per trace (duplicate or unknown finish rejected); `user` comes from `BB_USER` (human) instead of the container user. Found by running building-block-openapi-contract eval 1.


## 0.2.0
- Enforce `building-block-` name prefix, create/modify/delete invocation, and mandatory Datadog start/finish logging with a per-run `trace_guid` (`scripts/bb-log.sh`).

## 0.1.0
- Initial standards and procedure.
