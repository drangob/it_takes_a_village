# Contributing

## Setup

```bash
git clone https://github.com/YOUR_USERNAME/it_takes_a_village.git
cd it_takes_a_village
mix setup
git checkout -b feature/your-feature-name
```

Versions are pinned in `.tool-versions`: Elixir 1.19 (OTP 28), Node 25, PostgreSQL.

## Before pushing

```bash
mix precommit
```

That runs the same checks as CI: compile with warnings as errors, prune unused deps, format, full test suite.

## Tests

```bash
mix test                          # everything
mix test test/path/to/file.exs    # one file
mix test --only tag_name          # by tag
mix ecto.test.reset               # drop, recreate, and migrate the test DB if it gets wedged
```

Tests use the SQL Sandbox for isolation, so a flaky test usually points at shared state rather than the DB itself.

## Pull requests

1. Add or update tests for your change.
2. Run `mix precommit`.
3. Push the branch and open a PR; fill in the template.
4. CI must be green before merge.

CI runs the test suite across Elixir 1.18-1.19 and OTP 27-28, plus formatting, compilation, asset builds, and a dependency security audit. Details in [CI.md](CI.md).

## Bug reports

Include Elixir/OTP versions, repro steps, what you expected vs. what happened, and any relevant log output.

For anything else, open an issue with the `question` label.
