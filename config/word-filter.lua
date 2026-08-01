--[[
  NEX.dev Garages — word filter for player-entered text.

  Checked server-side on:
    - vehicle nicknames (rename)
    - impound reasons
    - private / custom garage names
    - admin plate changes

  Matching is case-insensitive and also catches compact spellings
  (spaces/symbols stripped) and common leet substitutions (1=i, 3=e, etc.).

  Restart nexdev_garages after editing this file.
]]

Nex.Config.WordFilter = {
  enabled = true,
  words = {
    "faggot",
    "fag",
    "fagot",
    "faggots",
    "nigger",
    "niggers",
    "n1gger",
    "n1ggers",
    "n1gger",
    "n1gg3rs",
    "n1gg3r",
    -- Add your server's blocked words below (one per line):
    -- "example",
  },
}
