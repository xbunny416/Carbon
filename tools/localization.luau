--!strict
--[[
	The pure part of the localization upload (tools/upload-localization): turns the rows of GameStrings.csv into the
	entries Roblox's localization-table API takes, and splits them into requests. Same column meaning as the
	Creator Hub CSV upload: Key, Source, Context, Example. It only ever adds or updates entries — it never sends a delete.
]]
export type Entry = {
	identifier: { key: string, source: string, context: string },
	metadata: { example: string },
}

local Localization = {}

-- One entry per CSV row after the header; rows without a key or source text are skipped.
function Localization.entries(rows: { { string } }): { Entry }
	local entries: { Entry } = {}
	for index = 2, #rows do
		local row = rows[index]
		if row[1] ~= nil and row[1] ~= "" and row[2] ~= nil and row[2] ~= "" then
			table.insert(entries, {
				identifier = { key = row[1], source = row[2], context = row[3] or "" },
				metadata = { example = row[4] or "" },
			})
		end
	end
	return entries
end

-- The entries in order, in lists of at most `size` (one list per request).
function Localization.batches(entries: { Entry }, size: number): { { Entry } }
	local batches: { { Entry } } = {}
	local step = math.max(1, math.floor(size))
	for first = 1, #entries, step do
		local batch: { Entry } = {}
		for index = first, math.min(first + step - 1, #entries) do
			table.insert(batch, entries[index])
		end
		table.insert(batches, batch)
	end
	return batches
end

return Localization
