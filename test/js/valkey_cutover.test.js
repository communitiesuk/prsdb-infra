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
        const webappOnly = main.split('webapp_only_environment_variables = [')[1]
            .split('scheduled_tasks_only_environment_variables = [')[0];
        const otherTasks = main.split('scheduled_tasks_only_environment_variables = [')[1];

        it('connects the webapp using the published cluster endpoint and ACL username', () => {
            expect(webappOnly).toMatch(/name\s*=\s*"ELASTICACHE_CLUSTER_NODES"\s+value\s*=\s*"\$\{data\.aws_ssm_parameter\.valkey_endpoint\.value\}:\$\{data\.aws_ssm_parameter\.valkey_port\.value\}"/);
            expect(webappOnly).toMatch(/name\s*=\s*"SPRING_PROFILES_ACTIVE"\s+value\s*=\s*"default, \$\{local\.environment_name\}, redis-cluster"/);
            expect(otherTasks).not.toContain('redis-cluster');
            expect(otherTasks).not.toContain('ELASTICACHE_CLUSTER_NODES');
            expect(main).not.toContain('SPRING_DATA_REDIS_CLUSTER_NODES');
            expect(main).toMatch(/name\s*=\s*"ELASTICACHE_USERNAME"\s+value\s*=\s*data\.aws_ssm_parameter\.valkey_username\.value/);
            expect(main).toMatch(/name\s*=\s*"ELASTICACHE_PASSWORD"\s+valueFrom\s*=\s*data\.aws_secretsmanager_secret\.redis_password\.arn/);
            for (const setting of ['endpoint', 'port', 'username', 'cache_name']) {
                expect(data).toContain(`data "aws_ssm_parameter" "valkey_${setting}"`);
            }
        });

        it('queries the serverless cache metric rather than the old Redis cluster', () => {
            expect(main).toMatch(/name\s*=\s*"CLOUDWATCH_ELASTICACHE_CLUSTER_ID"\s+value\s*=\s*data\.aws_ssm_parameter\.valkey_cache_name\.value/);
            expect(main).toMatch(/name\s*=\s*"CLOUDWATCH_ELASTICACHE_METRIC"\s+value\s*=\s*"ElastiCacheProcessingUnits"/);
            expect(main).toMatch(/name\s*=\s*"CLOUDWATCH_ELASTICACHE_DIMENSION"\s+value\s*=\s*"clusterId"/);
            expect(main).toMatch(/name\s*=\s*"CLOUDWATCH_ELASTICACHE_STATISTIC"\s+value\s*=\s*"SUM"/);
        });
    }
);

test('draft PRs run plans without a duplicate ready-for-review trigger', () => {
    const readWorkflow = name => yaml.load(fs.readFileSync(path.join(root, '.github/workflows', name), 'utf8'));
    const shared = readWorkflow('check-and-plan.yml');
    expect(shared.jobs.plan.if).toBeUndefined();
    for (const env of ['integration', 'test', 'nft', 'production']) {
        expect(readWorkflow(`check-and-plan-${env}.yml`).on.pull_request.types)
            .toEqual(['opened', 'synchronize', 'reopened']);
    }
});
