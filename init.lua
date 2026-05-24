---@diagnostic disable:trailing-space
local lgi = require"lgi"
local Secret = lgi.require"Secret"
local cqueuesAvailable, cqueues = pcall(require, "cqueues")
---@cast cqueues cqueues

local Functor = require"Moonrise.Structure.Functor"
local Heartstrings = require"Moonrise.Cooperative.Heartstrings"

local function StoreTrampoline(Data, _, Result)
	Data.Wake(Secret.password_store_finish(Result))
end

local function LookupTrampoline(Data, _, Result)
	Data.Wake(Secret.password_lookup_finish(Result))
end

local Secrets; Secrets = {
	Schema = {
		Application = Secret.Schema(
			"Lua.Secrets.Application",
			Secret.SchemaFlags.NONE,
			{
				Application = Secret.SchemaAttributeType.STRING;
				Purpose = Secret.SchemaAttributeType.STRING;
			}
		);
	};
	
	CallbackStore = function(Label, Schema, Attributes, Collection, Contents, Callback)
		Secret.password_store(
			Schema, Attributes, 
			Collection or Secret.COLLECTION_DEFAULT, 
			Label, Contents,
			nil, Callback, nil
		)
	end;
	
	PoolStore = function(Label, Schema, Attributes, Collection, Contents)
		local Controller = Heartstrings.Pool.Current()
		assert(Controller, "Must be executed inside a Pool")
		local Wake = Controller:GenerateSignal()
		Secrets.CallbackStore(
			Label, 
			Schema, Attributes, 
			Collection, 
			Contents, 
			Functor(
				{
					Wake = Wake
				}, StoreTrampoline
			)
		)
		local Success, Error = Controller:Yield()
		return Success, Error
	end;
	
	QueueStore = function(Label, Schema, Attributes, Collection, Contents)
		assert(cqueues.running(), "Must be executed inside a cqueue")
		local Promise, Wake = Heartstrings.Queue.GeneratePromise()
		Secrets.CallbackStore(
			Label,
			Schema, Attributes,
			Collection,
			Contents,
			Functor(
				{
					Wake = Wake;
				}, StoreTrampoline
			)
		)
		local Success, Error = Promise()
		return Success, Error
	end;
	
	BlockingStore = function(Label, Schema, Attributes, Collection, Contents)
		local Success, Error = Secret.password_store_sync(
			Schema, Attributes,
			Collection or Secret.COLLECTION_DEFAULT,
			Label, Contents
		)
		return Success, Error
	end;
	
	Store = function(Label, Schema, Attributes, Collection, Contents, Callback)
		if Callback then
			Secrets.CallbackStore(Label, Schema, Attributes, Collection, Contents, Callback)
		else
			local Controller
			if cqueuesAvailable then
				Controller = cqueues.running()
			end
			local Success, Error
			if Controller == nil then
				if Heartstrings.Pool.Current() then
					Success, Error = Secrets.PoolStore(Label, Schema, Attributes, Collection, Contents)
				else
					Success, Error = Secrets.BlockingStore(Label, Schema, Attributes, Collection, Contents)
				end
			else
				Success, Error = Secrets.QueueStore(Label, Schema, Attributes, Collection, Contents)
			end
			return Success, Error
		end
	end;

	CallbackLookup = function(Schema, Attributes, Callback)
		Secret.password_lookup(
			Schema, Attributes, 
			nil, Callback, nil
		)
	end;
	
	PoolLookup = function(Schema, Attributes)
		local Controller = Heartstrings.Pool.Current()
		assert(Controller, "Must be executed inside a Pool")
		local Wake = Controller:GenerateSignal()
		Secrets.CallbackLookup(
			Schema, Attributes, 
			Functor(
				{
					Wake = Wake
				}, LookupTrampoline
			)
		)
		local Contents, Error = Controller:Yield()
		return Contents, Error
	end;
	
	QueueLookup = function(Schema, Attributes)
		assert(cqueues.running(), "Must be executed inside a cqueue")
		local Promise, Wake = Heartstrings.Queue.GeneratePromise()
		Secrets.CallbackLookup(
			Schema, Attributes,
			Functor(
				{
					Wake = Wake;
				}, LookupTrampoline
			)
		)
		local Contents, Error = Promise()
		return Contents, Error
	end;
	
	BlockingLookup = function(Schema, Attributes)
		local Contents, Error = Secret.password_lookup_sync(Schema, Attributes)
		return Contents, Error
	end;
	
	Lookup = function(Schema, Attributes, Callback)
		if Callback then
			Secrets.CallbackLookup(Schema, Attributes, Callback)
		else
			local Controller
			if cqueuesAvailable then
				Controller = cqueues.running()
			end
			local Contents, Error
			if Controller == nil then
				if Heartstrings.Pool.Current() then
					Contents, Error = Secrets.PoolLookup(Schema, Attributes)
				else
					Contents, Error = Secrets.BlockingLookup(Schema, Attributes)
				end
			else
				Contents, Error = Secrets.QueueLookup(Schema, Attributes)
			end
			return Contents, Error
		end
	end;
}; return Secrets
