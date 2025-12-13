# Continuous Integration & Deployment

This project uses GitHub Actions for automated testing, security auditing, and releases.

## Workflows

### CI Pipeline (`ci.yml`)

Runs on every push to `main` and all pull requests. The pipeline consists of four jobs:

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

#### 4. Docker Build Job
- **Validates Dockerfile**: Ensures the Docker image builds successfully
- **Build Caching**: Uses GitHub Actions cache for faster subsequent builds
- Does not push the image (validation only)

### Release Pipeline (`release.yml`)

Triggers when you push a version tag (e.g., `v1.0.0`):

```bash
git tag v1.0.0
git push origin v1.0.0
```

#### 1. Create Release Job
- Creates a GitHub release with deployment instructions

#### 2. Docker Build & Push Job
- **Builds Docker image**: Multi-stage build with optimised production release
- **Pushes to GHCR**: Published to `ghcr.io/dhorbury/it_takes_a_village`
- **Tags**: Semantic versioning (e.g., `1.0.0`, `1.0`, `latest`)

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

## Docker Deployment

The project includes Docker support for production deployments:

### Using docker-compose

```bash
# Pull and run with docker-compose
IMAGE_TAG=1.0.0 docker compose up -d

# Or build locally
docker compose build app
docker compose up -d
```

### Required Environment Variables

```bash
SECRET_KEY_BASE=<generate with: mix phx.gen.secret>
PHX_HOST=your-domain.com
CLERK_ISSUER=https://your-clerk-instance.clerk.accounts.dev
CLERK_PUBLISHABLE_KEY=pk_...
CLERK_SECRET_KEY=sk_...
# Optional (defaults provided):
POSTGRES_USER=postgres
POSTGRES_PASSWORD=postgres
POSTGRES_DB=it_takes_a_village_prod
PORT=4000
```

### Image Tags

- `ghcr.io/dhorbury/it_takes_a_village:latest` - Latest release
- `ghcr.io/dhorbury/it_takes_a_village:1.0.0` - Specific version
- `ghcr.io/dhorbury/it_takes_a_village:1.0` - Minor version (latest patch)

## Required Secrets

No additional secrets are required for the basic CI/CD pipeline. The release pipeline uses the built-in `GITHUB_TOKEN` for GHCR authentication.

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

