-- Run from the Module folder:  luajit tests/run.lua  (or test.ps1 at the repo root for everything)
package.path = "./tests/?.lua;" .. package.path
local H = require("harness")
dofile("tests/core_spec.lua")
dofile("tests/boss_book_spec.lua")
dofile("tests/reminder_spec.lua")
dofile("tests/fold_spec.lua")
H.finish()
