-- Run from the Module folder:  luajit tests/run.lua  (or test.ps1 at the repo root for everything)
package.path = "./tests/?.lua;" .. package.path
local H = require("harness")
dofile("tests/session_spec.lua")
dofile("tests/sessions_spec.lua")
dofile("tests/money_text_spec.lua")
dofile("tests/format_spec.lua")
dofile("tests/ledger_spec.lua")
H.finish()
