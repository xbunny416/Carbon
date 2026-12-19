--!strict
-- GameStrings.csv must be well-formed and cover every key the game uses.
local fs = require("@lune/fs")
local csv = require("../../tools/csv")
local Roblox = require("../roblox")
local expect = require("../expect")

local Config = Roblox.require(Roblox.game.ReplicatedStorage.Shared.Config)

local CSV_PATH = "src/localization/GameStrings.csv"

local rows = csv.parse(fs.readFile(CSV_PATH))
local keys: { [string]: string } = {}
for index = 2, #rows do
	keys[rows[index][1]] = rows[index][2]
end

local function walk(dir: string, out: { string })
	for _, name in fs.readDir(dir) do
		local path = `{dir}/{name}`
		if fs.isDir(path) then
			walk(path, out)
		elseif string.sub(name, -5) == ".luau" then
			table.insert(out, path)
		end
	end
end

return {
	["the upload makes one add-or-update entry per CSV row and never a delete"] = function()
		local uploader = require("../../tools/localization")
		local entries = uploader.entries(rows)
		expect.equal(#entries, #rows - 1, "one entry per row after the header")
		local first = rows[2]
		expect.equal(entries[1].identifier.key, first[1], "key")
		expect.equal(entries[1].identifier.source, first[2], "source")
		expect.equal(entries[1].identifier.context, first[3], "context")
		expect.equal(entries[1].metadata.example, first[4], "example")
		for _, entry in entries do
			expect.truthy(entry.identifier.key ~= "" and entry.identifier.source ~= "", "key and source are set")
			expect.equal((entry :: any).delete, nil, "no delete flag")
		end
		expect.equal(#uploader.entries({ { "Key", "Source", "Context", "Example" }, { "", "No key", "", "" } }), 0)
	end,
	["the upload splits entries into ordered requests of at most the limit"] = function()
		local uploader = require("../../tools/localization")
		local entries = uploader.entries(rows)
		local batches = uploader.batches(entries, 7)
		expect.equal(#batches, math.ceil(#entries / 7), "request count")
		local total, previous = 0, nil
		for _, batch in batches do
			expect.truthy(#batch >= 1 and #batch <= 7, "batch size")
			for _, entry in batch do
				total += 1
				expect.truthy(entry == entries[total], "same entries in the same order")
			end
			previous = batch
		end
		expect.equal(total, #entries, "every entry once")
		expect.truthy(previous ~= nil, "at least one request")
		expect.equal(#uploader.batches(entries, 0), #entries, "a size below 1 means one entry per request")
	end,
	["every car has a name and a menu description"] = function()
		for id in Config.Cars.Models do
			expect.truthy(keys[`Car.{id}`] ~= nil, `Car.{id}`)
			expect.truthy(keys[`Car.{id}.Blurb`] ~= nil, `Car.{id}.Blurb`)
		end
	end,
	["header is Key,Source,Context,Example"] = function()
		expect.equal(table.concat(rows[1], ","), "Key,Source,Context,Example")
	end,
	["every row has 4 columns, a key and source text, and keys are unique"] = function()
		local seen: { [string]: boolean } = {}
		for index = 2, #rows do
			local row = rows[index]
			expect.equal(#row, 4, `row {index} columns`)
			expect.truthy(row[1] ~= "" and row[2] ~= "", `row {index} key/source`)
			expect.equal(seen[row[1]], nil, `duplicate key {row[1]}`)
			seen[row[1]] = true
		end
	end,
	["no hard-coded UI text: every Text / PlaceholderText / prompt text set in code comes from GameStrings"] = function()
		local files: { string } = {}
		walk("src", files)
		for _, path in files do
			local lineNumber = 0
			for line in string.gmatch(fs.readFile(path), "[^\n]+") do
				lineNumber += 1
				local code = string.gsub(line, "%-%-.*$", "")
				local field, value = string.match(code, '[%.%s](%a*Text)%s*=%s*"([^"]*)"')
				if field and value and string.find(value, "%a") then
					error(`{path}:{lineNumber} sets {field} to a hard-coded string: "{value}"`)
				end
			end
		end
	end,
	["strings with {n} placeholders have an example (translators see a filled-in line)"] = function()
		local missing: { string } = {}
		for index = 2, #rows do
			local row = rows[index]
			if string.find(row[2], "{%d+}") and (row[4] == nil or row[4] == "") then
				table.insert(missing, row[1])
			end
		end
		expect.equal(table.concat(missing, ", "), "", "keys without an Example")
	end,
	["every control has its string"] = function()
		for _, action in Config.Controls.Actions do
			expect.truthy(keys[`Controls.{action}`], `Controls.{action}`)
		end
	end,
	["every literal key used in code exists"] = function()
		local files: { string } = {}
		walk("src", files)
		for _, path in files do
			local source = fs.readFile(path)
			for key in string.gmatch(source, 'Localization%.format%(%s*"([^"]+)"') do
				expect.truthy(keys[key], `{path} uses missing key {key}`)
			end
			for key in string.gmatch(source, 'Net%.fire%w*%(%s*"Notify"[^"\n]*"([^"]+)"') do
				expect.truthy(keys[key], `{path} notifies with missing key {key}`)
			end
		end
	end,
}
