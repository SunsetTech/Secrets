local cqueuesAvailable, cqueues = pcall(require, "cqueues")
local lgi = require"lgi"
local GLib = lgi.require"GLib"
local Secret = lgi.require"Secret"

local GLibLink = require"GLibLink"
local Test = require"Moonrise.Test"
local Heartstrings = require"Moonrise.Cooperative.Heartstrings"
local Secrets = require"Secrets"

local Schema = Secret.Schema(
	"Lua.Roses.AppSecret",
	Secret.SchemaFlags.NONE,
	{
		App = Secret.SchemaAttributeType.STRING;
		Purpose = Secret.SchemaAttributeType.STRING;
	}
)

local TestSecret = "Hello World!"

local luvSource = GLibLink.Hearts.Source
--[[local cqueue = cqueues.new()
local cqueuesSource = GLibLink.Lines.New(cqueue)]]

local MainLoop = GLib.MainLoop(GLib.MainContext.default(), false)

local function Pump()
	GLib.MainContext.iteration(GLib.MainContext.default(), true)
end

--luvSource.base:attach()
--cqueuesSource.base:attach()

return Test.Series(
	"Secrets", {
		Test.Series(
			"Pool", {
				Test.Passes(
					"Store", function(Output)
						local Controller = Heartstrings.Pool()
						local Success, Error
						Controller:Wrap(
							function()
								Success, Error = Secrets.Store(
									"Secrets.Test Test Secret",
									Schema, {
										App = "Lua.Secrets.Test.Pool";
										Purpose = "Testing";
									}, Secret.COLLECTION_DEFAULT,
									TestSecret
								)
							end
						)
						repeat
							Controller:Step(Pump)
						until Success or Error
						return Success and (Error == nil), Error
					end
				);
				Test.Passes(
					"Lookup", function(Output)
						local Controller = Heartstrings.Pool()
						local Secret, Error
						Controller:Wrap(
							function()
								Secret, Error = Secrets.Lookup(
									Schema, {
										App = "Lua.Secrets.Tests.Pool";
										Purpose = "Testing";
									}
								)
							end
						)
						Controller:Loop(Pump)
						return (Secret == TestSecret) and (Error == nil), Error
					end
				);
			}
		);
		Test.Series(
			"Queue", {
				Test.Passes(
					"Store", function(Output)
						local Controller = cqueues.new()
						local Success, Error
						Controller:wrap(
							function()
								Success, Error = Secrets.Store(
									"Secrets.Test Test Secret",
									Schema, {
										App = "Lua.Secrets.Tests.Queue";
										Purpose = "Testing";
									}, Secret.COLLECTION_DEFAULT,
									TestSecret
								)
							end
						)
						repeat
							Controller:step(0)
							if not Controller:empty() then
								Pump()
							end
						until Controller:empty()
						return Success and (Error == nil), Error
					end
				);
				Test.Passes(
					"Lookup", function(Output)
						local Controller = cqueues.new()
						local Secret, Error
						Controller:wrap(
							function()
								Secret, Error = Secrets.Lookup(
									Schema, {
										App = "Lua.Secrets.Tests.Queue";
										Purpose = "Testing";
									}
								)
							end
						)
						repeat
							Controller:step(0)
							if not Controller:empty() then
								Pump()
							end
						until Controller:empty()
						return (Secret == TestSecret) and (Error == nil), Error
					end
				);
			}
		);
		Test.Series(
			"Blocking", {
				Test.Passes(
					"Store", function(Output)
						local Success, Error = Secrets.Store(
							"Secrets.Test Test Secret",
							Schema, {
								App = "Lua.Secrets.Tests.Blocking";
								Purpose = "Testing";
							}, Secret.COLLECTION_DEFAULT,
							TestSecret
						)
						return Success and (Error == nil), Error
					end
				);
				Test.Passes(
					"Lookup", function(Output)
						local Secret, Error = Secrets.Lookup(
							Schema, {
								App = "Lua.Secrets.Tests.Blocking";
								Purpose = "Testing";
							}
						)
						return (Secret == TestSecret) and (Error == nil), Error
					end
				);
			}
		);
	}
)
