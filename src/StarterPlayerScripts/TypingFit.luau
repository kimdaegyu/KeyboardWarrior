--!strict
-- Measures one line and picks the largest size that fits. Shared by the match and practice prompts.

local TextService = game:GetService("TextService")

local TypingLayout = require(game:GetService("ReplicatedStorage").Shared.TypingLayout)

local TypingFit = {}

TypingFit.Mismatch = Color3.fromRGB(198, 40, 40)

local cache: {[string]: number} = {}

function TypingFit.width(text: string, font: Enum.Font, size: number): number
	if text == "" or size <= 0 then
		return 0
	end
	local key = text .. "\0" .. font.Name .. "\0" .. tostring(size)
	local cached = cache[key]
	if cached ~= nil then
		return cached
	end
	local width = TextService:GetTextSize(text, size, font, Vector2.new(100000, size + 32)).X
	cache[key] = width
	return width
end

function TypingFit.size(text: string, font: Enum.Font, limit: number, preferred: number, minimum: number): number
	return TypingLayout.fitTextSize(function(textSize: number)
		return TypingFit.width(text, font, textSize)
	end, limit, preferred, minimum)
end

function TypingFit.apply(label: TextLabel | TextButton, width: number, preferred: number, minimum: number)
	local limit = math.max(1, width - 16)
	label.TextWrapped = false
	label.TextTruncate = Enum.TextTruncate.None
	label.TextSize = TypingFit.size(label.Text, label.Font, limit, preferred, minimum)
end

return TypingFit
