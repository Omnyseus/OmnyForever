-- Run from the Module folder:  luajit tests/run.lua  (or test.ps1 at the repo root for everything)
package.path = "./tests/?.lua;" .. package.path
local H = require("harness")
dofile("tests/table_spec.lua")
dofile("tests/money_spec.lua")
dofile("tests/verdict_spec.lua")
dofile("tests/lines_spec.lua")
dofile("tests/appraise_spec.lua")
H.finish()
