# Isolated 15-minute NFT spike restore

This standalone state owns only the spike restore task, its task role and inline
policy, and the additive `spike-15m-restore` policy on the existing performance
orchestrator. It does not own services, schedules, queues, database resources,
the seed bucket, the normal restore task, or existing IAM policies.

The task reuses the guarded script and runtime configuration from the latest
ACTIVE deployed `prsdb-nft-vpc-restore-performance` task family revision, subject
to the existing seed, certificate, Postgres and script compatibility preconditions.
It requires a separate content-addressed archive, immutable version, checksum,
task family and certificate binding.
The release contract is derived from the normal task's certificate identity and
the pinned spike archive identity. The contract has no date-based validity
window: reuse is not blocked by an arbitrary expiry date. The guard still
requires exact dump, certificate and task-family identities. Verify the pinned
archive and certificate remain suitable for the intended run; runtime
preparation must generate same-run invitation tokens.

Use the approved NFT account in `eu-west-2`. After `terraform init`, run
`terraform plan -out=<private plan path>`
and inspect the saved plan before applying that exact plan. The initial plan
must contain only four additions and no changes or deletions. Do not apply a
plan that changes existing resources. `terraform output` provides the exact
task revision and dataset pin for workflow consumers.

`terraform output -json spike_restore_contract` exposes the exact task revision
and complete dump and certificate identity tuple for read-only webapp
preflight. The consumer must match the exact task revision against its approved
allowlist and verify every tuple field and certificate-to-dump binding before
writer shutdown. The existing `task_definition_arn` and `dump_pin` outputs
remain available.

Applying this stack does not restore data or dispatch a workflow. Only the
performance workflow owner may launch the restore after its preflight and
schedule, queue and certificate checks. The task independently rechecks stopped
services, scheduled tasks and database client sessions before any database write.
Keep the normal dump and restore task pinned separately for recovery.

Superseded spike revisions are retained for failed-run evidence. Seed releases
use a new content-addressed key and exact version; existing object versions are
never replaced or deleted. Only release a replacement when no restore or
performance workflow is active.
