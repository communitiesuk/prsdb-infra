const fs = require('fs');
const path = require('path');
const {spawnSync} = require('child_process');

const root = path.resolve(__dirname, '../..');
const terraformDirectory = path.join(root, 'terraform/nft/spike_restore');
const restoreScript = fs.readFileSync(path.join(root,
    'terraform/nft/ecs_task_definition/nft_seed/performance_test_restore.sh'), 'utf8');

const normalContainer = [{
    name: 'nft-vpc-restore',
    image: 'example',
    command: [restoreScript],
    environment: [
        {name: 'NFT_DUMP_BUCKET', value: 'prsdb-seed-data-nft'},
        {name: 'NFT_DUMP_KEY', value: 'seed-data.dump'},
        {name: 'NFT_DUMP_VERSION', value: 'changed-normal-version'},
        {name: 'NFT_CERTIFICATE_KEY', value: 'seeding/certificate_template.png'},
        {name: 'NFT_CERTIFICATE_VERSION', value: 'Slbxit8aPt6zL27XiKXCsUQGWx.vRNnO'},
        {name: 'POSTGRES_MAJOR_VERSION', value: '16'},
    ],
}];

// HCL quoted strings interpret template sequences even when their JSON escaping is valid.
const hclLiteral = JSON.stringify(JSON.stringify(normalContainer))
    .replace(/\$\{/g, () => '$${')
    .replace(/%\{/g, () => '%%{');

const testFile = `
mock_provider "aws" {
  mock_data "aws_iam_policy_document" {
    defaults = { json = "{}" }
  }
}

override_data {
  target = data.aws_ecs_task_definition.normal_restore
  values = {
    cpu = "1024"
    memory = "2048"
    execution_role_arn = "arn:aws:iam::448120078528:role/example"
    container_definitions = ${hclLiteral}
  }
}

run "generated_guard_matches_task_identity" {
  command = plan

  assert {
    condition = data.aws_ecs_task_definition.normal_restore.task_definition == "prsdb-nft-vpc-restore-performance"
    error_message = "Normal task lookup must use the family without a pinned revision."
  }

  assert {
    condition = alltrue([
      for name in [
        "NFT_DUMP_BUCKET", "NFT_DUMP_KEY", "NFT_DUMP_VERSION", "NFT_DUMP_BYTES",
        "NFT_DUMP_SHA256", "NFT_CERTIFICATE_KEY", "NFT_CERTIFICATE_VERSION",
        "NFT_CERTIFICATE_DUMP_VERSION", "NFT_CERTIFICATE_DUMP_BYTES",
        "NFT_CERTIFICATE_DUMP_SHA256", "NFT_RESTORE_TASK_FAMILY"
      ] :
      try(strcontains(
        jsondecode(aws_ecs_task_definition.spike_restore.container_definitions)[0].command[0],
        format("test \\"$%s\\" = \\"%s\\" || fail", name, {
          for entry in jsondecode(aws_ecs_task_definition.spike_restore.container_definitions)[0].environment :
          entry.name => entry.value
        }[name])
      ), false)
    ])
    error_message = "The generated guard must check every spike identity environment value."
  }

  assert {
    condition = (
      output.spike_restore_contract.dump.version == "zv2WNRUtLyGKfdMKVPj97DbkEOV91zfo" && # pragma: allowlist secret
      output.spike_restore_contract.dump.sha256 == "68c3b3e557183b82f2b1cb62fb138f1237eb385ee2b183036ec627c8a6d859af" && # pragma: allowlist secret
      output.spike_restore_contract.dump.bytes == "1640429632" &&
      output.spike_restore_contract.dump.key == "spike-seeds/pdjb-554/68c3b3e557183b82f2b1cb62fb138f1237eb385ee2b183036ec627c8a6d859af/seed-data.dump"
    )
    error_message = "The planned spike contract must retain the approved immutable dump identity."
  }

  assert {
    condition = alltrue([
      for name, value in {
        NFT_DUMP_BUCKET = output.spike_restore_contract.dump.bucket
        NFT_DUMP_KEY = output.spike_restore_contract.dump.key
        NFT_DUMP_VERSION = output.spike_restore_contract.dump.version
        NFT_DUMP_BYTES = output.spike_restore_contract.dump.bytes
        NFT_DUMP_SHA256 = output.spike_restore_contract.dump.sha256
        NFT_CERTIFICATE_KEY = output.spike_restore_contract.certificate.key
        NFT_CERTIFICATE_VERSION = output.spike_restore_contract.certificate.version
        NFT_CERTIFICATE_DUMP_VERSION = output.spike_restore_contract.certificate.dump_version
        NFT_CERTIFICATE_DUMP_BYTES = output.spike_restore_contract.certificate.dump_bytes
        NFT_CERTIFICATE_DUMP_SHA256 = output.spike_restore_contract.certificate.dump_sha256
      } : try({
        for entry in jsondecode(aws_ecs_task_definition.spike_restore.container_definitions)[0].environment :
        entry.name => entry.value
      }[name] == value, false)
    ])
    error_message = "The task environment must match the published spike contract."
  }
}
`;

const testDirectory = fs.mkdtempSync(path.join(terraformDirectory, '.spike-terraform-test-'));
try {
    fs.writeFileSync(path.join(testDirectory, 'spike_restore.tftest.hcl'), testFile);
    const result = spawnSync('terraform', [
        `-chdir=${terraformDirectory}`, 'test', `-test-directory=${path.basename(testDirectory)}`, '-no-color',
    ], {stdio: 'inherit'});
    if (result.error) throw result.error;
    if (result.status !== 0) process.exitCode = result.status ?? 1;
} finally {
    fs.rmSync(testDirectory, {recursive: true, force: true});
}
