-- Run from the Core folder:  luajit tests/run.lua  (or test.ps1 at the repo root for everything)
package.path = "./tests/?.lua;" .. package.path
local H = require("harness")
dofile("tests/core_spec.lua")
dofile("tests/registry_spec.lua")
dofile("tests/status_spec.lua")
dofile("tests/position_spec.lua")
H.finish()
