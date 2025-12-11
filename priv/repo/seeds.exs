# Script for populating the database. You can run it as:
#
#     mix run priv/repo/seeds.exs
#
# Inside the script, you can read and write to any of your
# repositories directly:
#
#     ItTakesAVillage.Repo.insert!(%ItTakesAVillage.SomeSchema{})
#
# We recommend using the bang functions (`insert!`, `update!`
# and so on) as they will fail if something goes wrong.

alias ItTakesAVillage.Repo
alias ItTakesAVillage.Names.Name

# Common baby names
names = [
  # Male names
  {"Oliver", :male},
  {"Noah", :male},
  {"Leo", :male},
  {"Oscar", :male},
  {"Henry", :male},
  {"William", :male},
  {"Jack", :male},
  {"Liam", :male},
  {"Thomas", :male},
  {"James", :male},
  {"George", :male},
  {"Arthur", :male},
  {"Charlie", :male},
  {"Lucas", :male},
  {"Theo", :male},
  {"Ethan", :male},
  {"Alexander", :male},
  {"Sebastian", :male},

  # Female names
  {"Olivia", :female},
  {"Amelia", :female},
  {"Charlotte", :female},
  {"Isla", :female},
  {"Ava", :female},
  {"Mia", :female},
  {"Sophia", :female},
  {"Grace", :female},
  {"Lily", :female},
  {"Emily", :female},
  {"Ella", :female},
  {"Chloe", :female},
  {"Isabella", :female},
  {"Freya", :female},
  {"Sophie", :female},
  {"Harper", :female},
  {"Evelyn", :female},
  {"Aria", :female},

  # Neutral names
  {"Riley", :neutral},
  {"Jordan", :neutral},
  {"Quinn", :neutral},
  {"Avery", :neutral},
  {"Rowan", :neutral},
  {"Morgan", :neutral},
  {"Sage", :neutral},
  {"River", :neutral},
  {"Phoenix", :neutral},
  {"Finley", :neutral},
  {"Blake", :neutral},
  {"Cameron", :neutral},
  {"Eden", :neutral},
  {"Reese", :neutral}
]

for {name, gender} <- names do
  Repo.insert!(
    %Name{name: name, gender: gender},
    on_conflict: :nothing
  )
end

IO.puts("Seeded #{length(names)} baby names")
