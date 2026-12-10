const fs = require('fs');
const path = require('path');
const {spawnSync} = require('child_process');

const guard = fs.readFileSync(path.join(__dirname,
    '../../terraform/nft/spike_restore/spike_identity.sh.tftpl'), 'utf8')
    .replace('${dump_version}', 'verified-version');
const sha256 = '37b60e306bccde27351d4c99212d96b055be8464b9f51a36b5be790bdf4e3981'; // pragma: allowlist secret
const environment = {
    NFT_DUMP_KEY: `spike-seeds/pdjb-554/${sha256}/seed-data.dump`,
    NFT_DUMP_VERSION: 'verified-version',
    NFT_DUMP_BYTES: '1640422975',
    NFT_DUMP_SHA256: sha256,
    NFT_RESTORE_TASK_FAMILY: 'prsdb-nft-vpc-restore-spike-15m',
    NFT_CERTIFICATE_KEY: 'seeding/certificate_template.png',
    NFT_CERTIFICATE_VERSION: 'Slbxit8aPt6zL27XiKXCsUQGWx.vRNnO',
    NFT_CERTIFICATE_DUMP_VERSION: 'verified-version',
    NFT_CERTIFICATE_DUMP_BYTES: '1640422975',
    NFT_CERTIFICATE_DUMP_SHA256: sha256,
    TEST_DATE: '2026-12-10',
};

function guardStatus(overrides = {}) {
    const result = spawnSync('bash', ['-c', `set -eu
fail() { exit 1; }
date() { printf '%s\\n' "$TEST_DATE"; }
${guard}`], {
        env: {...process.env, ...environment, ...overrides},
        encoding: 'utf8',
    });
    if (result.error) throw result.error;
    expect(result.stderr).toBe('');
    return result.status;
}

describe('isolated 15-minute spike restore identity', () => {
    it('accepts only the verified spike tuple on its current date', () => {
        expect(guardStatus()).toBe(0);
    });

    it.each(Object.keys(environment).filter(key => key !== 'TEST_DATE'))(
        'refuses a changed %s without running AWS or database commands', key => {
            expect(guardStatus({[key]: 'not-the-approved-value'})).toBe(1);
        }
    );

    it('refuses the normal dump key', () => {
        expect(guardStatus({NFT_DUMP_KEY: 'seed-data.dump'})).toBe(1);
    });

    it.each(['2026-12-09', '2026-12-11', '2027-01-01'])(
        'refuses an unverified or stale date %s', date => {
            expect(guardStatus({TEST_DATE: date})).toBe(1);
        }
    );
});
