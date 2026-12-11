# PRSDB - Infrastructure

This repository contains the Terraform configuration for the infrastructure of the Private Rented Sector Database (PRSDB) service. The main respository for the service, which includes Architecture Decision Records for this infrastructure can be found at https://github.com/communitiesuk/prsdb-webapp

## Connecting to AWS

---
#### *WARNING*: Logging into the production environment either via the AWS start page or via the AWS CLI will trigger a critical alarm, which pages the on-call developer. Post in the Production Alarms chat before logging in.

---

Install the latest AWS vault by following [these instructions](https://github.com/99designs/aws-vault). (N.B. there is no windows AMD64 version, so you need to use 386 in that case).
You will need to rename the .exe file to "aws-vault.exe" and add it to your PATH.

Install AWS CLI by following [these instructions](https://docs.aws.amazon.com/cli/latest/userguide/getting-started-install.html).

Install the Session Manager plugin for AWS CLI by following [these instructions](https://docs.aws.amazon.com/systems-manager/latest/userguide/session-manager-working-with-install-plugin.html)
You may need to add the "session-manager-plugin.exe" file to your PATH.

### Using SSO
Before setting up access via SSO, delete any existing mhclg elements from your `~/.aws/config` file (or delete the whole file if you're only using it for this project) to prevent any potential aws-vault authentication issues.

Run `aws configure sso` and follow the prompts:

```shell
SSO session name (Recommended): mhclg-sso
SSO start URL [None]: https://d-9c67685a87.awsapps.com/start
SSO region [None]: eu-west-2
SSO registration scopes: sso:account:access
```

The AWS CLI will provide you with a code in your terminal and open a browser window. (If you're asked to) log in using your Super User MHCLG account then confirm the code in the browser matches. On the subsequent page
you should click 'Allow access' then return to the terminal.

Note: To prevent authentication errors, use a browser that is not already logged into AWS via SSO (e.g. use a different profile in Microsoft Edge).

The terminal should now display the list of AWS accounts you have access to. Select the integration account. As only the developer role is available, you should then be prompted to provide the following information:

```shell
CLI default client [None]: eu-west-2
CLI default output format: can be left blank - press enter
CLI profile name [name_of_role-account_id]: mhclg-int
```

In your terminal, navigate to the integration directory and run `aws-vault exec mhclg-int -- <your preferred shell>`.
This will start a sub-shell with the access key credentials available and the role of that profile. Use `exit` to return to your previous shell when you are done.
If you want to work on a different environment, repeat this process with a different AWS account and profile name.

When using SSO, you must specify the profile name in the command. For example, `aws s3 ls --profile <your profile>`. 
You can end your session with `aws sso logout` and log back in with `aws sso login --profile <your profile>`.

### Using MFA
Use the shell script "setup/create_profiles.sh" (or "setup/create_profiles.ps1" if using Windows Powershell) to add a `.aws/config` file to your home directory, with your mfa identifier value added.
You can find this in the aws console under the top right drop down menu -> `Security credentials`.
Note you may need to switch out of any roles you are switched into to see the `Security credentials` option
Your mfa identifier look like `arn:aws:iam::123456789012:mfa/yourname`.

You should not override the destination file.

```shell
setup/create_profiles.sh "Your mfa_serial value" ["Override destination file"]
```
(Powershell)
```shell
setup/create_profiles.ps1 "Your mfa_serial value" ["Override destination file"]
```
(If you get a "Could not find a part of the path..." error when the script runs, you may need to create the .aws folder in your home directory first)

Create an access key in the AWS portal on the Security credentials page (just below where you found you `mfa_serial`). In your terminal, run `aws-vault add mhclg` and provide your access key details.

You should now be able to start an `aws-vault exec` session using the instructions from the section above.

### Using the read-only investigator role
Each environment has a `<environment name>-read-only-investigator` role for investigating issues.
It can read resource metadata, CloudWatch logs and metrics, Performance Insights, and dead letter queue messages.
It cannot make changes, read secret or SecureString parameter values, download S3 objects, receive messages from other queues, or open sessions to the bastion, database or Redis.

The role is assumed from the SSO developer role. Add a profile for each environment to your `~/.aws/config` (see `setup/profile-template`), for example:

```shell
[profile mhclg-int-investigator]
source_profile = mhclg-int
role_arn = arn:aws:iam::<int account id>:role/integration-read-only-investigator
region = eu-west-2
```

Then run `aws-vault exec mhclg-int-investigator -- <your preferred shell>`. Sessions last at most one hour because the role is assumed from another role.

Receiving a dead letter queue message hides it for the queue's visibility timeout, so pass `--visibility-timeout 0` to `aws sqs receive-message`.

## Setting up secret detection

This repository uses a pre-commit hook to detect secrets before they are committed. To set this up, first make sure that Python 3 is installed on your machine.

Then install pre-commit by executing either the powershell or bash script in the `scripts` folder:
- `./scripts/install-detect-secrets.ps1` in powershell, or
- `./scripts/install-detect-secrets.sh` in bash

### Troubleshooting `detect-secrets` installation issues

If you run into issues such as the one shown below, you can try the following:

- check if the python scripts folder is in your PATH variable - if not add it and restart
- if you installed Python a different way, try installing it directly from [python.org](https://www.python.org/downloads/)
- try running the `install-detect-secrets` script as an administrator

![detect-secrets-error.png](readMeAssets/detect-secrets-error.png)

## Setting up terraform

Install the appropriate version of Terraform by following [these instructions](https://developer.hashicorp.com/terraform/tutorials/aws-get-started/install-cli). We are currently using 1.9.x, so make sure you select that version. 
If using the "Manual installation" method, you can select the correct version from the dropdown at the top of the installation page.

Start an `aws-vault exec` session for the profile corresponding to the environment you want to connect to, 
then navigate to the environment's directory and run `terraform init` to create a local terraform state linking to the shared environment state.

You are now ready to start running terraform commands on the chosen environment.

## Setting up for terraform plan / terraform apply

For setting up environments to be able to run a terraform plan, you'll need to download the Development tfvars file from Keeper.

Place this in your relevant pre-production terraform folder. We do not apply terraform directly on Prod.

### NFT infrastructure and performance tests

NFT infrastructure workflows check for active performance-test workflows, and
performance tests check for active NFT apply and deploy workflows. These checks
are not atomic: concurrent starts can still overlap. Local applies and direct
AWS changes are not covered, so coordinate them with the test and deployment
owners before making changes.

The infrastructure checks use the workflow's `GITHUB_TOKEN` to read public
workflow status, avoiding anonymous API rate limits. They fail closed if the
token is unavailable, the API is unavailable, or the response is invalid.

After an unsuccessful or interrupted performance run, inspect its private
recovery checkpoints and verify the database, services and maintenance
schedules before any NFT operation. The workflow checks do not prevent a new
operation after a failed run ends. See the webapp performance-test recovery
instructions; do not remove Terraform state locks as part of this procedure.

Terraform configures production and NFT RDS with 100 GiB gp3 and a 500 GiB
autoscaling ceiling.
Storage cannot be reduced in place. The free-space alarm fires when less than
5 GiB has been free for 5 minutes, which means storage autoscaling isn't keeping
up; an RDS event warns when the ceiling is approached.

The critical database connections alarm fires when connections exceed 80% of
`database_estimated_max_connections` for 5 minutes. This is set in each
environment's `main.tf` to the database's measured default `max_connections`,
and is only used for alarm thresholds; it doesn't change the database's
`max_connections`. When changing the instance class, update it by running
`SHOW max_connections` on the database (see [Connecting to the database](#connecting-to-the-database)).

## Accessing deployed infrastructure

### Connecting to the database
The database is an RDS instance running on isolated subnets. This means there is no way to directly connect to it. 
Instead, we use one bastion EC2 instance per availability zone acting as an 
[SSM agent](https://docs.aws.amazon.com/systems-manager/latest/userguide/session-manager.html). 
The instructions here assume that all infrastructure is deployed in the region eu-west-2 (London). 
If the infrastructure is in a different region, use that instead in each link and command.

The easiest way to connect to the database is using the script in the scripts folder:

From the project root you can run:
- `./scripts/ssm_db_connect.ps1 <environment name>` in powershell, or
- `./scripts/ssm_db_connect.sh <environment name>` in bash

Where environment name must all be lower case, e.g. `integration`, `test`, or `prod`.
This will start the port forwarding session, and copy the database password to your clipboard. You can then open the database locally as set out in the section below.

If you wish to connect manually instead, once you have followed the set up above you will need:
* The id of bastion you intend to use - [london ec2 instances](https://eu-west-2.console.aws.amazon.com/ec2/home#Instances)
* The endpoint of the database - [london databases](https://eu-west-2.console.aws.amazon.com/rds#databases:)
* The password for the database is stored in secrets - [london secrets](https://eu-west-2.console.aws.amazon.com/secretsmanager/listsecrets)

First, start an `aws-vault exec` session for the profile corresponding to the environment you want to connect to,
then run this command:

```shell
aws ssm start-session --region eu-west-2 --target <bastion id> --document-name AWS-StartPortForwardingSessionToRemoteHost --parameters host="<database endpoint>",portNumber="5432",localPortNumber="5432"
```

Where bastion id can instead be (to avoid the need to look it up manually):

`"$(aws ec2 describe-instances --region eu-west-2 --filters "Name=tag:Name,Values=integration-bastion-1" "Name=instance-state-name,Values=running" --query 'Reservations[0].Instances[0].InstanceId' --output text)"`

You should see something similar to:
```shell 
Starting session with SessionId: 12a3456bcdefghi789
Port 5432 opened for sessionId 12a3456bcdefghi789.
Waiting for connections...
```

### Opening the database locally

Leave the above terminal open and running, and then you should be able to connect to the database from your machine using 
this connection string:
```
postgresql://postgres:<password>@localhost:5432/prsdb
```
If you are using DataGrip or Intellij's database tab and get a "Connection failed" error, instead of typing in the connection string try allowing it to write its own connection string using the settings:
- Host: localhost
- Port: 5432
- Authentication: User and Password
- User: postgres
- Password: <password>
- Database: prsdb

When you start a connection, you will see a confirmation in the terminal window:
```shell
Connection accepted for session [12a3456bcdefghi789]
```

## Updating existing infrastructure
After modifying the terraform files, you can run `terraform fmt --recursive` from the root of the repository to format all the files.

Run `terraform plan` to see what changes will be made, and if everything looks correct put up a PR for the changes.

The terraform will applied when your PR is merged.

If there are problems, it may be necessary to make updates manually from the terminal using `terrform apply`, but we should aim to apply terraform via the git pipeline where possible.

In production, `IP_RESTRICTIONS_ON` controls the global CloudFront IP restriction. When it is disabled, all hostnames except the public landlord hostname remain restricted to the same IPv4 allowlist. Detectify scanner IPs are allowed by an earlier WAF rule.

Sentry's uptime monitoring IPs are included in the global IP allowlist in Integration, Test and Production (but not in the Production council allowlist), so Sentry uptime checks are not blocked. Sentry may change these IPs without notice: if uptime monitors start failing with blocked requests, compare the lists against https://sentry.io/api/0/uptime-ips/.

### Alarms and Rootly

Each environment has a critical and a non-critical alarm topic, emailing the addresses in the `CRITICAL_ALARMS_EMAIL` and `NON_CRITICAL_ALARMS_EMAIL` environment secrets, and a scheduled tasks alarm topic, which emails the non-critical address. Environments that set `create_us_east_1_critical_alarm_topic` also have a critical alarm topic in us-east-1, emailing the same address, for alarms on metrics only published there. Only put alarms on the critical topic if on-call can act on them out of hours.

In production, the critical topics also send to a Rootly AWS CloudWatch alert source over HTTPS. Its webhook URL is the `ROOTLY_WEBHOOK_URL` production environment secret. Rootly opens an alert when an alarm goes into ALARM, and resolves it when the alarm goes back to OK, so every alarm needs `ok_actions` set to the same topic as its `alarm_actions`. The non-critical and scheduled tasks topics only send email.

The production backup account has its own critical and non-critical topics, which can send to the same addresses and Rootly alert source (see [Alarms](#alarms)).

The following are set up by hand in Rootly, by an On-Call Admin:

- The alert source's default urgency is High, which pages out of hours.
- The alert source's description template is `{{ alert.data.Message.AlarmDescription }}`.
- Alert grouping puts the external health check, no healthy hosts and 5xx alerts into one incident, as they usually have the same cause.

### Webapp service scaling

Production and NFT webapp services use CPU target tracking. NFT's minimum, maximum and CPU target are configurable with `webapp_scaling_min_capacity`, `webapp_scaling_max_capacity` and `webapp_scaling_cpu_target`. Production's maximum of 15 is provisional: rerun the performance load test and review the result before applying to Production.

The shared webapp service ignores changes to `desired_count` in all environments, including Integration and Test, so Terraform does not reconcile their webapp desired counts. Terraform continues to manage the async worker's desired count.

Production has paired one-time Europe/London actions around the dates in `regional_deadlines`, which defaults to the 2027 regional registration deadlines. These raise the minimum to 6 at 07:00 two days before each deadline and restore it to 2 at 01:00 two days after. Terraform deliberately ignores changes to the Production minimum so an apply during a deadline window does not undo the schedule; change the minimum explicitly if an operational correction is required. The running-below-minimum alarm uses the configured baseline minimum of 2, not the temporarily raised minimum during these windows.

The shared ECS task module sets the container stop timeout for webapp and worker tasks. The `ecs_task_definition` directories are separate Terraform roots and states for integration, test, NFT and Production: review and deploy their plans separately from the environment infrastructure plans.

### Valkey Serverless alarm sizing

The `valkey_alarm_thresholds` defaults of 2 GB (`2000000000` bytes) and 300 million ECPUs per hour are provisional warning levels, sized for large sessions. The webapp reads the whole session from Valkey on every request, and each ECPU covers about 1 KB transferred, so ECPU use grows with session size as well as traffic.

The defaults are based on measurements from December 2026:

- Production manual testing used about 350 ECPUs per HTTP request over an hour, and about 100-150 KB per stored session.
- NFT Gatling runs used about 25 ECPUs per request and about 5 KB per read, because each Gatling session runs one short journey. NFT runs therefore understate ECPU use and storage, and should not be used on their own to size these alarms.
- The NFT load tests on 8 December peaked at about 4,400 HTTP requests per minute. At 350 ECPUs per request that is about 92 million ECPUs per hour. The spike run on 9-10 December held about 18,000 requests per minute for 10 minutes and peaked at about 11,000 stored sessions, which is about 1.1-1.7 GB at production session sizes.
- The busiest hour of manual testing by about a dozen people used about 1.5 million ECPUs, and storage peaked at about 1.7 MB. The thresholds are about 200 times (ECPU) and 1,000 times (storage) those levels. An hour at the NFT spike rate would trip both: the ECPU alarm after about 45 minutes, and the storage alarm as sessions build up.

The ECPU alarm sums a whole hour, because a few users with large sessions can push a single minute far above any threshold sized for sustained use. The `<cache>-read-size` alarm watches session size directly: it fires when reads (`NetworkBytesOut` divided by `GetTypeCmds`) average at least 1 MB in each of 15 consecutive minutes. A minute with fewer than 100 reads counts as below the threshold, so the alarm needs steady traffic as well as large reads. The largest average seen in production testing was about 290 KB.

Use the [webapp performance plan](https://github.com/communitiesuk/prsdb-webapp/blob/main/docs/GatlingPerformanceTestsReadMe.md#limitations-and-evidence) and [configured ramp profile](https://github.com/communitiesuk/prsdb-webapp/blob/main/src/gatling/kotlin/uk/gov/communities/prsdb/webapp/performance/BaselineLoadProfile.kt) to record expected normal, ramp-up and deadline/spike workloads in the performance ramp-up plan. Treat these as planning assumptions, not as a substitute for live measurements.

During the first weeks after switching Production traffic to Valkey, review observed `BytesUsedForCache`, the hourly `Sum` of `ElastiCacheProcessingUnits` and the average read size against actual workload. Account for the request mix, stored session sizes, effective session timeout, other cached data, background traffic and agreed headroom, then adjust the thresholds and record the evidence in the performance ramp-up plan. Reassess them before material traffic increases.

Journey arrival rates are not HTTP request, concurrent-session or ECPU rates, and a short ramp alone does not establish retained-session storage over the full session lifetime. These alarms warn about usage; they do not impose capacity or spending caps.

### External health check

All other alarms run in eu-west-2, so a regional outage would silence them, and none of them would notice CloudFront or the WAF failing. To cover this, Production has a Route 53 HTTPS health check on `https://<app host>/healthcheck`. Requests go through CloudFront, the URL rewriter and the WAF. If the check is unhealthy for 3 minutes in a row, the `production-external-health-check` alarm in us-east-1 notifies the `production-critical-alarm-sns-topic-us-east-1` topic. Route 53 only publishes health check metrics in us-east-1, and an alarm can only notify a topic in its own region. The health check is also associated with the Shield Advanced protections for CloudFront and the load balancer, which Shield proactive engagement requires.

The check only looks at the status code, and Route 53 does not follow redirects. So maintenance mode and the IP-restriction redirect both count as healthy.

An environment opts in by passing `external_health_check_host` to the `frontdoor` module, and `create_us_east_1_critical_alarm_topic = true` and `module.frontdoor.external_health_check` to the `monitoring` module. The us-east-1 critical alarm topic is separate from the health check, so other alarms on us-east-1-only metrics (such as CloudFront) can reuse it. The host must be one of the CloudFront domain names. It must also be the local council IP restriction's `public_host`, because the WAF blocks Route 53's health checkers on any other host. Terraform preconditions enforce both rules, and the `monitoring` module rejects a health check without the us-east-1 topic. Production passes its app host.

### Redis to Valkey transition

The Valkey Serverless cache was provisioned alongside the existing Redis replication group by [#425](https://github.com/communitiesuk/prsdb-infra/pull/425). This change updates ECS task definitions to connect to Valkey using its separately published endpoint, port and ACL username, while retaining the Redis endpoint parameters for rollback. It allows ECS connections on ports 6379 and 6380, preserves the existing password secret and TLS configuration, and points the dashboard at Serverless metrics. The webapp image must include [communitiesuk/prsdb-webapp#2446](https://github.com/communitiesuk/prsdb-webapp/pull/2446). The environment and `ecs_task_definition` directories use separate Terraform states and must be planned and applied separately. AWS service quotas and scaling behaviour still apply.

Before directing production traffic to Valkey, verify the deployed webapp's TLS, authentication, cluster discovery and Spring Session login/session-ID rotation against the actual Serverless cache in a non-production environment. Spring Session may rename a persisted session key when the ID rotates. Spring Data Redis's cluster-aware client falls back to `DUMP`, `RESTORE` and `DEL` for cross-slot renames, but this is not an atomic server-side rename and the webapp's standalone Redis tests do not establish that it works on Serverless. Retaining Redis alone does not share sessions between the two caches: mixed task revisions can lead to reauthentication or failed requests.

Roll out and verify the ECS tasks after the separate Terraform plans are reviewed and applied. Coordinate the deployment because mixed old and new task revisions can cause repeated reauthentication or failed requests. For rollback, deploy the previous Redis task-definition revision and restore its Terraform configuration; retain the Redis group, endpoint parameters, password and network access until rollback is no longer needed. Sessions are not transferred between caches. Removing the legacy Redis replication group, subnet group and slow-log group belongs in a follow-up after the transition and retention review. The log group has `prevent_destroy`; deleting it and its encryption key requires an explicit retention/export decision and removal of that protection.

### Running tests
We have javascript testing setup, initially this is for testing cloudfront functions.

Tests can be run using the "npm test" command from the root of the repository.

### Rollback Strategy
Deployments that fail to go through successfully are automatically rolled back by AWS using a deployment circuit breaker in ECS if the new deployment fails to start up correctly.
A manual rollback strategy should be added to the ticket for each release if a manual rollback is necessary.

## Setting up a new environment from scratch

In order to interact with the environment in an AWS account you will need make sure you have a developer profile set up
for that account in your `~/.aws/config`. You should also update `profile-template` with a template for the developer role.
You can use `aws-vault` to create a terminal session with the appropriate credentials.

### Bootstrapping the terraform backend

- Create the new folder `terraform/<environment name>` and copy the contents of `terraform/environment_template` into it
- In `terraform/<environment name>/backend` remove the `.template` from the end of the file name and replace all instances of the string `<environment name>` with your actual environment name.
- Leave the block that starts with `backend "s3"` near the top of the file commented out
- `cd` into `terraform/<environment name>/backend` and run `terraform init` followed by `terraform plan`. Among other things the plan should show the creation of an s3 bucket called `prsdb-tfstate-<environment name>` and a dynamoDB table named `tfstate-lock-<environment name>`. If everything looks correct with the plan output, run `terraform apply`.
- After the `apply` step completes successfully and you can see the s3 bucket and dynamoDB table in the aws console, uncomment the `backend "s3"` block and run `terraform init`
- You should be prompted to move the terraform state to the remote backend. Once this is done the terraform state is successfully bootstrapped for the new environment

### Setting up the environment folder

- In your new `terraform/<environment name>` folder, you can now also remove the `.template` from the end of all of the filenames, replace all instances of the string `<environment name>` with your actual environment name, and more generally look through `main.tf` for any sets of `<>` that require environment-specific input, e.g. the list of allowed IP addresses.

### Setting up the initial networking and requesting the ssl certificates

- Before we can create the environment as a whole, we must first create the initial networking infrastructure, and then request the DNS names and certificates from MHCLG.
- One of the files in your new `terraform/<environment name>` folder will be `terraform.tfvars`. Check that this contains the line `ssl_certs_created = false`
- Once this is done, `cd` into `terraform/<environment name>` and run `terraform init` followed by `terraform plan -target module.networking -target module.frontdoor`. If the output of the plan looks correct, run `terraform apply -target module.networking -target module.frontdoor` to bring up the networking for the new environment.
- Use the values in the terraform output to complete the request to MHCLG for changes to their DNS records

### Requesting DNS changes from MHCLG

- Use the terraform output to complete a copy of the 'DNS Change Request Form -v2.xlsx' file in the root of the repository as follows:
  - For each item in the `cloudfront_certificate_validation` and `load_balancer_certificate_validation` blocks of the output:
    - add a row to the table where:
      - 'Change' Type is 'Add'
      - 'Requested by' is your name
      - 'Record Type' is the value from `resource_record_type`
      - 'Domain' is either `test.communities.gov.uk` or `service.gov.uk`, whichever appears as part of the value in `domain_name`
      - 'Name' is the value from `resource_record_name`
      - 'Content' is the value from `resource_record_value`
      - 'TTL' is '1 hr'
      - 'Proxy status' is 'DNS only'
      - 'Additional comment or Reason for this change' is 'Setting up <environment name> environment for the PRS Database'
  - For each item in the `cloudfront_certificate_validation` block of the output add an additional row to the table where:
    - 'Change' Type is 'Add'
    - 'Requested by' is your name
    - 'Record Type' is 'CNAME'
    - 'Domain' is either `test.communities.gov.uk` or `service.gov.uk`, whichever appears as part of the value in `domain_name`
    - 'Name' is the value from `domain name`
    - 'Content' is the value from `cloudfront_dns_name`
    - 'TTL' is '1 hr'
    - 'Proxy status' is 'DNS only'
    - 'Additional comment or Reason for this change' is 'Setting up <environment name> environment for the PRS Database'
  - For each item in the `load_balancer_certificate_validation` block of the output add an additional row to the table where:
    - 'Change' Type is 'Add'
    - 'Requested by' is your name
    - 'Record Type' is 'CNAME'
    - 'Domain' is either `test.communities.gov.uk` or `service.gov.uk`, whichever appears as part of the value in `domain_name`
    - 'Name' is the value from `domain name`
    - 'Content' is the value from `load_balancer_dns_name`
    - 'TTL' is '1 hr'
    - 'Proxy status' is 'DNS only'
    - 'Additional comment or Reason for this change' is 'Setting up <environment name> environment for the PRS Database'

- Once the spreadsheet is completed, create a service now request with MHCLG using the general 'Request' option with the following details:
  - 'What is it that you require?' --> "Creation of DNS records"
  - 'Why do you require it?' --> "We are setting up the <environment name> environment for the new PRS Database in AWS. As part of this we need DNS records for the sub-domains and associated certificates. These subdomains were approved by TDA on 21/08/24. The service owner for the project is <service owner name>."
  - And add the completed spreadsheet as an attachment to the request

In order to use the prsdb web service once it's been deployed to these domains, One-Login needs to be updated to know about the new environment.
Get the One-Login admin to add these for each of the cloudfront domains used above:
- Redirect URIs:
  - /login/oauth2/code/one-login
  - /login/oauth2/code/one-login-id
- Post log out redirect URIs:
  - /signout

### Setting up pre-requisite resource, and task definition

- We also need to create a number of pre-requisite resources, and then initial task definition before we can bring up the full ECS service.
- Make sure that the `terraform.tfvars` file that was created in the previous step contains the line `task_definition_created = false`
- Still inside your `terraform/<environment name>` folder, run `terraform plan`.
- If the output of the plan looks correct, run `terraform apply` to create the pre-requisite resources.
- Terraform will create the webapp secrets and SSM parameters but (apart from those related to the database and Redis) will not populate them. Ask the team lead where you can find the appropriate values, and then populate them via the AWS console.
  - For Notify, this will involve creating a new API Key to use for the new environment.
  - You will also need to add two new environment secrets in Github: `CRITICAL_ALARMS_EMAIL` and `NON_CRITICAL_ALARMS_EMAIL`, each with the email address to use for the respective alarm severity in the new environment.
- To create the task definition, in `terraform/<environment name>/ecs_task_definition`, if you haven't already, remove the `.template` from the end of any file names in the folder, and replace all instances of the string `<environment name>` with your actual environment name.
- In `terraform/<environment name>/ecs_task_definition/terraform.tfvars`, set the `file_upload_created` variable to `false`.
- Next, cd into `terraform/<environment name>/ecs_task_definition` and run `terraform init` followed by `terraform plan`. This should show you one resource being created - the task definition. If the output looks correct, run `terraform apply`.

### Setting up the rest of the environment

- In `terraform.tfvars` set `ssl_certs_created` to `true` and `task_definition_created` to `true`.
- Then run `terraform plan`. If the output looks correct, run `terraform apply` to bring up the environment.
- Finally, in `terrafrom/<environment name>/ecs_task_definition`, set the `file_upload_created` variable to `true`, and run `terraform plan` followed by `terraform apply` to update the environment variables in the task definition.

## tfsec

This repository uses [tfsec](https://aquasecurity.github.io/tfsec/) to scan the Terraform code for potential security issues.
It can be run using Docker

```sh
docker run --pull=always --rm -it -v "$(pwd):/src" aquasec/tfsec /src
```

Individual rules can be ignored with a comment on the line above with the form `tfsec:ignore:<rule-name>`
e.g. `tfsec:ignore:aws-dynamodb-enable-at-rest-encryption`.

## CloudFront access logging

CloudFront standard logging v2 sends JSON access logs to the `cloudfront-access-logs-<environment>` CloudWatch log group in `us-east-1`.
The log group uses a rotating customer-managed KMS key and retains events for 60 days in integration, test, and NFT, and 365 days in production.
This is separate from the existing WAF log groups, which record blocked requests.

Access logs include the standard request fields, including query strings and referrers, but exclude cookies.
URLs, referrers, and IP addresses can contain sensitive information; access remains governed by the existing AWS IAM permissions.

Standard logging is best-effort and asynchronous, not a complete real-time audit trail.
Reliable delivery usually starts around four hours after enabling logging; individual records can be delayed by up to 24 hours.
An empty log group can also mean there has been no traffic, and requests with oversized URLs or headers may not be logged.
See the [AWS standard logging reference](https://docs.aws.amazon.com/AmazonCloudFront/latest/DeveloperGuide/standard-logs-reference.html) for delivery timing and limitations.

## Load balancer access logging

CloudWatch Logs vended log delivery sends JSON access logs from the Application Load Balancer to the `alb-access-logs-<environment>` CloudWatch log group in `eu-west-2`.
The log group uses a rotating customer-managed KMS key and retains events for 60 days in integration, test, and NFT, and 365 days in production.
The load balancer's legacy S3 access logging attribute is deliberately left disabled, so tools that only check that attribute will still report access logging as off.

Each access log record covers one request, including the request line with its query string, the user agent, TLS details, status codes, timings, and the target that handled it, but not cookies or other headers.
Most requests reach the load balancer through CloudFront, so the client IP is normally a CloudFront edge address; the visitor's IP is in the CloudFront access logs.
URLs and IP addresses can contain sensitive information; access remains governed by the existing AWS IAM permissions.

Load balancer access logging is best-effort, not a complete audit trail of every request, and an empty log group can also mean there has been no traffic.
See [Access logs for your Application Load Balancer](https://docs.aws.amazon.com/elasticloadbalancing/latest/application/load-balancer-access-logs.html) and [CloudWatch Logs for your Application Load Balancer](https://docs.aws.amazon.com/elasticloadbalancing/latest/application/load-balancer-cloudwatch-logs.html) for the logged fields and delivery details.

## Safe bucket backups

AWS Backup backs up the safe bucket, which holds uploaded files that have passed virus scanning (`prsdb-uploaded-files-<environment>`), to the `prsdb-backup-vault-<environment>` backup vault in `eu-west-2`.
A continuous backup lets the bucket be restored to any point in time within the retention period: 35 days in production and 7 days in integration, test, and NFT.
Each day a snapshot of the bucket is also taken in `eu-west-2` and copied to the `prsdb-backup-vault-<environment>` backup vault in `eu-west-1`, kept for the same retention period.
In NFT and production, each daily snapshot is also copied to the `prsdb-backup-vault-<environment>` backup vault in the [production backup account](#production-backup-account), kept for 90 days in production and 7 days in NFT.
Objects that have been in a backup vault for 60 days move to AWS Backup's lower-cost storage tier.

The backups are configured by the `backup` module and can be switched off per environment with `point_in_time_recovery_enabled`, `cross_region_copy_enabled` and `cross_account_copy` in `terraform/<environment>/main.tf`.
Switching them off stops new backups; existing recovery points are kept until they expire.
The backup vaults' access policies stop anyone deleting recovery points or shortening their retention, so they are only removed when they expire.
Changing `backup_retention_days` stops the current continuous backup and starts a new full one, which also triggers the `<environment>-backup-failure` alarm once.

Continuous backups need the bucket's Amazon EventBridge notifications to stay on; if they are turned off, backups stop without any job failing.
Two alarms watch the backups:
- `<environment>-backup-failure` (non-critical): a backup job failed or completed with issues, a copy to `eu-west-1` or the production backup account failed, or a continuous backup stopped
- `backup-at-risk-<environment>` (critical, pages the on-call developer in production): a backup vault, plan, selection or recovery point was deleted, a backup vault's access policy was changed or deleted, a backup vault KMS key was disabled or scheduled for deletion (except in NFT, where CloudTrail does not log KMS events), or the safe bucket's notification settings changed

Terraform changes that delete a backup plan or selection, or change a backup vault's access policy or the bucket's notifications, also trigger these alarms once. Post in the Production Alarms chat before deploying such a change to production.

### Restoring the safe bucket

1. In the AWS Backup console in `eu-west-2`, open **Protected resources** and select `arn:aws:s3:::prsdb-uploaded-files-<environment>`.
2. Select the continuous recovery point, choose **Restore**, and pick the date and time to restore to.
3. Restore the whole bucket, or up to 5 specific objects or prefixes.
4. Restore to a new bucket, then copy the objects you need into the safe bucket. Restores never overwrite or delete objects, and any destination bucket must have versioning enabled.
5. Leave **Restore ACLs** off: the bucket enforces bucket owner object ownership, so it does not use ACLs.
6. For encryption, choose the `alias/uploaded-files-encryption-<environment>` KMS key.
7. Choose the `prsdb-AWSBackup-role-<environment>` IAM role, start the restore, and follow its progress under **Jobs** > **Restore jobs**.

Restored objects are stored in S3 Standard with new version IDs and creation dates.
Delete any bucket created for a restore once it is no longer needed, as it is not managed by Terraform.

### Restoring the safe bucket from the eu-west-1 copies

Use the copies if `eu-west-2` is unavailable.
They are daily snapshots, so they restore the bucket as it was when the snapshot was taken, not to any point in time.

1. In the AWS Backup console in `eu-west-1`, open the `prsdb-backup-vault-<environment>` backup vault and select the latest recovery point for `arn:aws:s3:::prsdb-uploaded-files-<environment>`.
2. Choose **Restore** and restore to a new bucket in `eu-west-1`. A recovery point can only be restored in its own region.
3. Leave **Restore ACLs** off.
4. For encryption, choose SSE-S3 or a KMS key in `eu-west-1`; the bucket's `eu-west-2` key cannot be used.
5. Choose the `prsdb-AWSBackup-role-<environment>` IAM role and start the restore.

### Restoring the safe bucket from the backup account's copies

Use the copies in the production backup account if the environment's own backups have been lost or cannot be trusted.
They are daily snapshots, so they restore the bucket as it was when the snapshot was taken, not to any point in time.
AWS Backup cannot restore across accounts, so first copy the recovery point back to the environment's account.

1. In the production backup account's AWS Backup console in `eu-west-2`, open the `prsdb-backup-vault-<environment>` backup vault and select the recovery point for `arn:aws:s3:::prsdb-uploaded-files-<environment>`.
2. Choose **Copy**, turn on **Copy to another account's vault**, and enter `arn:aws:backup:eu-west-2:<environment account id>:backup-vault:prsdb-backup-vault-<environment>`.
3. Set the copy to expire a few days after you need it. Its age counts from when the snapshot was taken, not when it was copied, so add a few days to the recovery point's age: for example, 47 days for a recovery point taken 40 days ago. The environment's backup vault stops anyone deleting the copy before it expires.
4. Choose the `prsdb-AWSBackup-copy-back-role-<environment>` IAM role, start the copy, and follow its progress under **Jobs** > **Copy jobs**.
5. In the environment's account, open the `prsdb-backup-vault-<environment>` backup vault in `eu-west-2`, select the copied recovery point, choose **Restore**, and restore to a new bucket.
6. Leave **Restore ACLs** off, choose the `alias/uploaded-files-encryption-<environment>` KMS key, then choose the `prsdb-AWSBackup-role-<environment>` IAM role and start the restore.

Then copy the objects you need into the safe bucket, as in [Restoring the safe bucket](#restoring-the-safe-bucket).

## Database backups

RDS keeps automated backups of each environment's database for point in time recovery, 35 days in production, and replicates them to `eu-west-1`.

In production, AWS Backup also takes a snapshot of the database each day at 06:00 UTC, at the same time as the safe bucket's daily snapshot, and keeps it for 7 days in the `prsdb-backup-vault-production` backup vault in `eu-west-2`.
Each snapshot is copied to the `prsdb-backup-vault-production` backup vault in the [production backup account](#production-backup-account) and kept there for 90 days.
The snapshots are encrypted with the database's `alias/rds-database-production` KMS key, whose key policy lets the production backup account use it through AWS Backup and RDS to make the copies.
They use their own backup plan, `prsdb-database-backup-plan-production`, without continuous backups, because AWS Backup continuous backups of the database aren't compatible with replicating its automated backups to `eu-west-1`.

NFT's database is encrypted with the AWS managed RDS key, which can't be shared with another account, so its snapshots can't be copied there.
The snapshots are switched on by `database_arns` on the `backup` module, and the key policy by `cross_account_backup_account_id` on the `rds` module, in `terraform/<environment>/main.tf`.
The `<environment>-backup-failure` alarm also covers the database's backup and copy jobs, and the `backup-at-risk-<environment>` alarm the deletion of its backup plan, selection or recovery points.

## GuardDuty findings alarms

GuardDuty is enabled and managed by the platform team, whose account is the GuardDuty administrator.
Each environment sends GuardDuty findings in `eu-west-2` with a severity of 4 or more to the `<environment>-guardduty-findings` log group, which raises two alarms:
- `<environment>-guardduty-high-severity` (critical): a finding with a severity of 7 or more (high and critical findings and attack sequences), other than an `Object:S3/MaliciousFile` finding
- `<environment>-guardduty-medium-severity` (non-critical): a finding with a severity from 4 to 6.9, or an `Object:S3/MaliciousFile` finding

GuardDuty reports findings about global IAM and STS activity in every region, so `eu-west-2` receives those, but findings about resources in other regions don't raise an alarm.

GuardDuty raises an `Object:S3/MaliciousFile` finding when malware protection finds an infected file in the quarantine bucket.
GuardDuty rates these as high, but the webapp already handles infected uploads, so they raise the non-critical alarm.
Uploading a test file such as the EICAR test file in a non-production environment also raises the non-critical alarm.

GuardDuty reports a recurring finding again every 6 hours by default, so its alarm fires again until the finding stops recurring or the platform team adds a suppression rule for it.
Archiving a finding by hand doesn't stop these notifications.
To investigate, find the event in the log group, then review the finding in the GuardDuty console in `eu-west-2`.

## Production backup account

The production backup account is a separate AWS account for cross-account copies of NFT and production backups.
Access is deliberately limited to a few people and GitHub Actions has no access, so the Terraform in `terraform/production-backup` is planned and applied manually by someone with access.

#### *WARNING*: Signing in to the production backup account, in the AWS console or with `aws-vault`, triggers a critical alarm, which pages the on-call developer once the account's Rootly webhook is set up (see [Alarms](#alarms)). Post in the Production Alarms chat before signing in.

If you have access, add the account's profile to your `~/.aws/config` (see `setup/profile-template`):

```shell
[profile mhclg-prod-backup]
sso_session = mhclg-sso
sso_account_id = <prod backup account id>
sso_role_name = developer_role
region = eu-west-2
```

Start an `aws-vault exec mhclg-prod-backup` session, then run `terraform init`, `terraform plan` and `terraform apply` in `terraform/production-backup`.
Once the alarms' email addresses and Rootly webhook URL are set up, set their environment variables in your shell before every plan and apply (see [Alarms](#alarms)).
Its state backend is in `terraform/production-backup/backend` and was bootstrapped as described in [Bootstrapping the terraform backend](#bootstrapping-the-terraform-backend).

Both folders set `allowed_account_ids` on the AWS provider, so Terraform stops with an error if it runs with credentials for any other account.

### Backup vaults

NFT and production each have their own backup vault in this account for cross-account copies of their backups, `prsdb-backup-vault-<environment>` in `eu-west-2`, so NFT can move to its own backup account later without affecting production's copies.
Each vault is encrypted with its own KMS key, `alias/backup-vault-<environment>`.
The key policy lets the environment's account use the key through AWS Backup and RDS, which it needs to copy a recovery point back for a restore.
The vault's access policy lets only the environment's account copy into it, and stops anyone deleting recovery points or shortening their retention.
Objects that have been in a vault for 60 days move to AWS Backup's lower-cost storage tier.
Each vault also has a `prsdb-AWSBackup-copy-back-role-<environment>` IAM role, used to copy recovery points back to the environment's account for a restore (see [Restoring the safe bucket from the backup account's copies](#restoring-the-safe-bucket-from-the-backup-accounts-copies)).
The environment's `eu-west-2` backup vault and its key accept copies from this account.

Each vault has a Vault Lock in governance mode, which rejects new copies whose retention is outside its limits: 90 to 365 days for production and 7 to 35 days for NFT.
Copies already in the vault keep the retention they were made with.
In governance mode, anyone allowed to remove the lock can still remove it.

To switch a vault to compliance mode, set `changeable_for_days` on its `aws_backup_vault_lock_configuration` in `terraform/modules/backup_account_vault`, and Terraform replaces the lock.
The lock can still be changed or removed for that many days.
After that, nobody, including AWS, can remove the lock, change its limits or delete recovery points before they expire, and the vault can only be deleted once it is empty.
This cannot be undone.

### Break-glass user

The `production-backup-break-glass` IAM user gives console access to the account when Entra ID, and so AWS SSO, is unavailable.
Only use it in that situation, and tell the team when you do: signing in as the user raises a critical alarm (see [Alarms](#alarms)).
Its password and MFA device are held outside the account by the few people with access.

Terraform manages the user, its `production-backup-break-glass` group and their policies, but not the credentials, so no secrets are in the Terraform state.
The group has the same permissions as `developer_role`: each apply copies the inline policy from the `developer_role` SSO permission set (read with the `awscc` provider) and attaches any managed policies it has, so the plan shows any change to them.
Without MFA, the user can only set up its MFA device and change its password.

Sign in at `https://<prod backup account id>.signin.aws.amazon.com/console` with the user name, password and MFA code.
The account's password policy expires passwords after 90 days, so you may be asked to set a new one; store it with the MFA device afterwards.

To use the CLI or Terraform, add these profiles to your `~/.aws/config`:

```shell
[profile mhclg-prod-backup-break-glass]
region = eu-west-2

[profile mhclg-prod-backup-break-glass-terraform]
credential_process = aws configure export-credentials --profile mhclg-prod-backup-break-glass --format process
region = eu-west-2
```

Run `aws login --profile mhclg-prod-backup-break-glass` (AWS CLI 2.32 or later) and sign in as the break-glass user in the browser.
The CLI can then use the `mhclg-prod-backup-break-glass` profile directly.
Terraform's AWS provider cannot read `aws login` sessions, so set `AWS_PROFILE` to `mhclg-prod-backup-break-glass-terraform` before running Terraform in `terraform/production-backup`.
`aws-vault exec mhclg-prod-backup-break-glass-terraform` also works, but the credentials it passes to Terraform expire after at most 15 minutes, so use `AWS_PROFILE` for anything longer.

#### Setting up the break-glass credentials

`developer_role` cannot set a password or MFA device for a user, so the break-glass user sets up its own, using a temporary access key.
Do not leave the access key, password or MFA seed in your shell history or on disk.

1. Create a temporary access key: `aws-vault exec mhclg-prod-backup -- aws iam create-access-key --user-name production-backup-break-glass`.
2. In a new shell, set `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY` and `AWS_REGION=eu-west-2` to act as the break-glass user, then create and enable its MFA device:
   ```shell
   aws iam create-virtual-mfa-device --virtual-mfa-device-name production-backup-break-glass --bootstrap-method Base32StringSeed --outfile <seed file>
   aws iam enable-mfa-device --user-name production-backup-break-glass --serial-number arn:aws:iam::<prod backup account id>:mfa/production-backup-break-glass --authentication-code1 <code> --authentication-code2 <next code>
   ```
   Store the seed from the seed file securely outside the account, add it to an authenticator, and delete the file.
3. Start an MFA session with `aws sts get-session-token --serial-number arn:aws:iam::<prod backup account id>:mfa/production-backup-break-glass --token-code <code>`, set `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY` and `AWS_SESSION_TOKEN` from its output, then set a password that meets the account's password policy:
   `aws iam create-login-profile --user-name production-backup-break-glass --password <password>`.
4. Close that shell and delete the temporary key: `aws-vault exec mhclg-prod-backup -- aws iam delete-access-key --user-name production-backup-break-glass --access-key-id <access key id>`.
5. Sign in to the console as the break-glass user to check the password and MFA work, then store the password with the MFA seed.

### Alarms

The account has its own trail, `prsdb-cloudtrail-production-backup`, which sends management events from every region to the `prsdb-cloudtrail-production-backup` log group in `eu-west-2`.
The organisation trail only delivers to central logging.
The account's own trail also catches console sign-ins, which can be recorded in regions the account isn't allowed to use, such as `us-east-2`.

These alarms are critical, and go to a topic that emails the critical address and pages on-call through Rootly:
- `production-backup-break-glass-user-activity`: the break-glass user signed in or tried to sign in, or made an API call, or someone changed its credentials, for example by creating an access key or login profile
- `production-backup-root-account-usage`: the root user was used
- `production-backup-assume-role-with-saml`: someone signed in through AWS SSO, in the console or with `aws-vault`
- `production-backup-backups-at-risk`: someone tried to delete a backup vault or recovery point, shorten a recovery point's retention, or change a vault access policy or Vault Lock, or changed which events the account trail logs
- `production-backup-kms-key-disabled`: a KMS key was disabled or scheduled for deletion
- `production-backup-cloudtrail-config-changes`: a trail was created, changed, deleted, started or stopped
- `production-backup-unauthorized-api-calls`: 3 or more unauthorized API calls in a minute, other than by Wiz's `WizAccess-Role` or AWS SSO users
- `production-backup-iam-policy-changes`: an IAM policy was created, changed, attached, detached or deleted
- `production-backup-organization-changes`: someone in the account changed the AWS organisation
- `production-backup-s3-bucket-policy-changes`: an S3 bucket's policy, ACL, CORS, lifecycle or replication settings were changed
- `production-backup-console-signin-failures`: a failed console sign-in, which can only be the break-glass user or root

The root user alarm, the alarms from `production-backup-kms-key-disabled` down and `production-backup-console-signin-without-mfa` below are the CIS benchmark alarms.
They use the same patterns as `modules/monitoring`, or Wiz's where it has none.
Terraform runs as `developer_role` in this account, so Terraform changes to the vault access policies, the Vault Locks, the trail, IAM policies or the trail's buckets also raise these alarms.

These alarms are non-critical, and go to a topic that emails the non-critical address:
- `production-backup-copy-job-failure`: a copy job in this account failed or partially failed, such as a copy back to NFT or production for a restore
- `production-backup-console-signin-without-mfa`: a console sign-in without MFA. AWS records every AWS SSO console sign-in this way, as the MFA happens in Entra ID, and those already page through `production-backup-assume-role-with-saml`

The alarms only notify once their topics have subscriptions, which Terraform creates from these environment variables:
- `TF_VAR_critical_alarm_email_address`: emails critical alarms
- `TF_VAR_non_critical_alarm_email_address`: emails non-critical alarms
- `TF_VAR_rootly_webhook_url`: sends critical alarms to Rootly, which pages on-call

Use the same values as the `CRITICAL_ALARMS_EMAIL`, `NON_CRITICAL_ALARMS_EMAIL` and `ROOTLY_WEBHOOK_URL` production environment secrets.
GitHub secrets can't be read back, so get the email addresses from the team and the webhook URL from the Rootly CloudWatch alert source.
Don't put them in a file in the repository.

Each variable is optional, and Terraform only creates the subscriptions for the ones that are set.
Without them, the trail, alarms and topics are still created, and the alarms show in CloudWatch, but nobody is notified.
To add a subscription later, set its variable in your shell and run `terraform apply` again.
After that, set it for every plan and apply, as leaving it out removes its subscription.
After adding or changing an email address, confirm the subscription from the email AWS sends to it.

## Creating a new scheduled task

To create a new scheduled task, you need to add an object to the relevant scheduled_tasks json files located in `terraform/<environment name>/scheduled_tasks.json`. The format of the object is as follows:
```
{
  ...
  "<name of task>": {
    "schedule_expression": "<schedule expression>"
  }
}
```

Where schedule expression is a cron or rate expression as defined in the [AWS documentation](https://docs.aws.amazon.com/eventbridge/latest/userguide/eb-scheduled-rule-pattern.html).

This will trigger a copy of the webapp container in line with the schedule. The container will have the Spring profiles set to `web-server-deactivated`, `scheduled-task`, `<environment>`, and `<name-of-task>-scheduled-task` which should be used to select the correct application runner in the webapp for this particular task in the correct environment.

Our SSM maintenance window is 2-5am every Wednesday, so we should avoid scheduling tasks in that timeslot in case of disruption.

### QA for scheduled tasks
For QAing scheduled tasks (if you don’t want to wait for it to run!), it’s best to change when the event is triggered rather than just running the task (as then you are also testing that the triggering is working).

* Go to AWS → Amazon EventBridge → Schedules (under “Scheduler” in the left hand side panel)
* Select the schedule you are testing (e.g. `integration-jl-invitation-deletion-scheduled-task`) and click "Edit"
* Note the value of the Cron expression, then change it to a few minutes away (remembering it’s on GMT not BST) and save the schedule.
* Once the task has run, change the Cron expression back to the original value.

Each scheduled task has a corresponding log group in CloudWatch which can be used for debugging as required.
