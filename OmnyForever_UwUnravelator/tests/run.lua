-- Run from the Module folder:  luajit tests/run.lua  (or test.ps1 at the repo root for everything)
package.path = "./tests/?.lua;" .. package.path
local H = require("harness")
dofile("tests/money_spec.lua")
dofile("tests/breakdown_spec.lua")
dofile("tests/breakdown_text_spec.lua")
dofile("tests/craft_choices_spec.lua")
H.finish()
