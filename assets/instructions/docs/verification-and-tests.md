# Verification and Tests

Rules for debugging, verification, and test suites across repositories.

## Debugging and Verification

- Keep task-specific validation in scratch commands.
- When tests fail, coverage drops, or behavior breaks, investigate the root cause before patching symptoms. Skipping tests, adding ignores or retries, or special-casing specific commits or data to get checks passing also patches symptoms, so fix the cause or make the test hermetic.
- Verify the result before declaring the task done, directly or through a delegate's verification evidence. Confirm that asynchronous or external operations have landed, including API responses, advanced git refs, and multi-repo build passes. Name any UI change you could not test in a browser.
- Show that a refactor or port preserves behavior by diffing the old and new code's output on the same inputs and environment.

## Tests

### Scope and Coverage

- Add a permanent test only for a concrete regression risk or non-obvious contract that existing coverage does not protect. Before keeping it, break the behavior it guards and confirm that it fails.

- Assert observable behavior. Exclude assertions and tests that do not verify real behavior:

  - **Structural-only assertions**: Avoid checks such as `assert_eq!(items.len(), 3)` that pass even when behavior is wrong.
  - **Negative-diff assertions**: Never write assertions that only check removed headings or deleted text are absent.
  - **Mirror-implementation and constant-mirroring tests**: Never write tests that duplicate production logic, static configuration, or constants. Skip Nix module eval assertions that copy static option defaults or constants one-to-one, and skip stub-based CLI-flag assertions such as `*.stub.nu` scripts or fake binaries checking the exact flags passed to external tools like `rsync`, `curl`, or `restic`.

- Keep the suite lean and aimed at the project's core behavior. Skip tests for static configuration unless a concrete regression risk or non-obvious contract applies.

  - **One-shot scripts and thin wrappers**: Leave one-shot scripts and thin wrappers around one or two external commands with zero unit tests and zero stubs, and verify them once through static lints, eval, and a real run. Modifying or extending one does not justify backfilling a test suite unless the change introduces non-trivial state, parsing, or a data or security invariant.
  - **Permanent script tests**: Add permanent tests only when a script implements non-trivial state machines, parsing, or data or security invariants, and assert observable outcomes without checking internal CLI flags.

- Drop or merge tests whose coverage is subsumed by others.

- For a script whose behavior depends on large external state, test its pure functions with tables and validate the rest with a real run.

### Inputs

- Write test data with neutral, invented names (`/home/u/src/app`, `example.com`) and exclude paths, repositories, hosts, and accounts from the user's own environment. When a case depends on a real value's shape, such as an underscore that `LIKE` would treat as a wildcard, keep the shape under a generic name.
- Keep each test directory's fixtures self-contained without `../` cross-references, extracting fixtures shared across test directories into a dedicated shared directory so each test suite stays independent.

### Structure and Execution

- Merge tests that differ only in their inputs and expected outputs into one table-driven test when the table makes the group's shared intent clearer, and keep tests separate when their setup or the behavior they check differs. Use the framework's parametrization where it exists, and otherwise loop over case records, naming the case in each assertion message so a failure shows which input broke.
- Structure each test as arrange, act, and assert, with blank lines between the steps. Keep any check that the act succeeded beside the act.
