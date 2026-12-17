const fs = require('fs');
const path = require('path');
const {spawnSync} = require('child_process');

const guardTemplate = fs.readFileSync(path.join(__dirname,
    '../../terraform/nft/spike_restore/spike_identity.sh.tftpl'), 'utf8');
const spikeTerraform = fs.readFileSync(path.join(__dirname,
    '../../terraform/nft/spike_restore/main.tf'), 'utf8');

function terraformValue(source, pattern, description) {
    const match = source.match(pattern);
    if (!match) throw new Error(`Could not read ${description} from spike restore Terraform`);
    return match[1];
}

const taskFamily = terraformValue(spikeTerraform, /^\s*family\s*=\s*"([^"]+)"/m, 'task family');
const normalTaskFamily = terraformValue(spikeTerraform,
    /data "aws_ecs_task_definition" "normal_restore" \{\s*task_definition\s*=\s*"([^"]+)"/,
    'normal task family');
const dumpSha256 = terraformValue(spikeTerraform, /spike_dump_sha256\s*=\s*"([^"]+)"/, 'spike dump SHA-256');
const spikeDumpBlock = terraformValue(spikeTerraform, /spike_dump\s*=\s*\{([\s\S]*?)\n  \}/, 'spike dump block');
const dumpKeyTemplate = terraformValue(spikeDumpBlock, /key\s*=\s*"([^"]+)"/, 'spike dump key');
const dumpVersion = terraformValue(spikeDumpBlock, /version\s*=\s*"([^"]+)"/, 'spike dump version');
const dumpBytes = terraformValue(spikeDumpBlock, /bytes\s*=\s*"([^"]+)"/, 'spike dump size');
const normalDumpBucket = terraformValue(spikeTerraform,
    /local\.normal_environment\.NFT_DUMP_BUCKET\s*==\s*"([^"]+)"/, 'normal dump bucket');
const normalCertificateKey = terraformValue(spikeTerraform,
    /local\.normal_environment\.NFT_CERTIFICATE_KEY\s*==\s*"([^"]+)"/, 'normal certificate key');
const normalCertificateVersion = terraformValue(spikeTerraform,
    /local\.normal_environment\.NFT_CERTIFICATE_VERSION\s*==\s*"([^"]+)"/, 'normal certificate version');
const contract = {
    task_family: taskFamily,
    dump: {
        bucket: normalDumpBucket,
        key: dumpKeyTemplate.replace('${local.spike_dump_sha256}', dumpSha256),
        version: dumpVersion,
        bytes: dumpBytes,
        sha256: dumpSha256,
    },
    certificate: {
        key: normalCertificateKey,
        version: normalCertificateVersion,
        dump_version: dumpVersion,
        dump_bytes: dumpBytes,
        dump_sha256: dumpSha256,
    },
};

const guard = guardTemplate
    .replace(/\$\{contract\.([a-z0-9_]+)\.([a-z0-9_]+)\}/g, (_, group, field) => contract[group][field])
    .replace(/\$\{contract\.([a-z0-9_]+)\}/g, (_, field) => contract[field]);

const environment = {
    NFT_DUMP_BUCKET: contract.dump.bucket,
    NFT_DUMP_KEY: contract.dump.key,
    NFT_DUMP_VERSION: contract.dump.version,
    NFT_DUMP_BYTES: contract.dump.bytes,
    NFT_DUMP_SHA256: contract.dump.sha256,
    NFT_RESTORE_TASK_FAMILY: contract.task_family,
    NFT_CERTIFICATE_KEY: contract.certificate.key,
    NFT_CERTIFICATE_VERSION: contract.certificate.version,
    NFT_CERTIFICATE_DUMP_VERSION: contract.certificate.dump_version,
    NFT_CERTIFICATE_DUMP_BYTES: contract.certificate.dump_bytes,
    NFT_CERTIFICATE_DUMP_SHA256: contract.certificate.dump_sha256,
};

function guardStatus(overrides = {}) {
    const result = spawnSync('bash', ['-c', `set -eu
fail() { exit 1; }
${guard}`], {
        env: {...process.env, ...environment, ...overrides},
        encoding: 'utf8',
    });
    if (result.error) throw result.error;
    expect(result.stderr).toBe('');
    return result.status;
}

describe('isolated 15-minute spike restore identity', () => {
    it('uses the normal restore task family without pinning a revision', () => {
        expect(normalTaskFamily).toBe('prsdb-nft-vpc-restore-performance');
        expect(spikeTerraform).not.toMatch(/normal_environment\.NFT_DUMP_VERSION\s*==/);
    });

    it('accepts the pinned identity tuple', () => {
        expect(guardStatus()).toBe(0);
    });

    it.each(Object.keys(environment))(
        'refuses a changed %s without running AWS or database commands', key => {
            expect(guardStatus({[key]: 'not-the-approved-value'})).toBe(1);
        }
    );

    it('rejects a certificate tuple that differs from the dump pin', () => {
        expect(guardStatus({NFT_CERTIFICATE_DUMP_VERSION: 'another-version'})).toBe(1);
        expect(guardStatus({NFT_CERTIFICATE_DUMP_BYTES: '1640429631'})).toBe(1);
        expect(guardStatus({NFT_CERTIFICATE_DUMP_SHA256: 'not-the-dump-hash'})).toBe(1);
    });

    it('refuses the normal dump key', () => {
        expect(guardStatus({NFT_DUMP_KEY: 'seed-data.dump'})).toBe(1);
    });
});
