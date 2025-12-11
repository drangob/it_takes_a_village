# Contributing

Thanks for considering contributing to this project!

## Getting Started

1. Fork the repository
2. Clone your fork: `git clone https://github.com/YOUR_USERNAME/it_takes_a_village.git`
3. Set up the project: `mix setup`
4. Create a feature branch: `git checkout -b feature/your-feature-name`

### Prerequisites

- Elixir 1.18+ (project uses 1.19.3)
- Erlang/OTP 27+ (project uses 28.1.1)
- PostgreSQL
- Node.js 25+

## Development Workflow

### Before Committing

Always run the pre-commit checks:

```bash
mix precommit
```

This will:
- Compile code with warnings as errors
- Remove unused dependencies
- Format code
- Run the full test suite

### Running Tests

```bash
# Run all tests
mix test

# Run a specific test file
mix test test/path/to/test_file.exs

# Run tests matching a pattern
mix test --only tag_name

# Reset test database to clean state (if tests fail due to DB state)
mix ecto.test.reset
```

**Note**: Tests use the SQL Sandbox for isolation. If you encounter database-related test failures, `mix ecto.test.reset` will drop, create, and migrate the test database without seeds.

### Code Style

- Follow Elixir formatting conventions (enforced by `mix format`)
- Write descriptive function names
- Add documentation for public functions
- Keep functions focused and small

## Pull Request Process

1. Update tests for your changes
2. Run `mix precommit` and ensure all checks pass
3. Push your branch and create a pull request
4. Fill in the PR template completely
5. Wait for CI checks to pass
6. Address any review feedback

## CI Pipeline

All PRs must pass:
- ✅ Tests across Elixir 1.18-1.19 and OTP 27-28 (matrix testing)
- ✅ Code formatting checks
- ✅ Compilation without warnings
- ✅ Asset compilation (development and production builds)
- ✅ Security audit (dependency vulnerability scanning)

See [CI.md](CI.md) for detailed information.

## Reporting Bugs

When reporting bugs, please include:
- Elixir and OTP versions
- Steps to reproduce
- Expected vs actual behaviour
- Relevant logs or error messages

## Questions?

Open an issue with the `question` label.

