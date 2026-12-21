# Private UIM candidate validation

This workflow replaces the inaccessible ERP baseline job previously attempted from the public Framework repository. The ERP build, unit tests and resolved dependency check run inside this private repository. The existing Kernel validation workflow (database, HTTP, container and other tests) remains unchanged and must also pass.

The separate framework-candidate job checks out only the public candidate, has no repository token permissions, does not persist checkout credentials, and never receives ERP source, artifacts or secrets. Its root build and consumer fixture verify the exact pinned Framework candidate. ERP currently has no UIM dependency; these are independent compatibility/baseline signals, not evidence that ERP uses Foundation or Framework. Actual ERP adoption needs a separate change and integration tests.

## Mandatory release checklist

- Authorized maintainer checks the exact Framework PR head against FRAMEWORK_CANDIDATE in this workflow at the tested ERP revision.
- Require all three jobs (ERP baseline and both matrix candidates) of Private UIM candidate validation and existing Kernel validation to succeed at that ERP revision. Require all public Framework workflows, including all four public ecosystem jobs, to pass at the candidate head.
- Inspect results directly in both repositories. No private source, logs, artifacts or credentials are transferred to public CI.
- Keep the Framework PR draft until both pipelines pass. A changed Framework head or ERP revision invalidates the approval; update the pin in a reviewed ERP change and repeat the checks. Revalidate the final Framework merge revision before release.
- Missing, skipped or failed validation is a release blocker. This is a mandatory maintainer procedure, not an installed GitHub branch-protection rule. For automatic enforcement an administrator must configure a narrowly scoped trusted status publisher and required check; never give public PR jobs private repository credentials.

## Current Framework #40 gate

Framework #40 PR head: `dcc004c5f7aeec87ba1f2029b9b2d63068465852`.
Framework main merge: `1f7b59016998f0d97e9218c143a343e964c7952a`.
Both revisions have the same Git tree `deead082a315d92ea35cf241744209a7ddbbe778`.
The PR head passed all 14 public workflows. The merge occurred before private
validation; the merge revision must independently pass public main CI and
private validation before release. This update does not grant release approval.
This private PR changes only CI diagnostics and candidate selection, not
ERP source, manifest, native dependencies, security policy or test coverage.

Each job has a first-step runner marker and named build/test boundaries.
The private baseline and isolated public candidate jobs append step outcomes
to their own run summaries even if an earlier step fails; the Kernel
workflow retains every prior test and records its overall gate outcome.
No failure is converted to success. No private source, logs, artifacts,
credentials or environment values are sent to the public repository. Existing
`permissions: {}` and public-only checkout for candidate jobs are unchanged.

If a job fails with no recorded steps and missing logs, treat it as an
unclassified pre-step failure, **not** a confirmed D compiler or application
regression. Check the run/job annotation in the private repository and the
repository/organization's GitHub Actions runner availability, usage/billing
and policy settings. Do not retry repeatedly or bypass checks. A first-step
marker cannot be emitted if the runner never gets to execute steps. When the
cause is corrected, rerun the affected check for the exact revision.
