const fs = require("node:fs");
const os = require("node:os");
const path = require("node:path");
const { spawnSync } = require("node:child_process");
const yaml = require("js-yaml");

const root = path.resolve(__dirname, "../..");
const script = path.join(root, "scripts/check-nft-workflows.sh");
let dir;

beforeEach(() => {
  dir = fs.mkdtempSync(path.join(os.tmpdir(), "nft-workflow-check-"));
  fs.writeFileSync(path.join(dir, "curl"), `#!/bin/sh
echo "$*" >> "$CALLS"
if [ "\${FAIL_API:-0}" = 1 ]; then exit 22; fi
if [ "\${BAD_RESPONSE:-0}" = 1 ]; then echo '::error::UNTRUSTED_OUTPUT'; exit 0; fi
if [ "\${MULTIPLE_RESPONSE:-0}" = 1 ]; then echo '{"total_count":1,"workflow_runs":[{}]}{"total_count":0,"workflow_runs":[]}'; exit 0; fi
case "$*" in
  *"status=\${ACTIVE_STATUS:-in_progress}"*) if [ "\${ACTIVE:-0}" = 1 ]; then echo '{"total_count":150,"workflow_runs":[{}]}'; exit 0; fi ;;
esac
echo '{"total_count":0,"workflow_runs":[]}'
`, { mode: 0o755 });
});

afterEach(() => fs.rmSync(dir, { recursive: true, force: true }));

function run(extra = {}) {
  const calls = path.join(dir, "calls");
  const result = spawnSync("bash", [script], {
    encoding: "utf8",
    env: { ...process.env, PATH: `${dir}:${process.env.PATH}`, CALLS: calls, GH_TOKEN: "test-token", ...extra },
  });
  return { result, calls: fs.existsSync(calls) ? fs.readFileSync(calls, "utf8") : "" };
}

test("checks every active status against the public performance workflow", () => {
  const { result, calls } = run();
  expect(result.status).toBe(0);
  for (const status of ["queued", "in_progress", "waiting", "requested", "pending"]) {
    expect(calls).toContain(`status=${status}`);
  }
  expect(calls).toContain("repos/communitiesuk/prsdb-webapp/actions/workflows/run-performance-tests.yml/runs");
  expect(calls.match(/Authorization: Bearer test-token/g)).toHaveLength(5);
});

test("fails explicitly when the workflow token is missing", () => {
  const { result } = run({ GH_TOKEN: "" });
  expect(result.status).not.toBe(0);
  expect(result.stderr).toContain("GH_TOKEN is required");
});

test.each(["queued", "in_progress", "waiting", "requested", "pending"])(
  "fails closed for a performance run with status %s",
  status => expect(run({ ACTIVE: "1", ACTIVE_STATUS: status }).result.status).not.toBe(0),
);

test.each([{ FAIL_API: "1" }, { BAD_RESPONSE: "1" }, { MULTIPLE_RESPONSE: "1" }])(
  "fails closed without printing untrusted API responses",
  extra => {
    const { result } = run(extra);
    expect(result.status).not.toBe(0);
    expect(result.stderr).not.toContain("UNTRUSTED_OUTPUT");
  },
);

test.each([
  [".github/workflows/apply.yml", "apply", "Terraform apply"],
  [".github/workflows/update-task-definition.yml", "apply", "Terraform apply"],
  [".github/workflows/refresh-task-definitions.yml", "refresh-one-login-simulator", "Refresh One Login simulator service"],
  [".github/workflows/update-ecs-service.yml", "update-ecs-service", "Update ECS service"],
])("%s checks for performance runs before NFT mutation", (file, job, operation) => {
  const workflow = yaml.load(fs.readFileSync(path.join(root, file), "utf8"));
  const steps = workflow.jobs[job].steps;
  const check = steps.findIndex(step => step.name === "Check for active NFT performance tests");
  const mutation = steps.findIndex(step => step.name === operation);
  expect(check).toBeGreaterThanOrEqual(0);
  expect(check).toBeLessThan(mutation);
  const expectedCondition = file === ".github/workflows/apply.yml"
    ? "inputs.environment == 'nft'"
    : "inputs.environment == 'nft' && github.repository == 'communitiesuk/prsdb-infra'";
  expect(steps[check].if).toBe(expectedCondition);
  expect(steps[check].env.GH_TOKEN).toBe("${{ github.token }}");
});

test("shared ECS workflow only checks performance runs for infra-initiated NFT deployments", () => {
  const workflow = yaml.load(fs.readFileSync(path.join(root, ".github/workflows/update-ecs-service.yml"), "utf8"));
  const steps = workflow.jobs["update-ecs-service"].steps;
  const checkout = steps.find(step => step.uses === "actions/checkout@v4");
  const check = steps.find(step => step.name === "Check for active NFT performance tests");
  const condition = "inputs.environment == 'nft' && github.repository == 'communitiesuk/prsdb-infra'";

  expect(check.if).toBe(condition);
  expect(checkout.if).toBe(condition);
  expect(check.run).toBe("bash scripts/check-nft-workflows.sh");
});

test("NFT deployment task definition checks only run for infra-initiated deploys", () => {
  const workflow = yaml.load(fs.readFileSync(path.join(root, ".github/workflows/update-task-definition.yml"), "utf8"));
  const check = workflow.jobs.apply.steps.find(step => step.name === "Check for active NFT performance tests");

  expect(check.if).toBe("inputs.environment == 'nft' && github.repository == 'communitiesuk/prsdb-infra'");
});

test("obsolete step IDs are removed from the NFT workflow steps", () => {
  const workflows = [
    [".github/workflows/apply.yml", "apply", "Terraform apply"],
    [".github/workflows/update-task-definition.yml", "apply", "Terraform apply"],
    [".github/workflows/refresh-task-definitions.yml", "refresh-one-login-simulator", "Refresh One Login simulator service"],
  ];

  for (const [file, job, name] of workflows) {
    const workflow = yaml.load(fs.readFileSync(path.join(root, file), "utf8"));
    const step = workflow.jobs[job].steps.find(candidate => candidate.name === name);
    expect(step.id).toBeUndefined();
  }
});

test("NFT deploy remains active until both ECS services are stable", () => {
  const workflow = yaml.load(fs.readFileSync(path.join(root, ".github/workflows/update-ecs-service.yml"), "utf8"));
  const steps = workflow.jobs["update-ecs-service"].steps;
  const asyncUpdate = steps.findIndex(step => step.name === "Update async worker ECS service");
  const wait = steps.findIndex(step => step.name === "Wait for NFT ECS services");
  expect(wait).toBeGreaterThan(asyncUpdate);
  expect(steps[wait].if).toContain("inputs.environment == 'nft'");
  expect(steps[wait].run).toMatch(/aws ecs wait services-stable/);
  expect(steps[wait].run).toContain("nft-app nft-async-worker");
});
