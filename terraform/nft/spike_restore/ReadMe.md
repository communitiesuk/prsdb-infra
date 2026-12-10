# Isolated 15-minute NFT spike restore

This standalone state owns only the spike restore task, its task role and inline
policy, and the additive `spike-15m-restore` policy on the existing performance
orchestrator. It does not own services, schedules, queues, database resources,
the seed bucket, the normal restore task, or existing IAM policies.

The task reuses the exact guarded script and runtime configuration from
`prsdb-nft-vpc-restore-performance:3`, but requires a separate content-addressed
archive, immutable version, checksum, task family and certificate binding.
It refuses to start outside 10 December 2026: the earliest synthetic renewal
is 11 December. Any later run requires fresh dataset verification and a reviewed
guard update. Runtime preparation must generate same-run invitation tokens.

Use the approved NFT account in `eu-west-2`. After `terraform init`, run
`terraform plan -out=<private plan path>`
and inspect the saved plan before applying that exact plan. The initial plan
must contain only four additions and no changes or deletions. Do not apply a
plan that changes existing resources. `terraform output` provides the exact
task revision and dataset pin for workflow consumers.

Applying this stack does not restore data or dispatch a workflow. Only the
performance workflow owner may launch the restore after its writer shutdown,
schedule, queue and certificate checks. The task independently rechecks stopped
services, scheduled tasks and database client sessions before any database write.
Keep the normal dump and restore task pinned separately for recovery.

Superseded spike revisions are retained for failed-run evidence. Seed releases
use a new content-addressed key and exact version; existing object versions are
never replaced or deleted. Only release a replacement when no restore or
performance workflow is active.
