--!strict
--[[
	Uploads src/localization/GameStrings.csv to the game's Roblox localization table through Open Cloud, so nobody has to
	do it by hand in the Creator Dashboard after adding strings. It adds or updates entries only: it never deletes.
	  lune run tools/upload-localization -- --dry-run    (prints what it would send; needs nothing)
	  lune run tools/upload-localization                 (needs the two environment variables below)

	ROBLOX_API_KEY         an Open Cloud API key with the legacy-universe:manage permission
	                       (https://create.roblox.com/dashboard/credentials)
	LOCALIZATION_TABLE_ID  the table's id (a GUID) for the game
	In CI this runs from .github/workflows/localization.yml when the CSV changes on main, using the same two names as
	repository secrets (it does nothing while they are not set).
	The API is marked Experimental by Roblox: if a run fails, the message printed is Roblox's own.
]]
local fs = require("@lune/fs")
local net = require("@lune/net")
local process = require("@lune/process")
local serde = require("@lune/serde")
local task = require("@lune/task")

local csv = require("./csv")
local Localization = require("./localization")

local CSV_PATH = "src/localization/GameStrings.csv"
-- LOCALIZATION_API_BASE only exists so the script can be tried against a fake server.
local BASE = process.env.LOCALIZATION_API_BASE
	or "https://apis.roblox.com/legacy-localization-tables/v1/localization-table"
local DEFAULT_BATCH = 50 -- used when Roblox's own limit can't be read
local PAUSE = 0.7 -- seconds between requests (the limit is 100 a minute)

local function fail(message: string): never
	print(message)
	process.exit(1)
end

-- Entries per request: the table API's own limit when it can be read, else a small default.
local function batchSize(apiKey: string): number
	local ok, response =
		pcall(net.request, { url = `{BASE}/limits`, method = "GET", headers = { ["x-api-key"] = apiKey } })
	if ok and response.ok then
		local decoded, data = pcall(serde.decode, "json", response.body)
		local limits = if decoded and type(data) == "table" then (data :: any).tableOperationLimits else nil
		local limit = if type(limits) == "table" then limits.maxEntriesPerUpdate else nil
		if type(limit) == "number" and limit > 0 then
			return limit
		end
	end
	return DEFAULT_BATCH
end

local dryRun = false
for _, argument in process.args do
	if argument == "--dry-run" then
		dryRun = true
	end
end

local entries = Localization.entries(csv.parse(fs.readFile(CSV_PATH)))
if #entries == 0 then
	fail(`No strings found in {CSV_PATH}.`)
end

if dryRun then
	local batches = Localization.batches(entries, DEFAULT_BATCH)
	print(`Dry run: {#entries} strings from {CSV_PATH}, {#batches} request(s) of up to {DEFAULT_BATCH}.`)
	print(`First entry: {serde.encode("json", entries[1])}`)
	print(`Would PATCH {BASE}/tables/<LOCALIZATION_TABLE_ID> (add / update only, no deletes).`)
	return
end

local apiKey = process.env.ROBLOX_API_KEY
local tableId = process.env.LOCALIZATION_TABLE_ID
if not apiKey or apiKey == "" or not tableId or tableId == "" then
	fail("Set ROBLOX_API_KEY and LOCALIZATION_TABLE_ID first (see the top of tools/upload-localization.luau).")
end

local batches = Localization.batches(entries, batchSize(apiKey))
local failed = 0
for number, batch in batches do
	local response = net.request({
		url = `{BASE}/tables/{tableId}`,
		method = "PATCH",
		headers = { ["x-api-key"] = apiKey, ["Content-Type"] = "application/json" },
		body = serde.encode("json", { entries = batch }),
	})
	if not response.ok then
		fail(`Request {number}/{#batches} failed: HTTP {response.statusCode} {string.sub(response.body, 1, 400)}`)
	end
	local rejected = 0
	local decoded, data = pcall(serde.decode, "json", response.body)
	local problems = if decoded and type(data) == "table" then (data :: any).failedEntriesAndTranslations else nil
	if type(problems) == "table" then
		for _, problem in problems do
			rejected += 1
			local key = if problem.identifier then problem.identifier.key else "?"
			local message = if problem.error then problem.error.errorMessage else "unknown error"
			print(`  rejected {key}: {message}`)
		end
	end
	failed += rejected
	print(`Request {number}/{#batches}: {#batch - rejected} sent, {rejected} rejected.`)
	if number < #batches then
		task.wait(PAUSE)
	end
end

if failed > 0 then
	fail(`{failed} string(s) were rejected.`)
end
print(`Uploaded {#entries} strings to the localization table.`)
