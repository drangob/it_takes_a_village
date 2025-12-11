# It Takes a Village

![CI](https://github.com/drangob/it_takes_a_village/workflows/CI/badge.svg)
![Release](https://github.com/drangob/it_takes_a_village/workflows/Release/badge.svg)

A collaborative baby naming app where parents and their loved ones work together to find the perfect name.

## About

It Takes a Village helps expectant parents involve their family and friends in choosing a baby name. Parents create the account and manage the process, while everyone gets to contribute ideas, vote, and share their thoughts.

## Features

- **Parent-Controlled**: Parents create and manage the account
- **Collaborative**: Invite family and friends to participate
- **Voting System**: Everyone can vote on name suggestions
- **Real-time Updates**: Built with Phoenix LiveView

## Tech Stack

- **Phoenix Framework** - Web framework
- **Elixir** - Backend language
- **Phoenix LiveView** - Real-time interactivity
- **PostgreSQL** - Database
- **Clerk** - Authentication
- **DaisyUI + Tailwind CSS** - UI styling

## Getting Started

### Prerequisites

- Elixir 1.18+ (currently using 1.19.3)
- Erlang/OTP 27+ (currently using 28.1.1)
- PostgreSQL
- Node.js 25+ (for asset compilation)

### Setup

1. Install dependencies:
   ```bash
   mix setup
   ```

2. Configure your environment variables (copy `.env.example` to `.env`):
   - `CLERK_PUBLISHABLE_KEY` - Your Clerk publishable key
   - `CLERK_SECRET_KEY` - Your Clerk secret key
   - Database credentials

3. Start the Phoenix server:
   ```bash
   mix phx.server
   ```

4. Visit [`localhost:4000`](http://localhost:4000) from your browser

### Development

- Run tests: `mix test`
- Run with IEx: `iex -S mix phx.server`
- Format code: `mix format`
- Pre-commit checks: `mix precommit`

## Contributing

See [CONTRIBUTING.md](.github/CONTRIBUTING.md) for development workflow and guidelines.

## CI/CD

This project uses GitHub Actions for continuous integration and deployment. See [CI.md](.github/CI.md) for details on:
- Automated testing and security audits
- Release pipeline
- Running CI checks locally

## Deployment

Ready to run in production? Check the [Phoenix deployment guides](https://hexdocs.pm/phoenix/deployment.html).
