-- Run from the Module folder:  luajit tests/run.lua  (or test.ps1 at the repo root for everything)
package.path = "./tests/?.lua;" .. package.path
local H = require("harness")
dofile("tests/entries_spec.lua")
dofile("tests/messages_spec.lua")
dofile("tests/status_spec.lua")
H.finish()
