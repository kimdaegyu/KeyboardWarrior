--!strict
local SoundManager = require(script.Parent.SoundManager)
-- Shared typing screen. The physical keyboard and the touch keys share one buffer.
-- English mode consumes Latin keys so an OS keyboard and Hangul composition never enter the buffer.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Layout = require(script.Parent.Layout)
local TypingFit = require(script.Parent.TypingFit)
local Workspace = game:GetService("Workspace")

local constants = require(ReplicatedStorage.Shared.IngameConstants)
local Localization = require(ReplicatedStorage.Shared.Localization)
local MatchCountdown = require(ReplicatedStorage.Shared.MatchCountdown)
local MatchDoubleAlert = require(ReplicatedStorage.Shared.MatchDoubleAlert)
local QuestionRules = require(ReplicatedStorage.Shared.QuestionRules)
local TypingLayout = require(ReplicatedStorage.Shared.TypingLayout)
local UiChrome = require(ReplicatedStorage.Shared.UiChrome)
local MatchCamera = require(script.Parent.MatchCamera)
local SettingsState = require(script.Parent.SettingsState)
local TypingPad = require(script.Parent.TypingPad)

local TypingScreen = {}
local doubleHeardMatch = 0

local function formatTime(seconds: number): string
	local shown = math.max(0, math.ceil(seconds - 1e-4))
	local minutes = math.floor(shown / 60)
	local remainder = shown % 60
	return string.format("%d:%02d", minutes, remainder)
end

