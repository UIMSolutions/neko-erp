# Private UIM candidate validation

This workflow replaces the inaccessible ERP baseline job previously attempted from the public Framework repository. The ERP build, unit tests and resolved dependency check run inside this private repository. The existing Kernel validation workflow (database, HTTP, container and other tests) remains unchanged and must also pass.

The separate framework-candidate job checks out only the public candidate, has no repository token permissions, does not persist checkout credentials, and never receives ERP source, artifacts or secrets. Its root build and consumer fixture verify the exact pinned Framework candidate. ERP currently has no UIM dependency; these are independent compatibility/baseline signals, not evidence that ERP uses Foundation or Framework. Actual ERP adoption needs a separate change and integration tests.

## Mandatory release checklist

- Authorized maintainer checks the exact Framework PR head against FRAMEWORK_CANDIDATE in this workflow at the tested ERP revision.
- Require both jobs of Private UIM candidate validation and existing Kernel validation to succeed at that ERP revision. Require all public Framework workflows, including all four public ecosystem jobs, to pass at the candidate head.
- Inspect results directly in both repositories. No private source, logs, artifacts or credentials are transferred to public CI.
- Keep the Framework PR draft until both pipelines pass. A changed Framework head or ERP revision invalidates the approval; update the pin in a reviewed ERP change and repeat the checks. Revalidate the final Framework merge revision before release.
- Missing, skipped or failed validation is a release blocker. This is a mandatory maintainer procedure, not an installed GitHub branch-protection rule. For automatic enforcement an administrator must configure a narrowly scoped trusted status publisher and required check; never give public PR jobs private repository credentials.
