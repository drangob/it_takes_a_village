# It Takes a Village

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

- Elixir 1.14+
- Erlang/OTP 25+
- PostgreSQL
- Node.js (for asset compilation)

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

## Deployment

Ready to run in production? Check the [Phoenix deployment guides](https://hexdocs.pm/phoenix/deployment.html).