function TypingScreen.bind(root: Frame): () -> ()
	local request = ReplicatedStorage:WaitForChild("QuestionRequest")
	local submit = ReplicatedStorage:WaitForChild("QuestionSubmit")
	local feedback = ReplicatedStorage:WaitForChild("QuestionFeedback")
	local scoreRequest = ReplicatedStorage:WaitForChild("ScoreRequest")
	local scoreState = ReplicatedStorage:WaitForChild("ScoreState")
	local leaveMatch = ReplicatedStorage:WaitForChild("MatchLeave")
	assert(request:IsA("RemoteEvent") and submit:IsA("RemoteEvent") and feedback:IsA("RemoteEvent"))
	assert(scoreRequest:IsA("RemoteEvent") and scoreState:IsA("RemoteEvent") and leaveMatch:IsA("RemoteEvent"))

	local screen = Instance.new("Frame")
	screen.Name = "TypingScreen"
	screen.Size = UDim2.fromScale(1, 1)
	screen.BackgroundColor3 = Color3.fromRGB(12, 8, 24)
	screen.BackgroundTransparency = 1
	screen.BorderSizePixel = 0
	screen.Visible = false
	screen.Active = false
	screen.ZIndex = 4
	screen.Parent = root

	local column = Instance.new("Frame")
	column.Name = "Prompt"
	column.BackgroundTransparency = 1
	column.ZIndex = 5
	column.Parent = screen

	local leaveButton = Instance.new("TextButton")
	leaveButton.Name = "Leave"
	leaveButton.Text = ""
	leaveButton.AutoButtonColor = false
	leaveButton.ZIndex = 6
	leaveButton.Parent = column
	UiChrome.paint(leaveButton, "panel")
	local leaveIcon = UiChrome.icon(leaveButton, 10078)
	leaveIcon.AnchorPoint = Vector2.new(0.5, 0.5)
	leaveIcon.Position = UDim2.fromScale(0.5, 0.5)

	local timeLabel = Instance.new("Frame")
	timeLabel.Name = "Time"
	timeLabel.BackgroundColor3 = UiChrome.White
	timeLabel.BackgroundTransparency = 0.2
	timeLabel.BorderSizePixel = 0
	timeLabel.ClipsDescendants = true
	timeLabel.ZIndex = 6
	UiChrome.round(timeLabel)
	timeLabel.Parent = column
	local timeGroup = Instance.new("Frame")
	timeGroup.Name = "TimeGroup"
	timeGroup.BackgroundTransparency = 1
	timeGroup.AnchorPoint = Vector2.new(0.5, 0.5)
	timeGroup.Position = UDim2.fromScale(0.5, 0.5)
	timeGroup.AutomaticSize = Enum.AutomaticSize.X
	timeGroup.Size = UDim2.new(0, 0, 1, 0)
	timeGroup.ZIndex = 7
	timeGroup.Parent = timeLabel
	local timeLayout = Instance.new("UIListLayout")
	timeLayout.FillDirection = Enum.FillDirection.Horizontal
	timeLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	timeLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	timeLayout.Padding = UDim.new(0, 4)
	timeLayout.SortOrder = Enum.SortOrder.LayoutOrder
	timeLayout.Parent = timeGroup
	local timeValue = Instance.new("TextLabel")
	timeValue.Name = "TimeValue"
	timeValue.BackgroundTransparency = 1
	timeValue.Font = Enum.Font.GothamMedium
	timeValue.TextColor3 = UiChrome.Navy
	timeValue.TextXAlignment = Enum.TextXAlignment.Center
	timeValue.TextYAlignment = Enum.TextYAlignment.Center
	timeValue.TextScaled = false
	timeValue.AutomaticSize = Enum.AutomaticSize.X
	timeValue.Size = UDim2.new(0, 0, 1, 0)
	timeValue.LayoutOrder = 1
	timeValue.ZIndex = 7
	timeValue.Parent = timeGroup
	local doubleMark = Instance.new("TextLabel")
	doubleMark.Name = "DoubleTime"
	doubleMark.BackgroundTransparency = 1
	doubleMark.Font = Enum.Font.GothamBold
	doubleMark.TextColor3 = Color3.fromRGB(198, 40, 40)
	doubleMark.TextXAlignment = Enum.TextXAlignment.Center
	doubleMark.TextYAlignment = Enum.TextYAlignment.Center
	doubleMark.TextScaled = false
	doubleMark.AutomaticSize = Enum.AutomaticSize.X
	doubleMark.Size = UDim2.new(0, 0, 1, 0)
	doubleMark.Visible = false
	doubleMark.LayoutOrder = 2
	doubleMark.ZIndex = 7
	doubleMark.Parent = timeGroup

	local scoreLabel = Instance.new("TextLabel")
	scoreLabel.Name = "MyScore"
	scoreLabel.BackgroundColor3 = UiChrome.White
	scoreLabel.BackgroundTransparency = 0.2
	scoreLabel.Font = Enum.Font.GothamMedium
	scoreLabel.TextColor3 = UiChrome.Navy
	scoreLabel.TextXAlignment = Enum.TextXAlignment.Center
	scoreLabel.TextYAlignment = Enum.TextYAlignment.Center
	scoreLabel.Text = ""
	scoreLabel.TextWrapped = false
	scoreLabel.TextTruncate = Enum.TextTruncate.None
	scoreLabel.ZIndex = 6
	UiChrome.round(scoreLabel)
	scoreLabel.Parent = column

	local rankButton = Instance.new("TextButton")
	rankButton.Name = "MyRank"
	rankButton.BackgroundColor3 = UiChrome.White
	rankButton.BackgroundTransparency = 0.2
	rankButton.AutoButtonColor = false
	rankButton.Font = Enum.Font.GothamMedium
	rankButton.TextColor3 = UiChrome.Navy
	rankButton.TextXAlignment = Enum.TextXAlignment.Center
	rankButton.TextYAlignment = Enum.TextYAlignment.Center
	rankButton.Text = ""
	rankButton.TextWrapped = false
	rankButton.TextTruncate = Enum.TextTruncate.None
	rankButton.ZIndex = 6
	UiChrome.round(rankButton)
	rankButton.Parent = column

	local questionPanel = Instance.new("ImageLabel")
	questionPanel.Name = "Question"
	questionPanel.BackgroundColor3 = UiChrome.White
	questionPanel.BorderSizePixel = 0
	questionPanel.ZIndex = 6
	questionPanel.Parent = column
	UiChrome.paint(questionPanel, "panel")
	questionPanel.BackgroundTransparency = 0.1

	local questionText = Instance.new("TextLabel")
	questionText.Name = "PromptText"
	questionText.BackgroundTransparency = 1
	questionText.Position = UDim2.fromOffset(8, 6)
	questionText.Size = UDim2.new(1, -16, 1, -12)
	questionText.Font = Enum.Font.GothamMedium
	questionText.TextColor3 = UiChrome.Navy
	questionText.TextWrapped = false
	questionText.TextTruncate = Enum.TextTruncate.None
	questionText.TextXAlignment = Enum.TextXAlignment.Center
	questionText.TextYAlignment = Enum.TextYAlignment.Center
	questionText.Text = ""
	questionText.ZIndex = 7
	questionText.Parent = questionPanel

	local glossLabel = Instance.new("TextLabel")
	glossLabel.Name = "Gloss"
	glossLabel.BackgroundTransparency = 1
	glossLabel.Font = Enum.Font.Gotham
	glossLabel.TextColor3 = UiChrome.Navy
	glossLabel.TextWrapped = false
	glossLabel.TextTruncate = Enum.TextTruncate.None
	glossLabel.TextXAlignment = Enum.TextXAlignment.Center
	glossLabel.TextYAlignment = Enum.TextYAlignment.Center
	glossLabel.Text = ""
	glossLabel.Visible = false
	glossLabel.ZIndex = 7
	glossLabel.Parent = questionPanel

	local pointsLabel = Instance.new("TextLabel")
	pointsLabel.Name = "Points"
	pointsLabel.BackgroundTransparency = 1
	pointsLabel.Font = Enum.Font.GothamBold
	pointsLabel.TextColor3 = Color3.fromRGB(255, 214, 102)
	pointsLabel.TextWrapped = false
	pointsLabel.TextTruncate = Enum.TextTruncate.None
	pointsLabel.TextXAlignment = Enum.TextXAlignment.Right
	pointsLabel.TextYAlignment = Enum.TextYAlignment.Center
	pointsLabel.Text = ""
	pointsLabel.ZIndex = 8
	pointsLabel.Parent = questionPanel

	local rankPanel = Instance.new("ImageLabel")
	rankPanel.Name = "Ranks"
	rankPanel.BackgroundColor3 = UiChrome.White
	rankPanel.BorderSizePixel = 0
	rankPanel.ZIndex = 9
	rankPanel.Visible = false
	rankPanel.Parent = screen
	UiChrome.paint(rankPanel, "panel")

	local rankList = Instance.new("ScrollingFrame")
	rankList.Name = "Rows"
	rankList.BackgroundTransparency = 1
	rankList.BorderSizePixel = 0
	rankList.ScrollBarThickness = 4
	rankList.ScrollingDirection = Enum.ScrollingDirection.Y
	rankList.CanvasSize = UDim2.new()
	rankList.ZIndex = 7
	rankList.Parent = rankPanel

	local inputLabel = Instance.new("TextLabel")
	inputLabel.Name = "Input"
	inputLabel.BackgroundColor3 = UiChrome.White
	inputLabel.BackgroundTransparency = 0.2
	inputLabel.Font = Enum.Font.GothamMedium
	inputLabel.TextXAlignment = Enum.TextXAlignment.Center
	inputLabel.TextYAlignment = Enum.TextYAlignment.Center
	inputLabel.Text = ""
	inputLabel.ClipsDescendants = true
	inputLabel.TextTruncate = Enum.TextTruncate.None
	inputLabel.ZIndex = 6
	UiChrome.round(inputLabel)
	inputLabel.Parent = column
	local inputText = Instance.new("TextLabel")
	inputText.Name = "Value"
	inputText.BackgroundTransparency = 1
	inputText.Font = Enum.Font.GothamMedium
	inputText.TextColor3 = UiChrome.Navy
	inputText.TextXAlignment = Enum.TextXAlignment.Left
	inputText.TextYAlignment = Enum.TextYAlignment.Center
	inputText.TextWrapped = false
	inputText.TextTruncate = Enum.TextTruncate.None
	inputText.Text = ""
	inputText.ZIndex = 7
	inputText.Parent = inputLabel

	local IVORY = Color3.fromRGB(244, 232, 208)
	local CURL = Color3.fromRGB(214, 186, 140)
	local CURL_EDGE = Color3.fromRGB(166, 128, 82)
	local INK = Color3.fromRGB(92, 58, 28)
	local CURL_WIDTH = 28

	local cover = Instance.new("Frame")
	cover.Name = "Countdown"
	cover.BackgroundTransparency = 1
	cover.BorderSizePixel = 0
	cover.Size = UDim2.fromScale(1, 1)
	cover.Visible = false
	cover.Active = true
	cover.ZIndex = 20
	cover.Parent = column

	local function parchmentHalf(name: string, side: string): Frame
		local panel = Instance.new("Frame")
		panel.Name = name
		panel.BackgroundColor3 = IVORY
		panel.BorderSizePixel = 0
		panel.Size = UDim2.fromScale(0.5, 1)
		panel.ZIndex = 20
		panel.Parent = cover
		local curl = Instance.new("Frame")
		curl.Name = "Curl"
		curl.BackgroundColor3 = CURL
		curl.BorderSizePixel = 0
		curl.Size = UDim2.new(0, CURL_WIDTH, 1, 0)
		curl.Position = if side == "left" then UDim2.fromOffset(0, 0) else UDim2.new(1, -CURL_WIDTH, 0, 0)
		curl.ZIndex = 21
		curl.Parent = panel
		local lip = Instance.new("Frame")
		lip.Name = "Lip"
		lip.BackgroundColor3 = CURL_EDGE
		lip.BorderSizePixel = 0
		lip.Size = UDim2.new(0, 10, 1, 0)
		lip.Position = if side == "left" then UDim2.fromOffset(0, 0) else UDim2.new(1, -10, 0, 0)
		lip.ZIndex = 22
		lip.Parent = curl
		return panel
	end

	local leftHalf = parchmentHalf("Left", "left")
	local rightHalf = parchmentHalf("Right", "right")
	rightHalf.Position = UDim2.fromScale(0.5, 0)

	local countLabel = Instance.new("TextLabel")
	countLabel.Name = "Count"
	countLabel.BackgroundTransparency = 1
	countLabel.AnchorPoint = Vector2.new(0.5, 0.5)
	countLabel.Position = UDim2.fromScale(0.5, 0.5)
	countLabel.Size = UDim2.fromScale(0.46, 0.46)
	countLabel.Font = Enum.Font.GothamBold
	countLabel.TextColor3 = INK
	countLabel.TextScaled = true
	countLabel.Text = ""
	countLabel.ZIndex = 24
	countLabel.Parent = cover
	local countScale = Instance.new("UIScale")
	countScale.Parent = countLabel

	local session: QuestionRules.ClientSession? = nil
	local buffer = ""
	local locked = false
	local echo = ""
	local sentMark = ""
	local open = false
	local trackingId = 0
	local askedAt = 0
	local cuedMatch = 0
	local cuedDigit: {[number]: boolean} = {}
	local matchMusicStarted = false
	local matchStartHeard = false
	local shownDigit: number? = nil
	local digitShownAt = 0
	local lastReason: string? = nil
	local standings: {QuestionRules.Standing} = {}
	local rankNames: {[number]: string} = {}
	local rankLanguages: {[number]: string} = {}
	local lastPlayId = 0
	local ranksOpen = false
	local pendingLeaveId = 0
	local compactRanks = false
	local lastQuestionHeight = 0
	local lastTextSize = 28
	local statusWidth = { time = 0, score = 0, rank = 0 }
	local statusPreferred = 14
	local inputBox = { width = 0, height = 0, preferred = 14 }

	local function fitStatus()
		if statusWidth.time <= 0 then
			return
		end
		local preferred = statusPreferred
		local limit = math.max(1, statusWidth.time - 16)
		local size = TypingLayout.fitTextSize(function(textSize: number)
			local extra = if doubleMark.Visible and doubleMark.Text ~= "" then TypingFit.width(doubleMark.Text, doubleMark.Font, textSize * 2) + 4 else 0
			return TypingFit.width(timeValue.Text, timeValue.Font, textSize) + extra
		end, limit, preferred, 1)
		timeValue.TextSize = size
		doubleMark.TextSize = size * 2
		TypingFit.apply(scoreLabel, statusWidth.score, preferred, 1)
		TypingFit.apply(rankButton, statusWidth.rank, preferred, 1)
	end

	local function placeInputText()
		if inputBox.width <= 0 then
			return
		end
		local view = math.max(1, inputBox.width - 16)
		local size = TypingFit.size(inputText.Text, inputText.Font, view, inputBox.preferred, TypingLayout.MinReadable)
		local measured = TypingFit.width(inputText.Text, inputText.Font, size)
		inputText.TextSize = size
		inputText.Size = UDim2.fromOffset(math.max(1, measured), inputBox.height)
		inputText.Position = UDim2.fromOffset(8 + TypingLayout.lineOffset(measured, view), 0)
	end

	local function paintInput(answer: string, shown: boolean)
		if not shown then
			inputText.Text = ""
			inputText.TextTransparency = 0
			inputText.TextColor3 = UiChrome.Navy
			placeInputText()
			return
		end
		local placeholder = buffer == ""
		inputText.Text = if placeholder then Localization.getText("Match.TypeHere") else buffer
		inputText.TextTransparency = if placeholder then 0.35 else 0
		local warn = (not placeholder) and answer ~= "" and QuestionRules.inputMismatch(buffer, answer)
		inputText.TextColor3 = if warn then TypingFit.Mismatch else UiChrome.Navy
		placeInputText()
	end

	local function layoutGloss(questionHeight: number, textSize: number)
		lastQuestionHeight = questionHeight
		lastTextSize = textSize
		local gloss = if session ~= nil then SettingsState.glossText(session.questionId) else ""
		glossLabel.Text = gloss
		local band = TypingLayout.matchDetailHeight(questionHeight)
		glossLabel.Visible = gloss ~= ""
		glossLabel.TextWrapped = false
		glossLabel.TextTruncate = Enum.TextTruncate.None
		local panelWidth = questionPanel.Size.X.Offset
		local inner = math.max(1, panelWidth - 16)
		local pointsSize = math.clamp(band - 3, 10, 22)
		local pointsText = pointsLabel.Text
		local pointsWidth = if pointsText ~= "" then TypingFit.width(pointsText, pointsLabel.Font, pointsSize) + 8 else 0
		local glossGap = if pointsWidth > 0 then 6 else 0
		local glossView = math.max(1, inner - pointsWidth - glossGap)
		glossLabel.Position = UDim2.fromOffset(8, math.max(0, questionHeight - band))
		glossLabel.Size = UDim2.fromOffset(glossView, band)
		glossLabel.TextSize = TypingFit.size(gloss, glossLabel.Font, glossView, math.clamp(band - 3, 10, 18), 1)
		pointsLabel.Visible = pointsText ~= ""
		pointsLabel.TextWrapped = false
		pointsLabel.TextTruncate = Enum.TextTruncate.None
		pointsLabel.TextSize = pointsSize
		pointsLabel.Size = UDim2.fromOffset(math.max(pointsWidth, 1), band)
		pointsLabel.Position = UDim2.new(1, -(8 + pointsWidth), 1, -band)
		questionText.Size = UDim2.new(1, -16, 0, math.max(1, questionHeight - band - 4))
		questionText.TextWrapped = false
		questionText.TextTruncate = Enum.TextTruncate.None
		local preferred = math.max(1, math.min(textSize, questionHeight - band - 6))
		questionText.TextSize = TypingFit.size(questionText.Text, questionText.Font, inner, preferred, 1)
	end
	local rankRows: {TextLabel} = {}

	local function activeMatchId(): number
		local folder = ReplicatedStorage:FindFirstChild("MatchState")
		local phase = if folder ~= nil then folder:GetAttribute("Phase") else nil
		local matchId = if folder ~= nil then folder:GetAttribute("MatchId") else nil
		return QuestionRules.clientMatchId(
			if type(phase) == "string" then phase else nil,
			Players.LocalPlayer:GetAttribute("InMatch") == true,
			if type(matchId) == "number" then matchId else nil
		)
	end

	local function matchPhase(): string?
		local folder = ReplicatedStorage:FindFirstChild("MatchState")
		local phase = if folder ~= nil then folder:GetAttribute("Phase") else nil
		return if type(phase) == "string" then phase else nil
	end

	local function playStartsAt(): number
		local folder = ReplicatedStorage:FindFirstChild("MatchState")
		local starts = if folder ~= nil then folder:GetAttribute("PlayStartsAt") else nil
		return if type(starts) == "number" then starts else 0
	end

	local function armedNow(): boolean
		if Players.LocalPlayer:GetAttribute("InMatch") ~= true then
			return false
		end
		local phase = matchPhase()
		if phase ~= "Play" and phase ~= "Ready" then
			return false
		end
		local starts = playStartsAt()
		if starts <= 0 then
			return phase == "Play"
		end
		return Workspace:GetServerTimeNow() >= starts
	end

	local function colorFromHex(hex: string): Color3
		local digits = string.match(hex, "^#(%x%x%x%x%x%x)$")
		local value = if digits ~= nil then tonumber(digits, 16) else nil
		if value == nil then
			return Color3.fromRGB(255, 255, 255)
		end
		return Color3.fromRGB(math.floor(value / 65536) % 256, math.floor(value / 256) % 256, value % 256)
	end

	local function mine(): QuestionRules.Standing?
		local userId = Players.LocalPlayer.UserId
		for _, row in standings do
			if row.userId == userId then
				return row
			end
		end
		return nil
	end

	local function ensureRankRow(index: number): TextLabel
		local existing = rankRows[index]
		if existing ~= nil then
			return existing
		end
		local row = Instance.new("TextLabel")
		row.BackgroundTransparency = 1
		row.Font = Enum.Font.GothamMedium
		row.TextXAlignment = Enum.TextXAlignment.Left
		row.TextYAlignment = Enum.TextYAlignment.Center
		row.TextTruncate = Enum.TextTruncate.AtEnd
		row.ZIndex = 8
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 6)
		corner.Parent = row
		local padding = Instance.new("UIPadding")
		padding.PaddingLeft = UDim.new(0, 6)
		padding.Parent = row
		row.Parent = rankList
		rankRows[index] = row
		return row
	end

	local function renderBoard()
		local rows = standings
		if compactRanks then
			rows = QuestionRules.visibleRanks(standings, Players.LocalPlayer.UserId, 5)
		end
		local shown = if rankPanel.Visible then #rows else 0
		for index = 1, math.max(shown, #rankRows) do
			local row = rows[index]
			local label = rankRows[index]
			if row ~= nil and label == nil then
				label = ensureRankRow(index)
			end
			if label ~= nil then
				label.Visible = row ~= nil and rankPanel.Visible
				if row ~= nil then
					local displayName = rankNames[row.userId] or tostring(row.userId)
					local language = rankLanguages[row.userId] or Localization.getText("Match.Language")
					label.Text = `{row.rank}  {displayName}  {language}  {row.score}`
					local mineRow = row.userId == Players.LocalPlayer.UserId
					label.BackgroundColor3 = if mineRow then UiChrome.Blue else UiChrome.White
					label.BackgroundTransparency = if mineRow then 0 else 1
					label.TextColor3 = if mineRow then UiChrome.White else UiChrome.Navy
					label.TextSize = 14
					label.Size = UDim2.new(1, -12, 0, 22)
					label.Position = UDim2.fromOffset(8, (index - 1) * 24)
				end
			end
		end
		rankList.CanvasSize = UDim2.fromOffset(0, math.max(shown, 1) * 24)
	end

	local function render()
		local folder = ReplicatedStorage:FindFirstChild("MatchState")
		local endsAt = if folder ~= nil then folder:GetAttribute("PhaseEndsAt") else nil
		local remain = 0
		if type(endsAt) == "number" then
			remain = math.max(0, endsAt - Workspace:GetServerTimeNow())
		end
		local armed = armedNow()
		timeValue.Text = Localization.getText("Lobby.TimeLeft", nil, {
			time = formatTime(if armed then remain else constants.Match.PlaySeconds),
		})
		local matchId = if folder ~= nil then folder:GetAttribute("MatchId") else nil
		local id = if type(matchId) == "number" then matchId else 0
		local role: MatchDoubleAlert.Role = if root:GetAttribute("PracticeOpen") == true
			then "practice"
			elseif armed then "player"
			else "spectator"
		local show, play, heard = MatchDoubleAlert.observe(doubleHeardMatch, id, role, remain, constants.Match.DoubleScoreSeconds)
		doubleHeardMatch = heard
		doubleMark.Visible = show
		doubleMark.Text = if show then Localization.getText("Match.DoubleTime") else ""
		if play then
			SoundManager.play("MatchDoubleStart")
		end
		local self = mine()
		local total = if self ~= nil then self.score else (if session ~= nil then session.total else 0)
		local rankText = if self ~= nil then tostring(self.rank) else "-"
		scoreLabel.Text = Localization.getText("Match.MyScore", nil, { score = tostring(total) })
		local rankLine = Localization.getText("Match.MyRank", nil, { rank = rankText })
		local toggle = if ranksOpen then Localization.getText("Match.HideRanks") else Localization.getText("Match.ShowRanks")
		rankButton.Text = rankLine .. " " .. toggle
		local showInput = false
		local answerText = ""
		if armed and session ~= nil and session.text ~= "" then
			questionText.Text = string.gsub(session.text, "[\r\n]+", " ")
			pointsLabel.Text = Localization.getText("Match.Points", nil, { points = tostring(session.points) })
			pointsLabel.TextColor3 = colorFromHex(session.colorHex)
			questionPanel.ImageColor3 = Color3.new(1, 1, 1)
			questionPanel.BackgroundColor3 = UiChrome.White
			showInput = true
			answerText = session.text
		elseif armed and lastReason == "closed" then
			questionText.Text = Localization.getText("Match.NoQuestion")
			pointsLabel.Text = ""
			questionPanel.ImageColor3 = Color3.new(1, 1, 1)
			questionPanel.BackgroundColor3 = UiChrome.White
		else
			questionText.Text = ""
			pointsLabel.Text = ""
			questionPanel.ImageColor3 = Color3.new(1, 1, 1)
			questionPanel.BackgroundColor3 = UiChrome.White
			showInput = true
			answerText = if session ~= nil then session.text else ""
		end
		if not armed then
			questionText.Text = ""
			pointsLabel.Text = ""
			glossLabel.Text = ""
			glossLabel.Visible = false
			showInput = false
		end
		if lastQuestionHeight > 0 then
			layoutGloss(lastQuestionHeight, lastTextSize)
		end
		fitStatus()
		paintInput(answerText, showInput)
		renderBoard()
	end

	local setDraft: (string) -> ()
	local submitEnter: () -> ()
	local pad = TypingPad.mount(screen, "KeyboardWarriorTyping", function(text: string)
		setDraft(text)
	end, function()
		submitEnter()
	end)

	local function send()
		local current = session
		if current == nil or buffer == "" then
			return
		end
		local mark = tostring(current.issue) .. "\0" .. buffer
		if mark == sentMark then
			return
		end
		sentMark = mark
		local payload = buffer
		local method = pad:inputMethod()
		local answering = current.text ~= "" and QuestionRules.matches(buffer, current.text)
		if answering then
			echo = payload
			buffer = ""
			locked = false
			pad:settleField(payload)
			pad:composeSettled()
			pad:setText("")
		end
		submit:FireServer(current.matchId, current.issue, payload, method)
	end

	local function echoBlocks(nextText: string): boolean
		local current = session
		if echo == "" or nextText ~= echo or current == nil then
			return false
		end
		local completing = QuestionRules.continuesAnswer(buffer, echo, current.text)
			and sentMark ~= tostring(current.issue) .. "\0" .. echo
		return not completing
	end

	function setDraft(nextText: string)
		if not open or not armedNow() then
			buffer = ""
			pad:setText("")
			return
		end
		if session == nil then
			nextText = QuestionRules.clip(nextText, QuestionRules.MaxInputLength)
			buffer = nextText
			pad:setText(buffer)
			render()
			return
		end
		nextText = QuestionRules.clip(nextText, QuestionRules.MaxInputLength)
		if echoBlocks(nextText) then
			pad:setText(buffer)
			return
		end
		if nextText == buffer then
			pad:setText(buffer)
			return
		end
		buffer = nextText
		pad:setText(buffer)
		render()
		local current = session
		if current ~= nil and QuestionRules.autoSubmits(current.typing) and current.text ~= "" and QuestionRules.matches(buffer, current.text) then
			send()
			render()
		end
	end

	function submitEnter()
		if not open or not armedNow() or session == nil or not QuestionRules.acceptEnter(locked, buffer) then
			return
		end
		send()
		render()
	end


	local function applyLayout()
		local size = root.AbsoluteSize
		if size.X < 50 or size.Y < 50 then
			return
		end
		local metrics = Layout.metrics(size)
		local viewport = metrics.contentWidth
		local plan = TypingLayout.plan(
			viewport,
			size.Y,
			root:GetAttribute("TouchControls") == true,
			constants.UI.CompactHeight,
			constants.UI.CompactWidth,
			metrics.margin
		)
		local origin = math.floor((size.X - viewport) / 2)
		local x = origin + plan.margin
		compactRanks = plan.compact
		local promptWidth = plan.questionWidth
		column.Position = UDim2.fromOffset(x, plan.margin)
		column.Size = UDim2.fromOffset(promptWidth, plan.blockHeight)
		local side = plan.timeHeight
		local infoWidth = math.max(0, promptWidth - side - plan.gap)
		local cell = math.floor(infoWidth / 3)
		local infoSpare = infoWidth - cell * 3
		local infoX = side + plan.gap
		leaveButton.Position = UDim2.fromOffset(0, 0)
		leaveButton.Size = UDim2.fromOffset(side, side)
		local iconSide = math.max(1, math.floor(side * 0.62))
		leaveIcon.Size = UDim2.fromOffset(iconSide, iconSide)
		timeLabel.Position = UDim2.fromOffset(infoX, 0)
		statusPreferred = math.clamp(plan.timeHeight - 8, 12, if plan.compact then 18 else 28)
		statusWidth.time = cell
		statusWidth.score = cell
		statusWidth.rank = cell + infoSpare
		timeLabel.Size = UDim2.fromOffset(cell, side)
		scoreLabel.Position = UDim2.fromOffset(infoX + cell, 0)
		scoreLabel.Size = UDim2.fromOffset(cell, side)
		rankButton.Position = UDim2.fromOffset(infoX + cell * 2, 0)
		rankButton.Size = UDim2.fromOffset(cell + infoSpare, side)
		questionPanel.Position = UDim2.fromOffset(0, plan.timeHeight + plan.gap)
		questionPanel.Size = UDim2.fromOffset(promptWidth, plan.questionHeight)

		questionText.Position = UDim2.fromOffset(8, 4)
		layoutGloss(plan.questionHeight, plan.textSize)
		inputLabel.Position = UDim2.fromOffset(0, plan.timeHeight + plan.gap + plan.questionHeight + plan.gap)
		inputLabel.Size = UDim2.fromOffset(promptWidth, plan.inputHeight)
		inputBox.width = promptWidth
		inputBox.height = plan.inputHeight
		inputBox.preferred = plan.inputTextSize
		fitStatus()
		placeInputText()
		pad:placeInput(inputLabel)
		rankPanel.Visible = ranksOpen
		rankPanel.Position = UDim2.fromOffset(x, plan.margin + plan.timeHeight + plan.gap)
		rankPanel.Size = UDim2.fromOffset(promptWidth, plan.questionHeight)
		rankList.Size = UDim2.fromScale(1, 1)
		pad:layout(
			UDim2.fromOffset(x, size.Y - plan.margin - plan.keyBlock),
			promptWidth,
			plan.rowHeight,
			plan.gap,
			plan.showKeys
		)
	end

	local function screenOverlay(): boolean
		return root:GetAttribute("PracticeOpen") == true
			or root:GetAttribute("SettingsOpen") == true
			or root:GetAttribute("TutorialOpen") == true
			or root:GetAttribute("RankOpen") == true
			or root:GetAttribute("ShopOpen") == true
	end

	local function presentCountdown()
		local inMatch = Players.LocalPlayer:GetAttribute("InMatch") == true
		local phase = matchPhase()
		local starts = playStartsAt()
		local folder = ReplicatedStorage:FindFirstChild("MatchState")
		local matchId = if folder ~= nil then folder:GetAttribute("MatchId") else nil
		local id = if type(matchId) == "number" then matchId else 0
		if id ~= cuedMatch then
			cuedMatch = id
			table.clear(cuedDigit)
			shownDigit = nil
			matchMusicStarted = false
			matchStartHeard = false
		end
		local now = Workspace:GetServerTimeNow()
		local remain = if starts > 0 then starts - now else 0
		local inClock = inMatch and starts > 0 and (phase == "Ready" or phase == "Play")
		if not matchMusicStarted and inClock and MatchCountdown.shouldStartCue(remain) then
			matchMusicStarted = true
			SoundManager.startMatchMusic()
		end
		local counting = screen.Visible and inClock and remain > 0
		cover.Visible = counting
		if not counting then
			shownDigit = nil
			countLabel.Visible = false
			leftHalf.Position = UDim2.fromScale(0, 0)
			rightHalf.Position = UDim2.fromScale(0.5, 0)
		else
			local digit = MatchCountdown.digit(remain)
			local opened = MatchCountdown.split(remain)
			if MatchCountdown.playsReady(digit) and MatchCountdown.shouldCue(cuedDigit, digit) then
				SoundManager.play("MatchReady")
			end
			if not matchStartHeard and MatchCountdown.shouldOpenCue(remain) then
				matchStartHeard = true
				SoundManager.play("MatchStart")
			end
			leftHalf.Position = UDim2.fromScale(-0.5 * opened, 0)
			rightHalf.Position = UDim2.fromScale(0.5 + 0.5 * opened, 0)
			if digit == nil or opened > 0 then
				countLabel.Visible = false
			else
				if digit ~= shownDigit then
					shownDigit = digit
					digitShownAt = os.clock()
				end
				countLabel.Visible = true
				countLabel.Text = tostring(digit)
				local scale, rotation = MatchCountdown.digitPose(os.clock() - digitShownAt)
				countScale.Scale = scale
				countLabel.Rotation = rotation
			end
		end
		local armed = armedNow()
		if screen.Visible and armed and id > 0 and session == nil and os.clock() - askedAt > 0.5 then
			askedAt = os.clock()
			request:FireServer()
			scoreRequest:FireServer()
		end
		if not inMatch or (phase ~= "Ready" and phase ~= "Play") then
			cover.Visible = false
		end
		pad:setEngaged(screen.Visible and armed and not screenOverlay())
	end

	local function syncMode()
		local id = activeMatchId()
		if id ~= trackingId then
			trackingId = id
			session = nil
			buffer = ""
			echo = ""
			sentMark = ""
			pad:composeSettled()
			pad:stopRepeat()
			pad:setText("")
			locked = false
			lastReason = nil
			standings = {}
			table.clear(rankNames)
			table.clear(rankLanguages)
			ranksOpen = false
			askedAt = 0
			if id > 0 then
				lastPlayId = id
			end
		end
		if activeMatchId() ~= pendingLeaveId then
			pendingLeaveId = 0
		end
		leaveButton.Active = pendingLeaveId == 0
		local playing = id > 0 and not screenOverlay()
		open = playing
		local typing = if session ~= nil then session.typing else SettingsState.sessionTyping()
		pad:setLanguage(typing)
		pad:setIme(playing and QuestionRules.usesIme(typing))
		local phase = matchPhase()
		MatchCamera.setOrbit(phase == "Result" and Players.LocalPlayer:GetAttribute("InMatch") == true)
		MatchCamera.setPlaying(playing)
		screen.Visible = playing
		applyLayout()
		presentCountdown()
		render()
	end

	local function onFeedback(message: any)
		if type(message) ~= "table" then
			return
		end
		local previous = if session ~= nil then session.issue else 0
		local matchId = activeMatchId()
		session, buffer = QuestionRules.applyClient(session, buffer, message, matchId)
		if matchId > 0 and message.matchId == matchId and previous > 0 and message.issue == previous then
			if message.ok and session and session.issue ~= previous then
				SoundManager.play("MatchTypeSuccess")
			elseif message.reason == "mismatch" and locked then
				SoundManager.play("UIError")
			end
		end
		if session then pad:setLanguage(session.typing) end
		pad:setIme(session ~= nil and QuestionRules.usesIme(session.typing))
		if session == nil or session.issue ~= previous then
			sentMark = ""
			locked = false
			pad:composeSettled()
			pad:stopRepeat()
		elseif message.reason == "mismatch" then
			locked = false
		end
		pad:setText(buffer)
		if type(message.reason) == "string" then
			lastReason = message.reason
		end
		if session ~= nil and buffer ~= "" and QuestionRules.autoSubmits(session.typing) and session.text ~= "" and QuestionRules.matches(buffer, session.text) then
			send()
		end
		render()
	end

	local function onScore(message: any)
		if type(message) ~= "table" or type(message.matchId) ~= "number" or type(message.rows) ~= "table" then
			return
		end
		local live = activeMatchId()
		if live > 0 then
			if message.matchId ~= live then
				return
			end
		elseif message.sealed ~= true or message.matchId ~= lastPlayId then
			return
		end
		local nextRows: {QuestionRules.Standing} = {}
		local nextNames: {[number]: string} = {}
		local nextLanguages: {[number]: string} = {}
		for _, row in message.rows do
			if type(row) == "table" and type(row.userId) == "number" and type(row.score) == "number" and type(row.rank) == "number" then
				table.insert(nextRows, {
					userId = row.userId,
					score = row.score,
					reachedAt = 0,
					rank = row.rank,
				})
				nextNames[row.userId] = if type(row.name) == "string" then row.name else tostring(row.userId)
				nextLanguages[row.userId] = if type(row.language) == "string" then row.language else "EN"
			end
		end
		standings = nextRows
		rankNames = nextNames
		rankLanguages = nextLanguages
		render()
	end

	leaveButton.Activated:Connect(function()
		local id = activeMatchId()
		if id <= 0 or pendingLeaveId == id then
			return
		end
		pendingLeaveId = id
		leaveButton.Active = false
		leaveMatch:FireServer(id)
	end)

	rankButton.Activated:Connect(function()
		ranksOpen = not ranksOpen
		applyLayout()
		pad:setText(buffer)
		render()
	end)

	pad:refreshLabels()
	applyLayout()
	render()

	local stateFolder = ReplicatedStorage:WaitForChild("MatchState")
	local connections = {
		root:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
			applyLayout()
		end),
		root:GetAttributeChangedSignal("ContentWidth"):Connect(applyLayout),
		root:GetAttributeChangedSignal("TouchControls"):Connect(applyLayout),
		stateFolder:GetAttributeChangedSignal("Phase"):Connect(syncMode),
		stateFolder:GetAttributeChangedSignal("MatchId"):Connect(syncMode),
		Players.LocalPlayer:GetAttributeChangedSignal("InMatch"):Connect(syncMode),
		root:GetAttributeChangedSignal("PracticeOpen"):Connect(syncMode),
		root:GetAttributeChangedSignal("SettingsOpen"):Connect(syncMode),
		root:GetAttributeChangedSignal("TutorialOpen"):Connect(syncMode),
		root:GetAttributeChangedSignal("RankOpen"):Connect(syncMode),
		root:GetAttributeChangedSignal("ShopOpen"):Connect(syncMode),
		feedback.OnClientEvent:Connect(onFeedback),
		scoreState.OnClientEvent:Connect(onScore),
		RunService.Heartbeat:Connect(function()
			pad:syncJump()
			if screen.Visible or cover.Visible then
				presentCountdown()
				if screen.Visible then
					render()
				end
			end
		end),
	}
	local stopLocale = Localization.onChanged(function()
		pad:refreshLabels()
		render()
	end)
	local stopSettings = SettingsState.onChanged(function()
		if screen.Visible then
			render()
			applyLayout()
		end
	end)
	syncMode()

	return function()
		for _, connection in connections do
			connection:Disconnect()
		end
		stopLocale()
		stopSettings()
		MatchCamera.setPlaying(false)
		pad:destroy()
		screen:Destroy()
	end
end

return TypingScreen
