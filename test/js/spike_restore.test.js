const fs = require('fs');
const path = require('path');
const {spawnSync} = require('child_process');

const contract = {
    task_family: 'prsdb-nft-vpc-restore-spike-15m',
    dump: {
        bucket: 'prsdb-seed-data-nft',
        key: 'spike-seeds/pdjb-554/68c3b3e557183b82f2b1cb62fb138f1237eb385ee2b183036ec627c8a6d859af/seed-data.dump',
        version: 'zv2WNRUtLyGKfdMKVPj97DbkEOV91zfo', // pragma: allowlist secret
        bytes: '1640429632',
        sha256: '68c3b3e557183b82f2b1cb62fb138f1237eb385ee2b183036ec627c8a6d859af', // pragma: allowlist secret
    },
    certificate: {
        key: 'seeding/certificate_template.png',
        version: 'Slbxit8aPt6zL27XiKXCsUQGWx.vRNnO',
        dump_version: 'zv2WNRUtLyGKfdMKVPj97DbkEOV91zfo', // pragma: allowlist secret
        dump_bytes: '1640429632',
        dump_sha256: '68c3b3e557183b82f2b1cb62fb138f1237eb385ee2b183036ec627c8a6d859af', // pragma: allowlist secret
    },
};

const guardTemplate = fs.readFileSync(path.join(__dirname,
    '../../terraform/nft/spike_restore/spike_identity.sh.tftpl'), 'utf8');
const spikeTerraform = fs.readFileSync(path.join(__dirname,
    '../../terraform/nft/spike_restore/main.tf'), 'utf8');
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
    TEST_NOW: '2026-12-16T08:00:00Z',
};

function guardStatus(overrides = {}) {
    const result = spawnSync('bash', ['-c', `set -eu
fail() { exit 1; }
date() { printf '%s\\n' "$TEST_NOW"; }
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
        const taskDefinition = spikeTerraform.match(
            /data "aws_ecs_task_definition" "normal_restore" \{\s*task_definition\s*=\s*"([^"]+)"/
        );
        expect(taskDefinition?.[1]).toBe('prsdb-nft-vpc-restore-performance');
    });

    it('accepts the pinned identities regardless of the current date', () => {
        expect(guardStatus({TEST_NOW: '2026-12-09T23:59:59Z'})).toBe(0);
        expect(guardStatus({TEST_NOW: '2026-12-16T08:00:00Z'})).toBe(0);
    });

    it.each(Object.keys(environment).filter(key => key !== 'TEST_NOW'))(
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
