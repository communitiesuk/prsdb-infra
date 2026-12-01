const fs = require('fs');
const path = require('path');
const yaml = require('js-yaml');

const root = path.join(__dirname, '../..');

describe.each(['integration', 'test', 'nft', 'production', 'environment_template'])(
    'Valkey cutover in %s',
    environment => {
        const suffix = environment === 'environment_template' ? '.template' : '';
        const dir = path.join(root, 'terraform', environment, 'ecs_task_definition');
        const main = fs.readFileSync(path.join(dir, `main.tf${suffix}`), 'utf8');
        const data = fs.readFileSync(path.join(dir, `data.tf${suffix}`), 'utf8');

        it('connects the webapp using the published cluster endpoint and ACL username', () => {
            expect(main).toMatch(/name\s*=\s*"SPRING_DATA_REDIS_CLUSTER_NODES"\s+value\s*=\s*"\$\{data\.aws_ssm_parameter\.valkey_endpoint\.value\}:\$\{data\.aws_ssm_parameter\.valkey_port\.value\}"/);
            expect(main).toMatch(/name\s*=\s*"ELASTICACHE_USERNAME"\s+value\s*=\s*data\.aws_ssm_parameter\.valkey_username\.value/);
            expect(main).toMatch(/name\s*=\s*"ELASTICACHE_PASSWORD"\s+valueFrom\s*=\s*data\.aws_secretsmanager_secret\.redis_password\.arn/);
            for (const setting of ['endpoint', 'port', 'username', 'cache_name']) {
                expect(data).toContain(`data "aws_ssm_parameter" "valkey_${setting}"`);
            }
        });

        it('queries the serverless cache metric rather than the old Redis cluster', () => {
            expect(main).toMatch(/name\s*=\s*"CLOUDWATCH_ELASTICACHE_CLUSTER_ID"\s+value\s*=\s*data\.aws_ssm_parameter\.valkey_cache_name\.value/);
            expect(main).toMatch(/name\s*=\s*"CLOUDWATCH_ELASTICACHE_METRIC"\s+value\s*=\s*"ElastiCacheProcessingUnits"/);
            expect(main).toMatch(/name\s*=\s*"CLOUDWATCH_ELASTICACHE_DIMENSION"\s+value\s*=\s*"ServerlessCacheName"/);
            expect(main).toMatch(/name\s*=\s*"CLOUDWATCH_ELASTICACHE_STATISTIC"\s+value\s*=\s*"SUM"/);
        });
    }
);

test('draft PRs skip live plans and ready PRs rerun checks', () => {
    const readWorkflow = name => yaml.load(fs.readFileSync(path.join(root, '.github/workflows', name), 'utf8'));
    const shared = readWorkflow('check-and-plan.yml');
    expect(shared.jobs.plan.if).toBe('github.event.pull_request.draft == false');
    for (const env of ['integration', 'test', 'nft', 'production']) {
        expect(readWorkflow(`check-and-plan-${env}.yml`).on.pull_request.types)
            .toEqual(expect.arrayContaining(['opened', 'synchronize', 'reopened', 'ready_for_review']));
    }
});
