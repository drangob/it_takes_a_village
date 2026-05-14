# It Takes a Village

![CI](https://github.com/drangob/it_takes_a_village/workflows/CI/badge.svg)
![Release](https://github.com/drangob/it_takes_a_village/workflows/Release/badge.svg)

A web app for narrowing down a baby name with the people around you.

The point is to get a barometer, not to hand the decision over. Parents start a family, invite the people whose input they actually want via a shareable link, and gather everyone's reactions in one place. You end up with a clearer picture of where the group lands on each name; the parents still make the call.

## What it does

- **Rate names**: everyone in the family scores candidate names. Parents can add new ones to the pool whenever a fresh idea comes up.
- **Build a shortlist**: names with enough family support surface automatically. Filter by group, gender, or just search.
- **Fine-tune the order (parents only)**: once the shortlist is there, the two parents settle the ranking between themselves through head-to-head matchups. The wider family doesn't see this part.
- **See where you agree**: a "Together" view shows how aligned the two parents are on the final order.
- **Watch it happen live**: the app runs on Phoenix LiveView, so a new rating shows up on everyone else's screen straight away. You can sit in the same room as the people you've invited and see the answers roll in as they tap.

Auth uses Clerk. Invitations are link-based with per-group tokens.

## Getting started

You'll need the versions pinned in `.tool-versions`:

- Elixir 1.19 (OTP 28)
- Node.js 25
- PostgreSQL

Then:

```bash
mix setup
cp .env.example .env  # fill in Clerk keys + database creds
mix phx.server
```

The app runs at <http://localhost:4000>.

## Day-to-day

- `mix test`: run the test suite
- `mix format`: format code
- `mix precommit`: what CI runs (compile with warnings as errors, prune deps, format, test)
- `iex -S mix phx.server`: server with an IEx shell

## More docs

- [CONTRIBUTING.md](.github/CONTRIBUTING.md): workflow and PR process
- [CI.md](.github/CI.md): pipeline details

## License

GNU Affero General Public License v3.0 or later. See [LICENSE](LICENSE).
