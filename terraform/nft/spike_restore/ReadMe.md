# Isolated 15-minute NFT spike restore

This standalone state owns only the spike restore task, its task role and inline
policy, and the additive `spike-15m-restore` policy on the existing performance
orchestrator. It does not own services, schedules, queues, database resources,
the seed bucket, the normal restore task, or existing IAM policies.

The task reuses the guarded script and runtime configuration from the latest
ACTIVE deployed `prsdb-nft-vpc-restore-performance` task family revision, subject
to the existing seed, certificate, Postgres and script compatibility preconditions.
It requires a separate content-addressed archive, immutable version, checksum,
task family and versioned certificate identity.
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
and dump and certificate tuple for read-only webapp preflight. The consumer
matches the task revision and checks tuple fields, including equality between
the dump identity and `certificate.dump_*`, and confirms the explicit
certificate object version exists before writer shutdown. This equality is an
assertion, not independent evidence that the certificate was used to create
this archive: the available address-correction manifest records the archive
identity and correction but contains no certificate identity. Do not treat the
contract as proof of certificate-to-dump provenance. Its existing schema is
preserved for the webapp consumer. The `task_definition_arn` and `dump_pin`
outputs remain available.

For an offline mocked Terraform plan that checks the generated task guard and
contract, run `node test/terraform/spike_restore_test.cjs` from the repository
root after initializing this Terraform root with `terraform init -backend=false`.

Applying this stack does not restore data or dispatch a workflow. Only the
performance workflow owner may launch the restore after its preflight and
schedule, queue and certificate checks. The task independently rechecks stopped
services, scheduled tasks and database client sessions before any database write.
Keep the normal dump and restore task pinned separately for recovery.

Superseded spike revisions are retained for failed-run evidence. Seed releases
use a new content-addressed key and exact version; existing object versions are
never replaced or deleted. Only release a replacement when no restore or
performance workflow is active.
