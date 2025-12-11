# Continuous Integration & Deployment

This project uses GitHub Actions for automated testing, security auditing, and releases.

## Workflows

### CI Pipeline (`ci.yml`)

Runs on every push to `main` and all pull requests. The pipeline consists of three jobs:

#### 1. Test Job
- **Matrix Testing**: Tests across multiple Elixir (1.18, 1.19) and OTP (27, 28) versions
- **PostgreSQL**: Runs tests against PostgreSQL 16
- **Database Setup**: Uses `mix ecto.test.reset` (drops/creates/migrates without seeds)
- **Checks**:
  - Dependency installation and caching
  - Unused dependency detection
  - Code formatting (`mix format --check-formatted`)
  - Compilation with warnings as errors
  - Full test suite execution with warnings as errors

#### 2. Assets Job
- **Node.js**: Sets up Node.js 25 for frontend assets
- **Builds**:
  - Development assets
  - Production-optimised assets (minified)
- Ensures assets compile successfully

#### 3. Security Job
- **Dependency Audit**: Scans for known security vulnerabilities in dependencies
- Uses `mix_audit` to check against the Elixir Security Advisory Database

### Release Pipeline (`release.yml`)

Triggers when you push a version tag (e.g., `v1.0.0`):

```bash
git tag v1.0.0
git push origin v1.0.0
```

Creates a GitHub release with:
- Compiled production code
- Optimised and minified assets
- Deployment instructions

### Dependency Updates (`dependabot.yml`)

Automatically creates PRs for:
- **Elixir dependencies** (weekly on Mondays)
- **npm dependencies** (weekly on Mondays)
- **GitHub Actions** (weekly on Mondays)

Dependencies are grouped logically (e.g., Phoenix ecosystem, Ecto ecosystem).

## Test Database Setup

The CI uses a special test setup to ensure a clean database state:

- **`mix ecto.test.reset`**: Drops, creates, and migrates the test database WITHOUT running seeds
- This prevents seed data from conflicting with test fixtures
- The test database is reset before each CI run

For local development:
- **`mix test`**: Runs tests (creates/migrates DB if needed)
- **`mix ecto.test.reset`**: Manually reset test DB to clean state
- **`mix ecto.setup`**: Setup dev DB with seeds

## Running Locally

To run the same checks that CI runs:

```bash
# Full pre-commit suite (same as CI)
mix precommit

# Individual checks
mix format --check-formatted    # Check formatting
mix compile --warning-as-errors # Compile with strict warnings
mix deps.unlock --check-unused  # Check for unused deps
mix test                        # Run tests
mix deps.audit                  # Security audit

# If tests fail due to DB state
mix ecto.test.reset             # Reset test DB to clean state
```

## Required Secrets

No additional secrets are required for the basic CI/CD pipeline. If deploying to a platform, you may need:

- `DEPLOY_KEY` or similar for your hosting platform
- Database credentials for production
- API keys for external services

## Status Badges

The README already includes status badges:

```markdown
![CI](https://github.com/drangob/it_takes_a_village/workflows/CI/badge.svg)
![Release](https://github.com/drangob/it_takes_a_village/workflows/Release/badge.svg)
```

## Best Practices

1. **Always run `mix precommit`** before pushing
2. **Keep dependencies updated** via Dependabot PRs
3. **Use version tags** for releases (e.g., `v1.0.0`, `v1.1.0`)
4. **Review security audit failures** immediately
5. **Don't merge PRs** with failing CI checks

