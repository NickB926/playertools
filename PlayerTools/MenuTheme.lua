-- MenuTheme.lua: how dark the game's menus are, and what colours and font they have. Only you see it.
-- Darkness: 100 is how the game makes them, lower lets more of the world through.
-- Themes: SB2 (the game's own colours, does nothing extra), SAO (white menu), and Crimson / Ice / Violet (dark, other accent).
-- A theme only swaps colours, see-through-ness, fonts and text outlines. Every value it replaces is remembered and put back.
-- Kept light on purpose: a window is only done when you open it, a little per frame, and inventory slots are never touched.
-- Anything with the attribute SB2NoTheme = true is left alone.
local VERSION = 'menu-theme-v4-words'
local G = getgenv()
if type(G.SB2MenuTheme) == 'table' and type(G.SB2MenuTheme.set) == 'function' then
	pcall(G.SB2MenuTheme.set, false)
end
local PG = game:GetService('Players').LocalPlayer:WaitForChild('PlayerGui')
local S = { version = VERSION, on = false, token = 0 }
G.SB2MenuTheme = S
S.dark = tonumber(G.SB2MenuDarkness) or 70

local hex = Color3.fromHex
local WHITE, BLACK = Color3.new(1, 1, 1), Color3.new(0, 0, 0)
local function family(name)
	return Font.new('rbxasset://fonts/families/' .. name .. '.json')
end

-- light = dark text on white panels. hue / sat = the tint of a dark theme's black panels.
local THEMES = {
	SB2 = {
		panel = BLACK, row = BLACK, button = hex('2c2c34'), line = hex('3a3a44'), text = WHITE, muted = hex('dfdfdf'),
		accent = hex('d3a039'), accentDark = hex('8f6b24'), accentSoft = hex('3a2f18'), accentText = hex('d3a039'),
		confirm = hex('d3cd6e'), cancel = hex('b83d3d'), font = family('Zekton'), alpha = 0.5, rowAlpha = 0.5,
	},
	SAO = {
		light = true, newFont = true,
		panel = hex('f4f4f4'), row = hex('e4e4e4'), button = hex('d8d8d8'), line = hex('c6c6c6'), text = hex('5a5a5a'), muted = hex('757575'),
		accent = hex('f3af12'), accentDark = hex('c98a08'), accentSoft = hex('fbe3ae'), accentText = hex('a86c00'),
		confirm = hex('4a90e2'), cancel = hex('d9435a'), font = family('Oswald'), alpha = 0.12, rowAlpha = 0.25,
	},
	Crimson = {
		hue = 0.97, sat = 0.5,
		panel = hex('0f0809'), row = hex('0f0809'), button = hex('382024'), line = hex('4a2a30'), text = WHITE, muted = hex('dfdfdf'),
		accent = hex('e0455a'), accentDark = hex('8c2535'), accentSoft = hex('3d1219'), accentText = hex('f27a8a'),
		confirm = hex('f2c9a0'), cancel = hex('b83d3d'), font = family('Zekton'), alpha = 0.5, rowAlpha = 0.5,
	},
	Ice = {
		hue = 0.56, sat = 0.5,
		panel = hex('080d0f'), row = hex('080d0f'), button = hex('203038'), line = hex('2a3f4a'), text = WHITE, muted = hex('dfdfdf'),
		accent = hex('6ec6f0'), accentDark = hex('2b6688'), accentSoft = hex('12303f'), accentText = hex('8fd6f7'),
		confirm = hex('b5e8f7'), cancel = hex('b83d3d'), font = family('Zekton'), alpha = 0.5, rowAlpha = 0.5,
	},
	Violet = {
		hue = 0.74, sat = 0.5,
		panel = hex('0b080f'), row = hex('0b080f'), button = hex('2a2038'), line = hex('382a4a'), text = WHITE, muted = hex('dfdfdf'),
		accent = hex('a97cf0'), accentDark = hex('5f3fa0'), accentSoft = hex('26183f'), accentText = hex('c0a0f7'),
		confirm = hex('d9c2ff'), cancel = hex('b83d3d'), font = family('Zekton'), alpha = 0.5, rowAlpha = 0.5,
	},
}
S.names = { 'SB2', 'SAO', 'Crimson', 'Ice', 'Violet' }
for name, t in pairs(THEMES) do
	t.name = name
end
local T = THEMES[G.SB2MenuThemeName] or THEMES.SB2
S.theme, S.colors = T.name, T

local WINDOWS = { 'MainFrame', 'Inventory', 'Trade', 'Upgrade', 'Dismantle', 'CrystalForge', 'BoostShop', 'Shop' }
local MORE = { 'Party', 'PartyInvite', 'Guild', 'Popups' } -- themed too, but the darkness slider leaves them alone
local PANELS = { -- path under PlayerUI, how see-through the game makes it
	{ 'MainFrame.TabFrames', 0.4 },
	{ 'MainFrame.TabsBkg', 0.4 },
	{ 'Inventory.TabFrames', 0.5 },
	{ 'Trade.TradeInventory.TabFrames', 0.5 },
	{ 'Trade.TradeFrame', 0.5 },
	{ 'Upgrade.UpgradeFrame', 0.5 },
	{ 'Dismantle.DismantleFrame', 0.5 },
	{ 'CrystalForge.Frame', 0.5 },
	{ 'BoostShop', 0.5 },
	{ 'Shop', 0.1 },
}
local conns = {}
local active = false -- a theme other than SB2 is painted right now
local isPanel = {}
local function find(ui, path)
	for name in path:gmatch('[^.]+') do
		ui = ui and ui:FindFirstChild(name)
	end
	return ui
end
local function lightAlpha() -- white panels: the theme's own value at 70 on the slider, never too thin to read
	return math.clamp(1 - (1 - T.alpha) * S.dark / 70, 0, 0.6)
end
local function paint(ui, dark)
	for _, p in ipairs(PANELS) do
		local o = find(ui, p[1])
		if o then
			o.BackgroundTransparency = active and T.light and lightAlpha() or math.clamp(1 - (1 - p[2]) * dark / 100, 0, 1)
		end
	end
end

---------------------------------------------------------------- colours
local function lum(c)
	local function f(x)
		return x <= 0.04 and x / 12.92 or ((x + 0.055) / 1.055) ^ 2.4
	end
	return 0.2126 * f(c.R) + 0.7152 * f(c.G) + 0.0722 * f(c.B)
end
local function contrast(a, b)
	local x, y = lum(a), lum(b)
	return (math.max(x, y) + 0.05) / (math.min(x, y) + 0.05)
end
local function near(a, b)
	return math.abs(a.R - b.R) < 0.003 and math.abs(a.G - b.G) < 0.003 and math.abs(a.B - b.B) < 0.003
end
local function same(a, b)
	local kind = typeof(a)
	if kind ~= typeof(b) then
		return false
	elseif kind == 'Color3' then
		return near(a, b)
	elseif kind == 'number' then
		return math.abs(a - b) < 0.002
	elseif kind == 'Font' then
		return a.Family == b.Family and a.Weight == b.Weight and a.Style == b.Style
	elseif kind == 'ColorSequence' then
		local x, y = a.Keypoints, b.Keypoints
		if #x ~= #y then
			return false
		end
		for i, k in ipairs(x) do
			if not near(k.Value, y[i].Value) or math.abs(k.Time - y[i].Time) > 0.002 then
				return false
			end
		end
		return true
	end
	return a == b
end

local ink = hex('3a2c08') -- on a bright button of a light theme
local function inkOn(bg)
	if T.light then
		return contrast(WHITE, bg) >= 3 and WHITE or ink
	end
	return contrast(WHITE, bg) >= contrast(BLACK, bg) and WHITE or BLACK
end

local GOLDS = { hex('d3a039'), hex('d9a637'), hex('f3cf7a'), hex('b4872d') } -- the game's gold and ours; not the rarity golds
local function isGold(c)
	for _, g in ipairs(GOLDS) do
		if near(c, g) then
			return true
		end
	end
	return false
end
-- light text -> readable on white. White and grey become the theme's greys, colours keep their hue but get darker.
local function darkText(c)
	local h, s, v = c:ToHSV()
	if s < 0.08 then
		return v >= 0.55 and (v > 0.9 and T.text or T.muted) or nil
	end
	if lum(c) <= 0.2 then
		return nil
	end
	s = math.max(s, 0.65)
	for _ = 1, 30 do
		c = Color3.fromHSV(h, s, v)
		if lum(c) <= 0.18 then
			break
		end
		v *= 0.93
	end
	return c
end

local PANEL_NAMES = { Guild = true, Party = true, PartyInvite = true, Rewards = true, ReviveFrame = true, ErrorDisplay = true, Hint = true }
local NO_FILL = { Shadow = true, BoxShadow = true }
local YES = { Accept = true, Confirm = true, Yes = true }
-- What a background colour becomes, and what sort it is: 'panel' (white or black surface) or 'button'. nil = leave it.
-- It goes by ranges, not exact colours: the game fades between colours, and every step of a fade has to fit.
local function fill(o, c)
	local name = o.Name
	if NO_FILL[name] then
		return nil
	end
	local h, s, v = c:ToHSV()
	h *= 360
	if s < 0.2 or v < 0.02 then
		if name == 'Bar' and v < 0.02 then -- the thin shade on the game's buttons
			return nil
		end
		if not T.light then
			return v < 0.35 and Color3.fromHSV(T.hue, T.sat, 0.06 + v * 0.9) or nil, 'panel'
		elseif name == 'Bar' then
			return v < 0.72 and T.line or nil, 'panel'
		elseif isPanel[o] or PANEL_NAMES[name] and v < 0.35 then
			return T.panel, 'panel'
		elseif v < 0.02 then
			return T.row, 'panel'
		elseif v < 0.1 then
			return T.panel, 'panel'
		elseif v < 0.16 then
			return T.row, 'panel'
		elseif v < 0.23 then
			return T.button, 'panel'
		elseif v < 0.72 or name == 'Line' then
			return T.line, 'panel'
		end
		return nil
	end
	if h >= 30 and h <= 50 and s > 0.4 then
		return v > 0.62 and T.accent or v > 0.3 and T.accentDark or T.accentSoft, 'button'
	elseif h > 50 and h <= 65 and s > 0.35 and s < 0.75 and v > 0.6 then
		return T.confirm, 'button'
	elseif T.light and (h <= 14 or h >= 350) and s > 0.6 and v > 0.5 then
		return T.cancel, 'button'
	elseif T.light and YES[name] and h > 90 and h < 180 then
		return T.confirm, 'button'
	end
	return nil
end

---------------------------------------------------------------- what we changed
-- rec[o] = { p = { property = { orig, now } }, c = { property = connection }, dark = 'pic' / 'tile' when it stays dark in a light theme }
local rec = {}
local gen = 0 -- goes up on every start and stop, so old work knows it is over
local fail

-- the game's own value: what is there now, unless that is what we put there
local function origOf(o, k)
	local r, now = rec[o], o[k]
	local e = r and r.p[k]
	if e and same(now, e.now) then
		return e.orig
	end
	return now
end
local function put(o, r, k, base, want)
	if want ~= nil and same(want, base) then
		want = nil
	end
	local e = r.p[k]
	if want == nil then
		if e then
			r.p[k] = nil
			if not same(o[k], base) then
				o[k] = base
			end
		end
		return
	end
	if e then
		e.orig, e.now = base, want
	else
		r.p[k] = { orig = base, now = want }
	end
	if not same(o[k], want) then
		o[k] = want
	end
end
local function release(o, r)
	for _, c in pairs(r.c) do
		c:Disconnect()
	end
	for k, e in pairs(r.p) do
		pcall(function()
			if same(o[k], e.now) then -- changed by someone else since: that value is already right
				o[k] = e.orig
			end
		end)
	end
	table.clear(r.c)
	table.clear(r.p)
end

local BEHIND = { 'Bkg', 'TabsBkg' } -- backgrounds that lie next to what is on them, instead of around it
local function surface(n)
	if n.Name == 'Bar' then
		return 'keep' -- words on a progress bar have their own outline
	end
	if origOf(n, 'BackgroundTransparency') < 0.75 then
		local c, sort = fill(n, origOf(n, 'BackgroundColor3'))
		return c and sort or 'keep', c
	end
end
-- what a text or icon lies on: 'panel', 'button' (and its new colour), or 'keep' when it is not on something we recolour
local function ground(o)
	local plate = o:FindFirstChild('Plate') -- ItemCard's buttons
	if plate and plate:IsA('GuiObject') then
		return surface(plate)
	end
	local n = o
	while n and n ~= S.ui do
		if n:IsA('GuiObject') then
			local sort, c = surface(n)
			if sort then
				return sort, c
			end
			if n ~= o then
				for _, name in ipairs(BEHIND) do
					local b = n:FindFirstChild(name)
					if b and b:IsA('GuiObject') then
						sort, c = surface(b)
						if sort then
							return sort, c
						end
					end
				end
			end
		end
		n = n.Parent
	end
	return 'keep' -- floats over the world
end
local function textColor(o, c, sort, bg)
	if sort == 'button' then
		if T.light and select(2, c:ToHSV()) < 0.08 or contrast(c, bg) < 3 then
			return inkOn(bg)
		end
		return nil
	end
	local rarity = o.Name == 'ItemRarity' or o.Name == 'Rarity'
	if T.light then
		if sort ~= 'panel' then
			return nil
		end
		return not rarity and isGold(c) and T.accentText or darkText(c)
	end
	return not rarity and isGold(c) and T.accentText or nil
end

-- pictures the game uses as shapes
local SIDE = { ['501810000'] = true, ['501809948'] = true } -- soft edge of a panel
local BAND = { ['656329525'] = true, ['656329450'] = true, ['656355454'] = true } -- soft end of a line or title
local TINT = {
	['561571110'] = true, ['561571152'] = true, ['986766902'] = true, ['658922196'] = true, ['541476579'] = true,
	['554729541'] = true, ['1137375826'] = true, ['1137376343'] = true,
}
local ICON = { ['710267261'] = true, ['634109947'] = true } -- white drawings
local SLOT = '560855495' -- the square behind every item
local function idOf(o)
	return o.Image:match('(%d+)$')
end
local function isImage(o)
	return o:IsA('ImageLabel') or o:IsA('ImageButton')
end
local function isText(o)
	return o:IsA('TextLabel') or o:IsA('TextButton') or o:IsA('TextBox')
end

local OLD_FONTS = { 'Zekton', 'SourceSansPro', 'Oswald', 'Arial' }
local function newFont(face)
	if not T.newFont then
		return nil
	end
	for _, name in ipairs(OLD_FONTS) do
		if face.Family:find(name, 1, true) then
			return Font.new(T.font.Family, face.Weight, face.Style)
		end
	end
	return nil
end

local theme
local function listen(o, r, k)
	if r.c[k] then
		return
	end
	local my = gen
	r.c[k] = o:GetPropertyChangedSignal(k):Connect(function()
		if gen ~= my or rec[o] ~= r then
			return
		end
		local e = r.p[k]
		if e and same(o[k], e.now) then -- our own change
			return
		end
		local now = os.clock()
		if now - (r.since or -9) > 2 then
			r.since, r.n = now, 0
		end
		r.n += 1
		if r.n > 1500 then -- something else keeps setting it back: let it win
			S.lastError = 'gave up on ' .. o:GetFullName() .. '.' .. k
			for _, c in pairs(r.c) do
				c:Disconnect()
			end
			return
		end
		local ok, err = pcall(function()
			theme(o, r)
			if k == 'BackgroundColor3' then -- the words on it have to stay readable
				if o.Name == 'Plate' then
					local b = o.Parent
					if b and rec[b] then
						theme(b, rec[b])
					end
				elseif o:IsA('GuiButton') then
					for _, x in ipairs(o:GetChildren()) do
						if rec[x] and isText(x) then
							theme(x, rec[x])
						end
					end
				end
			end
		end)
		if not ok then
			fail(err)
		end
	end)
end

local function themeText(o, r)
	local color = origOf(o, 'TextColor3')
	if o.Text == '' and near(color, hex('1b2a35')) then -- the game's lines are labels without words
		return
	end
	local face = origOf(o, 'FontFace')
	put(o, r, 'FontFace', face, newFont(face))
	if T.light and r.dark then
		return
	end
	local sort, bg = ground(o)
	put(o, r, 'TextColor3', color, textColor(o, color, sort, bg))
	listen(o, r, 'TextColor3')
	if not T.light then
		return
	end
	local onPanel = sort == 'panel'
	local outline = origOf(o, 'TextStrokeTransparency')
	put(o, r, 'TextStrokeTransparency', outline, onPanel and 1 or nil)
	if o:IsA('TextBox') then
		local c = origOf(o, 'PlaceholderColor3')
		put(o, r, 'PlaceholderColor3', c, onPanel and darkText(c) or nil)
	end
	-- colours written inside the text itself. Not on the game's buttons: other code reads what those say.
	if o.RichText and (not o:IsA('TextButton') or o.Name == 'SB2Card' or o.Name == 'Copy') and not o:IsA('TextBox') then
		local words = origOf(o, 'Text')
		local function dark(whole, q, c)
			c = darkText(c)
			return c and ('color=%s#%s%s'):format(q, c:ToHex(), q) or whole
		end
		local new = words
		if onPanel then
			new = new:gsub('(color=(["\'])#(%x%x%x%x%x%x)%2)', function(whole, q, code)
				return dark(whole, q, hex(code))
			end)
			new = new:gsub('(color=(["\'])rgb%(%s*(%d+)%s*,%s*(%d+)%s*,%s*(%d+)%s*%)%2)', function(whole, q, red, green, blue)
				return dark(whole, q, Color3.fromRGB(tonumber(red), tonumber(green), tonumber(blue)))
			end)
		end
		put(o, r, 'Text', words, new ~= words and new or nil)
		listen(o, r, 'Text')
	end
end

local function themeImage(o, r)
	local id = idOf(o)
	if not id or not o.Parent or T.light and r.dark then
		return
	end
	local color = origOf(o, 'ImageColor3')
	local _, s, v = color:ToHSV()
	local black = s < 0.2 and v < 0.1
	local holder = o.Parent
	local want
	if (SIDE[id] or BAND[id]) and black then
		if not T.light then
			want = fill(o, BLACK)
		else
			local alpha = origOf(o, 'ImageTransparency')
			if BAND[id] or alpha < 0.02 then -- a band behind a title
				want = T.row
			else -- the edge of its parent: same colour, and as see-through as that
				local own = holder:IsA('GuiObject') and not isPanel[holder] and not PANEL_NAMES[holder.Name]
					and origOf(holder, 'BackgroundTransparency') < 0.9 and fill(holder, origOf(holder, 'BackgroundColor3'))
				want = own or T.panel
				r.alpha = true
				put(o, r, 'ImageTransparency', alpha, own and math.min(alpha, T.rowAlpha) or lightAlpha())
			end
		end
	elseif BAND[id] or TINT[id] then
		if s >= 0.2 then
			want = fill(o, color)
		elseif black and T.light then
			want = T.row
		end
	else
		local tab = holder and holder.Parent
		if not (ICON[id] or tab and tab.Name == 'Tabs') then
			return
		end
		want = textColor(o, color, ground(o))
	end
	put(o, r, 'ImageColor3', color, want)
	listen(o, r, 'ImageColor3')
end

local function themeStroke(o, r)
	local holder = o.Parent
	if not holder or T.light and r.dark then
		return
	end
	if isText(holder) and o.ApplyStrokeMode == Enum.ApplyStrokeMode.Contextual then -- an outline around letters
		if T.light then
			local was = origOf(o, 'Enabled')
			local want -- stays nil unless the letters turn dark
			if was and ground(holder) == 'panel' then
				want = false
			end
			put(o, r, 'Enabled', was, want)
		end
		return
	end
	local color = origOf(o, 'Color')
	local _, s, v = color:ToHSV()
	local want
	if s < 0.2 then
		if T.light then
			want = v < 0.72 and T.line or nil
		else
			want = v < 0.35 and fill(o, color) or nil
		end
	else
		want = fill(o, color)
	end
	put(o, r, 'Color', color, want)
	listen(o, r, 'Color')
end

-- one object. Safe to call again at any time: it always starts from the game's own values.
function theme(o, r)
	if o:IsA('UIStroke') then
		themeStroke(o, r)
		return
	elseif o:IsA('UIGradient') then
		-- on black a gradient shows nothing, on white it would: make it plain
		local holder = o.Parent
		if T.light and not r.dark and holder and holder:IsA('GuiObject') and origOf(holder, 'BackgroundTransparency') < 0.9 then
			local _, sort = fill(holder, origOf(holder, 'BackgroundColor3'))
			local was = origOf(o, 'Color')
			put(o, r, 'Color', was, sort == 'panel' and ColorSequence.new(WHITE) or nil)
		end
		return
	elseif not o:IsA('GuiObject') then
		return
	end
	local alpha = origOf(o, 'BackgroundTransparency')
	if T.light and r.dark then -- stays dark; only made solid enough for the white panel under it
		if r.dark == 'tile' and alpha < 0.9 then
			local _, s, v = origOf(o, 'BackgroundColor3'):ToHSV()
			put(o, r, 'BackgroundTransparency', alpha, s < 0.2 and v < 0.35 and not NO_FILL[o.Name] and math.min(alpha, 0.3) or nil)
		end
	elseif alpha < 1 or o:IsA('GuiButton') then
		local color = origOf(o, 'BackgroundColor3')
		local want, sort = fill(o, color)
		put(o, r, 'BackgroundColor3', color, want)
		listen(o, r, 'BackgroundColor3')
		if T.light and not isPanel[o] then
			local a
			if want and sort == 'panel' and alpha < 0.9 then
				if PANEL_NAMES[o.Name] then
					a, r.alpha = lightAlpha(), true
				else
					a = math.min(alpha, want == T.panel and 0.05 or T.rowAlpha)
				end
			end
			put(o, r, 'BackgroundTransparency', alpha, a)
			listen(o, r, 'BackgroundTransparency')
		end
	end
	if isText(o) then
		themeText(o, r)
	elseif isImage(o) then
		themeImage(o, r)
	elseif o:IsA('ScrollingFrame') then
		local c = origOf(o, 'ScrollBarImageColor3')
		put(o, r, 'ScrollBarImageColor3', c, isGold(c) and T.accent or nil)
	end
end

---------------------------------------------------------------- going through the windows
local SKIP = { -- item slots and lists of them, and what floats over the world
	ItemSlot = true, ItemSlots = true, Slots = true, ItemEntry = true, SelectedItems = true, ReturnedCrystals = true, EquipmentSlot = true,
	EnemyDialogue = true, EnemyAlert = true,
}
local FLOATS = { Dungeon = true, WaveDefense = true } -- in these only the windows, not the counters
local function skip(o)
	local name, holder = o.Name, o.Parent
	if o:GetAttribute('SB2NoTheme') == true or SKIP[name] or o:IsA('ViewportFrame') then
		return true
	end
	local at = holder and holder.Name
	if name == 'Inventory' and at == 'InventoryFrame' then -- the item lists themselves
		return true
	elseif FLOATS[at] and (name == 'Info' or name == 'Countdown') then
		return true
	end
	return isImage(o) and idOf(o) == SLOT
end
local STAY_DARK = { CosmeticTags = true, AnimPacks = true } -- tiles of pictures and coloured titles
local function darkness(o) -- does this stay dark on a light theme?
	local p = o.Parent
	local pr = p and rec[p]
	if pr and pr.dark then
		return pr.dark
	elseif not p then
		return nil
	elseif STAY_DARK[p.Name] or p.Name == 'Container' and p.Parent and p.Parent.Name == 'Skills' then
		return 'tile'
	elseif isImage(p) and p.Image ~= '' and p.ImageTransparency < 0.7 then
		local id = idOf(p)
		if not (id and (SIDE[id] or BAND[id] or TINT[id] or ICON[id])) then
			return 'pic' -- lies on a picture
		end
	end
	local back = p:FindFirstChild('Background')
	return back and back:IsA('ImageLabel') and back.Image ~= '' and 'pic' or nil
end

local queue, working = {}, false
local count = 0
local push
local UPGRADE = { Count = true, Hint = true, AddCrystal = true, SubtractCrystal = true, AddScroll = true, SubtractScroll = true }
local function walk(o, my)
	if gen ~= my or rec[o] or not o.Parent then
		return
	end
	if (o.Name == 'CrystalSlot' or o.Name == 'ScrollSlot') and o.Parent and o.Parent.Name == 'Options' then
		-- the Upgrade window: these have their number and buttons beside the picture
		for _, x in ipairs(o:GetChildren()) do
			if UPGRADE[x.Name] and x:IsA('GuiObject') then
				local mid = x.AbsolutePosition + x.AbsoluteSize / 2 - o.AbsolutePosition
				if x:IsA('GuiButton') or mid.X < 0 or mid.Y < 0 or mid.X > o.AbsoluteSize.X or mid.Y > o.AbsoluteSize.Y then
					walk(x, my)
				end
			end
		end
		return
	end
	local gui = o:IsA('GuiObject')
	if not gui and not (o:IsA('UIStroke') or o:IsA('UIGradient') or o:IsA('Folder')) or skip(o) then
		return
	end
	local r = { p = {}, c = {}, dark = darkness(o) }
	rec[o] = r
	if gui and not o.Visible then -- later, when it shows. Also keeps the game's hidden templates clean: it copies those.
		r.c.Visible = o:GetPropertyChangedSignal('Visible'):Connect(function()
			if gen == my and rec[o] == r and o.Visible then
				release(o, r)
				rec[o] = nil
				push(o)
			end
		end)
		return
	end
	theme(o, r)
	count += 1
	if count % 150 == 0 then
		task.wait()
		if gen ~= my then
			return
		end
	end
	if o:IsA('Frame') or o:IsA('ScrollingFrame') or o:IsA('Folder') or o:IsA('CanvasGroup') then
		r.c.ChildAdded = o.ChildAdded:Connect(function(x)
			if gen == my then
				push(x)
			end
		end)
	end
	for _, x in ipairs(o:GetChildren()) do
		walk(x, my)
	end
end
local function work(my)
	local i = 1
	while gen == my and i <= #queue do
		local o = queue[i]
		i += 1
		if o.Parent then
			local ok, err = pcall(walk, o, my)
			if not ok then
				fail(err)
				return
			end
		end
	end
	if gen == my then
		table.clear(queue)
		working = false
	end
end
function push(o)
	if not active then
		return
	end
	queue[#queue + 1] = o
	if not working then
		working = true
		local my = gen
		-- two steps later in the same frame: the game and the other looks fill and style a new row first
		task.defer(function()
			task.defer(work, my)
		end)
	end
end

---------------------------------------------------------------- start / stop
-- The other looks remember what they find and put that back when they are switched off. They must never find our colours,
-- so while one of them is switched the theme is taken off for a moment.
local NEIGHBOURS = { 'SB2MenuLook', 'SB2CraftLook', 'SB2TradeLook', 'SB2ItemCard' }
local hooked = {}
local start, stop
local pauses, paused = 0, false
local function hookAll()
	for _, key in ipairs(NEIGHBOURS) do
		local m = G[key]
		if type(m) == 'table' and type(m.set) == 'function' and not hooked[m] then
			local real = m.set
			local function mine(want, ...)
				if not (active or paused) or (want == true) == (m.on == true) then
					return real(want, ...)
				end
				pauses += 1
				local my = pauses
				if active then
					stop(true)
					paint(S.ui, S.dark)
				end
				paused = true
				task.delay(2, function() -- they work spread over a second or so
					if pauses == my and S.on and S.ui then
						start()
						paint(S.ui, S.dark)
					end
				end)
				return real(want, ...)
			end
			m.set = mine
			hooked[m] = { real = real, mine = mine }
		end
	end
end

function stop(keepHooks)
	gen += 1
	active, working = false, false
	queue = {}
	local old = rec
	rec = {}
	for o, r in pairs(old) do
		release(o, r)
	end
	table.clear(isPanel)
	if not keepHooks then
		pauses += 1
		paused = false
		for m, h in pairs(hooked) do
			if m.set == h.mine then
				m.set = h.real
			end
		end
		table.clear(hooked)
	end
end

function start()
	if T == THEMES.SB2 then
		return
	end
	gen += 1
	active, paused, count = true, false, 0
	local my, ui = gen, S.ui
	for _, p in ipairs(PANELS) do
		local o = find(ui, p[1])
		if o then
			isPanel[o] = true
		end
	end
	hookAll()
	for _, list in ipairs({ WINDOWS, MORE }) do
		for _, name in ipairs(list) do
			local w = ui:FindFirstChild(name)
			if w then
				push(w)
			end
		end
	end
	task.spawn(function() -- forget rows the game has thrown away
		while true do
			task.wait(15)
			if gen ~= my then
				return
			end
			hookAll()
			local all = {}
			for o in pairs(rec) do
				all[#all + 1] = o
			end
			for i, o in ipairs(all) do
				local r = rec[o]
				if r and not o:IsDescendantOf(ui) then -- put back first: it may only be set aside and return later
					release(o, r)
					rec[o] = nil
				end
				if i % 400 == 0 then
					task.wait()
					if gen ~= my then
						return
					end
				end
			end
		end
	end)
end

function fail(err)
	S.lastError = tostring(err)
	warn('[MenuTheme] turned off, back to the game\'s own look: ' .. S.lastError)
	task.defer(function()
		S.set(false)
	end)
end

-- the bigger SAO parts (round menu buttons, health bar) are files of their own, only loaded when that theme is picked
local function parts(want)
	for key, file in pairs({ SB2SaoMenu = 'SaoMenu.lua', SB2SaoHud = 'SaoHud.lua' }) do
		local ok, err = pcall(function()
			local path = 'PlayerTools/' .. file
			if want and type(G[key]) ~= 'table' and type(isfile) == 'function' and isfile(path) then
				local f, why = loadstring(readfile(path), '=' .. file)
				if not f then
					error(why, 0)
				end
				f()
			end
			local m = G[key]
			if type(m) == 'table' and type(m.set) == 'function' then
				task.spawn(function()
					local fine, why = pcall(m.set, want)
					if not fine then
						S.lastError = file .. ': ' .. tostring(why)
					end
				end)
			end
		end)
		if not ok then
			S.lastError = file .. ': ' .. tostring(err)
		end
	end
end

function S.setTheme(name)
	local t = THEMES[name]
	if not t then
		return false
	end
	G.SB2MenuThemeName = name
	if t == T then
		return true
	end
	if S.on and S.ui then
		stop() -- with the old theme still set: everything back to the game's own first
		T, S.theme, S.colors = t, name, t
		parts(name == 'SAO')
		local ok, err = pcall(start)
		if not ok then
			fail(err)
		end
		paint(S.ui, S.dark)
	else
		T, S.theme, S.colors = t, name, t
	end
	return true
end
function S.setDarkness(n)
	S.dark = math.clamp(tonumber(n) or 70, 0, 150)
	G.SB2MenuDarkness = S.dark
	if S.on and S.ui then
		paint(S.ui, S.dark)
		if active and T.light then -- the soft edges and small windows follow
			for o, r in pairs(rec) do
				if r.alpha then
					pcall(theme, o, r)
				end
			end
		end
	end
end
function S.set(want)
	want = want == true
	if want == S.on then
		return
	end
	S.on = want
	S.token += 1
	local my = S.token
	if not want then
		for _, c in ipairs(conns) do
			c:Disconnect()
		end
		table.clear(conns)
		stop()
		if T == THEMES.SAO then
			parts(false)
		end
		if S.ui and S.ui.Parent then
			paint(S.ui, 100)
		end
		S.ui = nil
		return
	end
	task.spawn(function()
		local ui
		repeat -- wait for the game's own loading screen
			ui = PG:FindFirstChild('CardinalUI')
			if not (ui and ui.Enabled) then
				task.wait(1)
			end
			if not S.on or S.token ~= my then
				return
			end
		until ui and ui.Enabled
		local home = ui:WaitForChild('PlayerUI')
		if not S.on or S.token ~= my then
			return
		end
		S.ui = home
		for _, name in ipairs(WINDOWS) do
			local w = S.ui:FindFirstChild(name)
			if w then -- painted again each time it opens, in case another look changed it
				conns[#conns + 1] = w:GetPropertyChangedSignal('Visible'):Connect(function()
					if w.Visible then
						paint(S.ui, S.dark)
					end
				end)
			end
		end
		if T == THEMES.SAO then
			parts(true)
		end
		local ok, err = pcall(start)
		if not ok then
			fail(err)
			return
		end
		paint(S.ui, S.dark)
	end)
end

print('[MenuTheme] loaded ' .. VERSION)
