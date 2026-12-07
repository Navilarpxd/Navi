-- [[ Rscripts Risk Notice ]]
-- This script is not verified by rscripts.net. Deal with caution.
--
-- Stay safe:
--   • Never log in on unofficial Roblox sites or lookalike domains.
--   • Real Roblox links use roblox.com (check the .com ending).
--   • Treat fake Roblox login / "claim reward" pages as phishing.
-- [[ End Rscripts Risk Notice ]]
-- ScriptVerse Solara compat (auto)
do
	local g = (getgenv and getgenv()) or _G
	local C = rawget(g, "SVCompat")
	if type(C) ~= "table" or not C.__svcompat then
		local function executorName()
			local ok, n = pcall(function()
				return (identifyexecutor and identifyexecutor()) or (getexecutorname and getexecutorname()) or ""
			end)
			return (ok and tostring(n) or ""):lower()
		end
		local exec = executorName()
		local isSolara = exec:find("solara", 1, true) ~= nil
			or exec:find("xeno", 1, true) ~= nil
			or exec:find("micro", 1, true) ~= nil
		local realRequire = require
		C = {
			__svcompat = true,
			Executor = exec,
			IsSolara = isSolara,
			AllowRequire = true,
			AllowHooks = (not isSolara) and typeof(hookmetamethod) == "function",
			AllowGc = typeof(getgc) == "function",
			AllowDrawing = typeof(Drawing) == "table" and typeof(Drawing.new) == "function",
			rawRequire = realRequire,
		}
		function C.softRequire(mod)
			if mod == nil then return nil end
			-- Always try real require first (Flamework hubs need it).
			-- Only learn Solara-broken after the engine errors.
			local ok, res = pcall(realRequire, mod)
			if ok then return res end
			local err = string.lower(tostring(res))
			if err:find("cannot require", 1, true)
				or err:find("cast string to bool", 1, true)
				or err:find("unable to cast", 1, true)
			then
				C.IsSolara = true
				C.AllowRequire = false
			end
			return nil
		end
		C.require = C.softRequire
		C.rawRequire = realRequire
		function C.child(parent, ...)
			local cur = parent
			for i = 1, select("#", ...) do
				if typeof(cur) ~= "Instance" then return nil end
				cur = cur:FindFirstChild((select(i, ...)))
			end
			return cur
		end
		function C.softDrawing(class)
			if not C.AllowDrawing then return nil end
			local ok, obj = pcall(Drawing.new, class)
			return ok and obj or nil
		end
		function C.canHook() return C.AllowHooks == true end
		function C.canGc() return C.AllowGc == true end
		g.SVCompat = C
	end
end
local require = (function()
	local g = (getgenv and getgenv()) or _G
	local C = rawget(g, "SVCompat")
	if type(C) == "table" and type(C.require) == "function" then
		return C.require
	end
	return require
end)()

--[[
  ScriptVerse - Steal An Egg
  PlaceId: 107778070777162

  Autofarm - walk steal, plot return, eggs/pets/base automation.
  Client AC: freeze detection tables (filtergc / gmatch+GetFullName) before movement.
]]

local PLACE_ID = 107778070777162
local genv = (getgenv and getgenv()) or _G

if type(genv.SV_SAE_SHUTDOWN) == "function" then
	pcall(genv.SV_SAE_SHUTDOWN)
	task.wait(0.1)
end
if genv.SV_SAE_RUNNING then
	local __svLast = genv.SV_SAE_HEARTBEAT
	if type(__svLast) == "number" and (tick() - __svLast) > 8 then
		-- previous run died without cleaning up: auto-reset its stuck state
		genv.SV_SAE_RUNNING = nil
		genv.SV_SAE_HEARTBEAT = nil
	else
		warn("[ScriptVerse] A previous Steal An Egg run is still active. Reset it first by executing: genv.SV_SAE_RUNNING = nil")
		return
	end
end
genv.SV_SAE_RUNNING = true
genv.SV_SAE_HEARTBEAT = tick()
print("[ScriptVerse] Steal An Egg - loading...")

local __svMainOk, __svMainErr = pcall(function()

-- Client detection bypass (Steal An Egg / Grow a Chicken Fighter) - credits Killa
local function bypassClientDetections()
	if typeof(filtergc) ~= "function" or typeof(debug) ~= "table" or typeof(debug.getupvalues) ~= "function" then
		return false, "no filtergc"
	end
	local ok, fn = pcall(function()
		return filtergc("function", {
			Constants = { "gmatch", "GetFullName" },
		}, true)
	end)
	if not ok or type(fn) ~= "function" then
		return false, "filter miss"
	end
	local setMeta = (typeof(setrawmetatable) == "function" and setrawmetatable)
		or (typeof(setmetatable) == "function" and setmetatable)
	if not setMeta then
		return false, "no setmeta"
	end
	local blocked = 0
	local okUv, ups = pcall(debug.getupvalues, fn)
	if not okUv or type(ups) ~= "table" then
		return false, "no upvalues"
	end
	for _, tbl in pairs(ups) do
		if typeof(tbl) == "table" then
			local okSet = pcall(setMeta, tbl, {
				__newindex = function() end,
			})
			if okSet then
				blocked += 1
			end
		end
	end
	return blocked > 0, blocked
end

local acOk, acInfo = bypassClientDetections()
if acOk then
	print("[ScriptVerse] Client AC bypassed (" .. tostring(acInfo) .. " tables)")
else
	warn("[ScriptVerse] Client AC bypass skipped: " .. tostring(acInfo))
end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TeleportService = game:GetService("TeleportService")
local VirtualUser = game:GetService("VirtualUser")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local HttpService = game:GetService("HttpService")

local LocalPlayer = Players.LocalPlayer or Players.PlayerAdded:Wait()
local HAS_DRAWING = typeof(Drawing) == "table" or typeof(Drawing) == "userdata"

-- UI lives in PlayerGui only. Steal is walk + proximity prompt.

local function pinUiToPlayerGui()
	return LocalPlayer:WaitForChild("PlayerGui")
end

local SVUI = genv.SVUI or _G.SVUI
if not SVUI then
	pinUiToPlayerGui()
	-- SVUI library embedded inline (no network / loadstring dependency)
	local ok, lib = pcall(function()
		return (function()
local v0=string.char;local v1=string.byte;local v2=string.sub;local v3=bit32 or bit ;local v4=v3.bxor;local v5=table.concat;local v6=table.insert;local function v7(v42,v43) local v44={};for v366=1, #v42 do v6(v44,v0(v4(v1(v2(v42,v366,v366 + 1 )),v1(v2(v43,1 + (v366% #v43) ,1 + (v366% #v43) + 1 )))%256 ));end return v5(v44);end pcall(function() local v45=(getgenv and getgenv()) or _G ;if ((type(v45.SVCompat)==v7("\197\194\217\41\227","\126\177\163\187\69\134\219\167")) and v45.SVCompat['__svcompat']) then return;end local function v46() local v367,v368=pcall(function() return (identifyexecutor and identifyexecutor()) or (getexecutorname and getexecutorname()) or "" ;end);return ((v367 and tostring(v368)) or ""):lower();end local v47=v46();local v48=v47:find(v7("\48\194\38\196\238\34","\156\67\173\74\165"),1,true)~=nil ;local v49=require;local v50={[v7("\11\136\90\0\191\41\75\36\182\93","\38\84\215\41\118\220\70")]=true,[v7("\117\14\39\17\235\68\25\48","\158\48\118\66\114")]=v47,[v7("\130\55\35\57\127\164\233\170","\155\203\68\112\86\19\197")]=v48,[v7("\103\209\58\243\87\74\224\233\83\212\36\249","\152\38\189\86\156\32\24\133")]= not v48,[v7("\221\91\171\73\235\127\168\73\247\68","\38\156\55\199")]= not v48 and (typeof(hookmetamethod)=="function") ,[v7("\137\113\112\39\4\83\249","\35\200\29\28\72\115\20\154")]= not v48 and (typeof(getgc)==v7("\31\170\223\220\153\37\59\23","\84\121\223\177\191\237\76")) ,AllowDrawing=(typeof(Drawing)==v7("\175\87\203\172\63","\161\219\54\169\192\90\48\80")) and (typeof(Drawing.new)==v7("\79\87\14\38\93\75\15\43","\69\41\34\96")) };v50.softRequire=function(v369) if (v369==nil) then return nil;end if (v50['IsSolara'] and (typeof(v369)==v7("\149\205\196\30\3\37\191\198","\75\220\163\183\106\98"))) then return nil;end local v370,v371=pcall(v49,v369);return (v370 and v371) or nil ;end;v50['require']=v50.softRequire;v50.child=function(v372,...) local v373=v372;for v510=1,select("#",...) do if (typeof(v373)~=v7("\43\180\152\35\216\12\185\142","\185\98\218\235\87")) then return nil;end v373=v373:FindFirstChild((select(v510,...)));end return v373;end;v50.softDrawing=function(v374) if  not v50.AllowDrawing then return nil;end local v375,v376=pcall(Drawing.new,v374);return (v375 and v376) or nil ;end;v50.canHook=function() return v50.AllowHooks==true ;end;v50.canGc=function() return v50['AllowGc']==true ;end;local v57={};v50.unsupported=function(v377) local v378=tostring(v377 or "?" );if v57[v378] then return;end v57[v378]=true;warn(v7("\240\15\36\244\215\186\223\10\34\244\205\175\246","\202\171\92\71\134\190"),v378,"isn't supported on this executor");end;v45.SVCompat=v50;end);local v8=game:GetService(v7("\29\214\41\141\39\242\41\154\63\200\47\141","\232\73\161\76"));local v9=game:GetService(v7("\142\202\71\79\55\181\201\87\73\45\190\203\84\84\29\190","\126\219\185\34\61"));local v10=game:GetService(v7("\60\194\95\107\123\101\224","\135\108\174\62\18\30\23\147"));local v11=game:GetService(v7("\149\230\56\206\63\187\58","\167\214\137\74\171\120\206\83"));local v12=game:GetService("HttpService");local v13=game:GetService(v7("\185\229\60\110\253\181\157\249\49\88","\199\235\144\82\61\152"));local v14=v10.LocalPlayer or v10['PlayerAdded']:Wait() ;local v15=workspace['CurrentCamera'];local v16="https://scriptversekey.xyz/logo.png";local function v17() local v60,v61=pcall(function() return v12:GenerateGUID();end);if (v60 and (type(v61)==v7("\20\2\171\34\9\17","\75\103\118\217")) and ( #v61>0)) then return v61;end v60,v61=pcall(function() return v12:GenerateGUID(false);end);if (v60 and (type(v61)==v7("\212\64\98\29\183\25","\126\167\52\16\116\217")) and ( #v61>0)) then return v61;end return tostring(math.floor(os.clock() * 1000000 ))   .. tostring(math.random(100000,999999)) ;end local v18={[v7("\234\41","\156\168\78\64\224\212\121")]=Color3.fromRGB(12,13,14),[v7("\52\251\183\200\6\237\160","\174\103\142\197")]=Color3.fromRGB(20,21,24),[v7("\101\61\77\62\36\93\253\4","\152\54\72\63\88\69\62")]=Color3.fromRGB(25,27,31),[v7("\246\203\252\88\209\214","\60\180\164\142")]=Color3.fromRGB(37,38,40),[v7("\108\91\29\61","\114\56\62\101\73\71\141")]=Color3.fromRGB(232,236,244),[v7("\149\252\207\193\188","\164\216\137\187")]=Color3.fromRGB(154,157,164),[v7("\243\229\50\183\168\234","\107\178\134\81\210\198\158")]=Color3.fromRGB(45,90,158),[v7("\25\13\129\195\164\44\44\144\207\173\48\26","\202\88\110\226\166")]=Color3.fromRGB(74,126,199),[v7("\226\12\129\242\196\215\43\139\250","\170\163\111\226\151")]=Color3.fromRGB(30,48,80),[v7("\34\37\177\59\75\36\58","\73\113\80\210\88\46\87")]=Color3.fromRGB(47,184,122),[v7("\165\45\195\21\226\147","\135\225\76\173\114")]=Color3.fromRGB(220,80,80),[v7("\45\236\170\190\165\179\160","\199\122\141\216\208\204\221")]=Color3.fromRGB(212,168,42)};local function v19(v62,v63) local v64=Instance.new("UICorner");v64['CornerRadius']=UDim.new(0,v63 or 10 );v64['Parent']=v62;return v64;end local function v20(v67,v68,v69,v70) local v71=Instance.new("UIStroke");v71.Color=v68 or v18.Border ;v71.Thickness=v69 or 1 ;v71.Transparency=v70 or 0.15 ;v71['ApplyStrokeMode']=Enum['ApplyStrokeMode']['Border'];v71['Parent']=v67;return v71;end local function v21(v78,v79,v80,v81,v82) local v83=Instance.new("UIPadding");v83.PaddingTop=UDim.new(0,v79 or 0 );v83['PaddingRight']=UDim.new(0,v80 or v79 or 0 );v83.PaddingBottom=UDim.new(0,v81 or v79 or 0 );v83.PaddingLeft=UDim.new(0,v82 or v80 or v79 or 0 );v83.Parent=v78;return v83;end local function v22(v89,v90,v91,v92,v93) local v94=v8:Create(v89,TweenInfo.new(v91 or 0.2 ,v92 or Enum.EasingStyle.Quint ,v93 or Enum.EasingDirection['Out'] ),v90);v94:Play();return v94;end local function v23(v95) local v96=v95;while typeof(v96)==v7("\132\211\3\228\121\248\174\216","\150\205\189\112\144\24")  do if (v96:IsA(v7("\22\135\173\73\1\134\54\5\44","\112\69\228\223\44\100\232\113")) or (v96.Name==v7("\230\16\5\223\185\100\161\193\22","\230\180\127\103\179\214\28"))) then return true;end v96=v96['Parent'];end return false;end local function v24(v97) pcall(function() if v97:IsA(v7("\171\16\86\105\230\75\229\143\17","\128\236\101\63\38\132\33")) then v97.BackgroundTransparency=1;v97.BorderSizePixel=0;v97['Active']=false;end end);end local function v25(v98) pcall(function() if (syn and syn.protect_gui) then syn.protect_gui(v98);elseif protect_gui then protect_gui(v98);end end);local v99=false;pcall(function() if (type(gethui)~=v7("\170\188\31\71\162\226\192\162","\175\204\201\113\36\214\139")) then return;end local v381=gethui();if (typeof(v381)~=v7("\110\194\38\200\5\73\207\48","\100\39\172\85\188")) then return;end if (v381:IsA(v7("\158\123\171\133\54\163\95\172\137","\83\205\24\217\224")) or (v381.Name==v7("\212\202\207\49\233\221\234\40\239","\93\134\165\173")) or v23(v381) or v381:IsDescendantOf(v10)) then return;end v98.Parent=v381;v99=true;end);if  not v99 then local v511=pcall(function() v98['Parent']=v11;end);if  not v511 then pcall(function() v98.Parent=v14:WaitForChild("PlayerGui");end);end end v24(v98);end local function v26(v100) v100.Image=v16;task.defer(function() pcall(function() if  not writefile then return;end local v512=game:HttpGet(v16);if ((type(v512)~=v7("\173\230\211\203\52\201","\30\222\146\161\162\90\174\210")) or ( #v512<50)) then return;end local v513=v7("\214\77\98\3\245\90\70\15\247\93\117\63\204\98\127\13\234\0\96\4\226","\106\133\46\16");writefile(v513,v512);local v514=getcustomasset or getsynasset or getasset ;if v514 then v100.Image=v514(v513);end end);end);end local function v27() return (v15 and v15['ViewportSize']) or Vector2.new(1280,720) ;end local function v28() local v102=v27();return (v102.X<520) or (v9.TouchEnabled and (v102['X']<900)) ;end local function v29(v103,v104) v104=v104 or v103 ;local v105,v106,v107;v103['InputBegan']:Connect(function(v383) if ((v383.UserInputType==Enum['UserInputType']['MouseButton1']) or (v383.UserInputType==Enum.UserInputType.Touch)) then v105=true;v106=v383.Position;v107=v104.Position;v383.Changed:Connect(function() if (v383.UserInputState==Enum['UserInputState'].End) then v105=false;end end);end end);v9.InputChanged:Connect(function(v384) if (v105 and ((v384.UserInputType==Enum.UserInputType.MouseMovement) or (v384['UserInputType']==Enum.UserInputType.Touch))) then local v902=v384.Position-v106 ;v104['Position']=UDim2.new(v107['X'].Scale,v107.X.Offset + v902.X ,v107['Y'].Scale,v107.Y.Offset + v902.Y );end end);end local v30={[v7("\111\41\125\248\85\87\75","\32\56\64\19\156\58")]={},_flags={}};v30.Theme=v18;v30.SetTheme=function(v108,v109) if (type(v109)~=v7("\78\201\231\90\95","\224\58\168\133\54\58\146")) then return;end for v385,v386 in pairs(v109) do if (typeof(v386)==v7("\122\89\71\242\103\213","\107\57\54\43\157\21\230\231")) then v18[v385]=v386;end end end;v30.Notify=function(v110,v111) v111=v111 or {} ;local v112=v111['Title'] or "ScriptVerse" ;local v113=v111['Content'] or v111.Description or "" ;local v114=v111.Duration or 3.5 ;local v115=v111['Color'] or v18.AccentBright ;local v116=v110._notifyHost;if ( not v116 or  not v116['Parent']) then local v515=Instance.new(v7("\232\136\3\240\188\210\232\206\130","\175\187\235\113\149\217\188"));v515['Name']=v7("\15\153\180\101\205\118\108\53\169\152","\24\92\207\225\44\131\25");v515.IgnoreGuiInset=true;v515.ResetOnSpawn=false;v515['DisplayOrder']=10000;v515['ZIndexBehavior']=Enum.ZIndexBehavior.Sibling;v25(v515);v116=Instance.new(v7("\109\193\185\65\30","\29\43\179\216\44\123"));v116['Name']=v7("\149\214\51\88","\44\221\185\64");v116.BackgroundTransparency=1;v116['AnchorPoint']=Vector2.new(1,1);v116.Position=UDim2.new(1, -16,1, -16);v116.Size=UDim2.new(0,300,1, -32);v116.Parent=v515;local v528=Instance.new(v7("\52\206\100\86\96\21\203\73\70\124\20\243","\19\97\135\40\63"));v528['FillDirection']=Enum.FillDirection['Vertical'];v528.VerticalAlignment=Enum.VerticalAlignment['Bottom'];v528.HorizontalAlignment=Enum.HorizontalAlignment['Right'];v528.Padding=UDim.new(0,8);v528['Parent']=v116;v110._notifyHost=v116;v110['_notifyGui']=v515;end local v117=Instance.new(v7("\136\78\50\54\42","\81\206\60\83\91\79"));v117.BackgroundColor3=v18.Surface;v117.BorderSizePixel=0;v117['Size']=UDim2.new(1,0,0,0);v117.AutomaticSize=Enum['AutomaticSize'].Y;v117.BackgroundTransparency=1;v117.Parent=v116;v19(v117,12);v20(v117,v18.Border);v21(v117,12,14,12,14);local v126=Instance.new(v7("\104\185\209\127\42","\196\46\203\176\18\79\163\45"));v126.BorderSizePixel=0;v126.BackgroundColor3=v115;v126['Size']=UDim2.new(0,3,1,0);v126.Position=UDim2.fromOffset(0,0);v126.Parent=v117;v19(v126,2);local v132=Instance.new(v7("\140\39\102\10\8\250\237\189\46","\143\216\66\30\126\68\155"));v132['BackgroundTransparency']=1;v132.Size=UDim2.new(1, -8,0,18);v132.Position=UDim2.fromOffset(8,0);v132['Font']=Enum['Font'].GothamBold;v132.TextSize=13;v132.TextXAlignment=Enum.TextXAlignment.Left;v132['TextColor3']=v18.Text;v132['Text']=v112;v132['Parent']=v117;local v145=Instance.new(v7("\158\205\21\223\233\162\213\228\166","\129\202\168\109\171\165\195\183"));v145.BackgroundTransparency=1;v145.Size=UDim2.new(1, -8,0,0);v145['AutomaticSize']=Enum['AutomaticSize'].Y;v145['Position']=UDim2.fromOffset(8,20);v145.Font=Enum['Font'].Gotham;v145['TextSize']=12;v145.TextXAlignment=Enum['TextXAlignment'].Left;v145['TextYAlignment']=Enum.TextYAlignment['Top'];v145.TextWrapped=true;v145['TextColor3']=v18.Muted;v145['Text']=v113;v145.Parent=v117;v22(v117,{BackgroundTransparency=0},0.25);task.delay(v114,function() if (v117 and v117.Parent) then v22(v117,{[v7("\0\89\52\211\217\6\233\55\86\51\236\204\21\232\49\72\54\202\219\26\229\59","\134\66\56\87\184\190\116")]=1},0.2);task.wait(0.22);v117:Destroy();end end);end;v30.SetFlag=function(v162,v163,v164) if ((type(v163)==v7("\47\37\27\178\23\236","\85\92\81\105\219\121\139\65")) and (v163~="")) then v162['_flags'][v163]=v164;end end;v30.GetFlag=function(v165,v166) return v165['_flags'][v166];end;v30.CreateWindow=function(v167,v168) v168=v168 or {} ;local v169=v168['Title'] or v7("\206\176\66\76\108\203\203\182\66\86\121","\191\157\211\48\37\28") ;local v170=v168.SubTitle or v168.Subtitle or "" ;local v171=v28();local v172=v168['Width'] or (v171 and math.clamp(math.floor(v27()['X'] * 0.94 ),300,440)) or 560 ;local v173=v168.Height or (v171 and math.clamp(math.floor(v27()['Y'] * 0.72 ),360,520)) or 420 ;local v174=(v171 and 96) or 148 ;for v387,v388 in ipairs(v167.Windows) do if ((v388._title==v169) and v388['Gui'] and v388.Gui.Parent) then v388:Destroy();end end local v175=Instance.new(v7("\236\28\230\25\63\209\56\225\21","\90\191\127\148\124"));v175.Name=v7("\75\177\27\62\71","\119\24\231\78")   .. tostring(v17()):gsub(v7("\199\26","\113\226\77\197\42\188\32"),""):sub(1,12) ;v175['IgnoreGuiInset']=true;v175['ResetOnSpawn']=false;v175.ZIndexBehavior=Enum.ZIndexBehavior.Sibling;v175['DisplayOrder']=5000;v25(v175);local v182=Instance.new(v7("\25\23\250\163\59\5\211\167\53\3\228","\213\90\118\148"));v182.Name=v7("\108\39\186\82\66\76","\45\59\78\212\54");v182.AnchorPoint=Vector2.new(0.5,0.5);v182.Position=UDim2.fromScale(0.5,0.5);v182.Size=UDim2.fromOffset(v172,v173);v182['BackgroundColor3']=v18.Bg;v182.BorderSizePixel=0;v182.GroupTransparency=0;v182.ClipsDescendants=true;v182.Parent=v175;v19(v182,16);v20(v182,v18.Border,1,0.1);local v193=Instance.new(v7("\37\127\176\130\156\43\142\255\30\69\151\153\135\39\163\228","\144\112\54\227\235\230\78\205"));v193.MinSize=Vector2.new(280,300);v193['MaxSize']=Vector2.new(720,640);v193['Parent']=v182;local v197=Instance.new(v7("\149\58\14\241\213","\59\211\72\111\156\176"));v197.Name=v7("\102\130\226\41\75\149","\77\46\231\131");v197.BackgroundColor3=v18.Surface;v197.BorderSizePixel=0;v197['Size']=UDim2.new(1,0,0,52);v197.Parent=v182;local v204=Instance.new(v7("\156\70\183\77\191","\32\218\52\214"));v204['BackgroundColor3']=v18['Border'];v204['BorderSizePixel']=0;v204.Size=UDim2.new(1,0,0,1);v204['Position']=UDim2.new(0,0,1, -1);v204['Parent']=v197;local v211=Instance.new(v7("\103\26\48\175\244\156\68\88\75\27","\58\46\119\81\200\145\208\37"));v211.BackgroundColor3=v18['Surface2'];v211['BackgroundTransparency']=0;v211.Size=UDim2.fromOffset(30,30);v211['Position']=UDim2.fromOffset(14,11);v211['ScaleType']=Enum.ScaleType.Fit;v211.Parent=v197;v19(v211,8);v21(v211,3,3,3,3);v26(v211);local v220=Instance.new("TextLabel");v220['BackgroundTransparency']=1;v220.Position=UDim2.fromOffset(54,8);v220.Size=UDim2.new(1, -140,0,20);v220.Font=Enum.Font['GothamBold'];v220.TextSize=16;v220.TextXAlignment=Enum.TextXAlignment.Left;v220['TextColor3']=v18.Text;v220['TextTruncate']=Enum.TextTruncate['AtEnd'];v220['RichText']=true;if v169:lower():find("scriptverse",1,true) then v220['Text']='Script<font color="#4A7EC7">Verse</font>';else v220.Text=v169;end v220.Parent=v197;local v235=Instance.new(v7("\31\137\40\184\133\188\52\46\128","\86\75\236\80\204\201\221"));v235['BackgroundTransparency']=1;v235.Position=UDim2.fromOffset(54,28);v235.Size=UDim2.new(1, -140,0,16);v235.Font=Enum.Font.Gotham;v235['TextSize']=12;v235.TextXAlignment=Enum['TextXAlignment'].Left;v235.TextColor3=v18.Muted;v235.TextTruncate=Enum.TextTruncate.AtEnd;v235.Text=v170;v235['Parent']=v197;local function v250(v389,v390) local v391=Instance.new(v7("\70\68\111\145\220\158\102\85\120\139","\235\18\33\23\229\158"));v391.AnchorPoint=Vector2.new(1,0.5);v391.Position=UDim2.new(1,v389,0.5,0);v391.Size=UDim2.fromOffset(30,30);v391['BackgroundColor3']=v18.Surface2;v391.BorderSizePixel=0;v391['AutoButtonColor']=false;v391['Font']=Enum.Font.GothamBold;v391['TextSize']=14;v391.TextColor3=v18.Muted;v391.Text=v390;v391.Parent=v197;v19(v391,8);v391.MouseEnter:Connect(function() v22(v391,{[v7("\114\187\194\176\87\168\206\174\94\190\226\180\92\181\211\232","\219\48\218\161")]=v18['AccentDim'],[v7("\208\116\100\93\248\64\236\235\99\47","\128\132\17\28\41\187\47")]=v18.Text},0.15);end);v391['MouseLeave']:Connect(function() v22(v391,{[v7("\35\51\5\49\90\19\61\19\52\89\34\61\10\53\79\82","\61\97\82\102\90")]=v18.Surface2,[v7("\152\43\179\95\228\88\18\6\190\125","\105\204\78\203\43\167\55\126")]=v18['Muted']},0.15);end);return v391;end local v251=v250( -12,"X");local v252=v250( -48,"-");v29(v197,v182);local v253=Instance.new(v7("\131\184\34\19\22","\49\197\202\67\126\115\100\167"));v253.Name=v7("\21\84\219\48","\62\87\59\191\73\224\54");v253.BackgroundTransparency=1;v253.Position=UDim2.fromOffset(0,52);v253['Size']=UDim2.new(1,0,1, -52);v253.Parent=v182;local v259=Instance.new(v7("\193\16\251\196\226","\169\135\98\154"));v259.Name="SidebarShell";v259.BackgroundColor3=v18.Surface;v259['BorderSizePixel']=0;v259['Size']=UDim2.new(0,v174,1,0);v259['ClipsDescendants']=true;v259['Parent']=v253;local v266=Instance.new(v7("\237\101\37\89\248","\168\171\23\68\52\157\83"));v266['BackgroundColor3']=v18['Border'];v266['BorderSizePixel']=0;v266.Size=UDim2.new(0,1,1,0);v266['Position']=UDim2.new(1, -1,0,0);v266['ZIndex']=2;v266['Parent']=v259;local v273=Instance.new(v7("\199\114\231\162\41\33\142\250\118\211\191\36\32\130","\231\148\17\149\205\69\77"));v273.Name="Sidebar";v273['BackgroundTransparency']=1;v273.BorderSizePixel=0;v273['Size']=UDim2.fromScale(1,1);v273['CanvasSize']=UDim2.new(0,0,0,0);v273.AutomaticCanvasSize=Enum.AutomaticSize['Y'];v273.ScrollBarThickness=2;v273['ScrollBarImageColor3']=v18.Accent;v273['ScrollingDirection']=Enum['ScrollingDirection']['Y'];v273.Parent=v259;local v287=Instance.new(v7("\181\142\235\242\68\235\172\166\222\244\66\235","\159\224\199\167\155\55"));v287['Padding']=UDim.new(0,6);v287.SortOrder=Enum['SortOrder'].LayoutOrder;v287['Parent']=v273;v21(v273,10,8,10,8);local v292=Instance.new(v7("\209\225\61\223\242","\178\151\147\92"));v292.Name=v7("\175\242\66\38\23\66\110\164\242\95\38","\26\236\157\44\82\114\44");v292.BackgroundTransparency=1;v292['Position']=UDim2.fromOffset(v174,0);v292.Size=UDim2.new(1, -v174,1,0);v292.ClipsDescendants=true;v292['Parent']=v253;local v299=Instance.new(v7("\30\43\205\79\8\59\193\79\37\32","\59\74\78\181"));v299.Name=v7("\23\212\73\78\188\55\212\120\79\177\39\221\95","\211\69\177\58\58");v299['AutoButtonColor']=false;v299.Visible=false;v299.AnchorPoint=Vector2.new(0,0.5);v299['Position']=UDim2.new(0,16,0.5,0);v299['Size']=UDim2.fromOffset(148,48);v299.BackgroundColor3=v18['Surface'];v299['BorderSizePixel']=0;v299.Text="";v299['ZIndex']=50;v299['Parent']=v175;v19(v299,14);v20(v299,v18.AccentBright,1,0.25);local v312=Instance.new(v7("\145\247\120\248\236","\171\215\133\25\149\137"));v312.BackgroundColor3=v18.Accent;v312['BackgroundTransparency']=0.85;v312['BorderSizePixel']=0;v312['Size']=UDim2.fromScale(1,1);v312['ZIndex']=50;v312.Parent=v299;v19(v312,14);local v319=Instance.new(v7("\200\197\51\253\234\28\253\64\228\196","\34\129\168\82\154\143\80\156"));v319['BackgroundTransparency']=1;v319.Size=UDim2.fromOffset(30,30);v319.Position=UDim2.fromOffset(10,9);v319.ScaleType=Enum['ScaleType']['Fit'];v319.ZIndex=51;v319['Parent']=v299;v26(v319);local v327=Instance.new("TextLabel");v327.BackgroundTransparency=1;v327.Position=UDim2.fromOffset(46,8);v327.Size=UDim2.new(1, -54,0,16);v327.Font=Enum['Font'].GothamBold;v327.TextSize=12;v327.TextXAlignment=Enum.TextXAlignment.Left;v327['TextColor3']=v18['Text'];v327.TextTruncate=Enum.TextTruncate.AtEnd;v327['Text']=v7("\182\177\33\2\88\90\191\128\160\32\14","\233\229\210\83\107\40\46");v327.ZIndex=51;v327.Parent=v299;local v341=Instance.new("TextLabel");v341['BackgroundTransparency']=1;v341['Position']=UDim2.fromOffset(46,24);v341.Size=UDim2.new(1, -54,0,14);v341['Font']=Enum['Font']['Gotham'];v341.TextSize=10;v341.TextXAlignment=Enum.TextXAlignment['Left'];v341.TextColor3=v18['AccentBright'];v341.Text="Tap to restore";v341.ZIndex=51;v341.Parent=v299;v29(v299,v299);local v355={[v7("\230\87\59","\101\161\34\82\182")]=v175,[v7("\218\2\86\234","\78\136\109\57\158\187\130\226")]=v182,[v7("\28\42\251\243\50\58","\145\94\95\153")]=v299,[v7("\194\217\29\193\66\178","\215\157\173\116\181\46")]=v169,_tabs={},[v7("\10\167\142\254\223\54\160\142\246","\186\85\212\235\146")]=nil,[v7("\253\140\31\240\48\227\81\216\132\18","\56\162\225\118\158\89\142")]=false,[v7("\99\19\201\188\43\218\80\0","\184\60\101\160\207\66")]=true};v355.SetVisible=function(v406,v407) v406['_visible']=(v407 and true) or false ;if v406._minimized then v182['Visible']=false;v299['Visible']=v406._visible;else v182['Visible']=v406['_visible'];v299.Visible=false;end end;v355.Minimize=function(v409,v410) if (v410==nil) then v410= not v409['_minimized'];end v409._minimized=(v410 and true) or false ;if v409._minimized then v182['Visible']=false;v299['Visible']=v409._visible;v22(v299,{[v7("\19\131\127\183\54\144\115\169\63\134\72\174\48\140\111\172\48\144\121\178\50\155","\220\81\226\28")]=0},0.2);else v299.Visible=false;v182['Visible']=v409._visible;v22(v182,{[v7("\49\212\129\240\237\213\28\192\140\255\222\213\18\219\145\235\235\213\22\219\129\226","\167\115\181\226\155\138")]=0},0.15);end end;v355.Destroy=function(v412) if v175 then v175:Destroy();end end;v299.MouseButton1Click:Connect(function() v355:Minimize(false);end);v355.SelectTab=function(v413,v414) for v542,v543 in ipairs(v413._tabs) do local v544=v543==v414 ;v543._page['Visible']=v544;if v543._btn then v543['_btn'].BackgroundColor3=(v544 and v18['AccentDim']) or v18['Surface2'] ;if v543['_btnText'] then v543._btnText.TextColor3=(v544 and v18['Text']) or v18.Muted ;end if v543['_iconBadge'] then v543._iconBadge.BackgroundColor3=(v544 and v18['Accent']) or v18['AccentDim'] ;end if v543._iconImg then v543._iconImg.ImageColor3=(v544 and v18['Text']) or v18.AccentBright ;end if v543._indicator then v543['_indicator']['BackgroundTransparency']=(v544 and 0) or 1 ;end end end v413._selected=v414;end;local v360={[v7("\231\59\226","\166\130\66\135\60\27\17")]="rbxassetid://10723346959",[v7("\81\89\203\103","\80\36\42\174\21")]=v7("\92\18\47\123\93\3\50\110\71\20\109\53\1\65\103\45\26\71\100\45\29\65\96\44","\26\46\112\87"),[v7("\172\48\174\102\172","\212\217\67\203\20\223\223\37")]=v7("\168\143\176\211\169\158\173\198\179\137\242\157\245\220\248\133\238\218\251\133\233\217\250\132","\178\218\237\200"),[v7("\172\180\246","\176\214\213\134")]=v7("\230\175\174\213\187\69\92\224\164\178\142\231\25\8\164\250\230\141\255\3\11\164\254\227","\57\148\205\214\180\200\54"),[v7("\19\254\33\61\96\27\233\44","\22\114\157\85\84")]=v7("\214\201\11\197\78\229\173\208\194\23\158\18\185\249\148\156\67\157\10\163\250\148\152\70","\200\164\171\115\164\61\150"),[v7("\173\227\12\87\135","\227\222\148\99\37")]=v7("\33\80\74\247\234\32\87\70\255\253\105\29\29\167\169\100\1\6\175\174\102\6\10\160","\153\83\50\50\150"),swords="rbxassetid://10734975692",[v7("\78\115\103\8\122\165\74\78","\45\61\22\19\124\19\203")]=v7("\211\16\21\244\17\99\188\213\27\9\175\77\63\232\145\69\94\161\91\37\233\146\66\84","\217\161\114\109\149\98\16"),home=v7("\0\34\32\125\175\103\23\52\49\120\230\59\93\113\104\43\236\45\69\117\105\37\239\45","\20\114\64\88\28\220"),[v7("\51\14\202","\221\81\97\178\212\152\176")]=v7("\223\229\5\250\9\222\226\9\242\30\151\168\82\170\74\154\183\68\172\66\159\179\68\172","\122\173\135\125\155"),hammer=v7("\150\195\24\184\44\34\205\144\200\4\227\112\126\153\212\150\82\234\107\97\157\215\151\80","\168\228\161\96\217\95\81"),[v7("\207\208\60\91\42\67","\55\187\177\78\60\79")]="rbxassetid://10734931806",[v7("\62\197\74\231\74","\224\77\174\63\139\38\175")]=v7("\150\67\64\47\151\82\93\58\141\69\2\97\203\16\8\121\215\21\1\120\214\17\14\118","\78\228\33\56"),[v7("\198\123\179\17\145","\229\174\30\210\99")]=v7("\9\239\158\80\254\46\60\15\228\130\11\162\114\104\75\186\212\2\185\108\108\72\189\212","\89\123\141\230\49\141\93"),[v7("\254\112\230","\42\147\17\150\108\112")]=v7("\29\164\53\126\244\251\10\178\36\123\189\167\64\247\125\40\180\188\87\254\123\45\183\186","\136\111\198\77\31\135"),sparkles="rbxassetid://10734966248",[v7("\17\29\166\68","\201\98\105\199\54\221\132\119")]=v7("\171\14\155\32\17\38\169\173\5\135\123\77\122\253\233\91\208\117\91\99\250\235\88\219","\204\217\108\227\65\98\85"),[v7("\77\215\244\247\63","\160\62\163\149\133\76")]=v7("\196\162\21\46\208\197\165\25\38\199\140\239\66\126\147\129\243\89\118\149\128\242\89\119","\163\182\192\109\79"),[v7("\32\52\1\201\249","\149\84\70\96\160")]=v7("\42\4\21\236\43\21\8\249\49\2\87\162\119\87\93\186\108\81\94\181\106\81\88\189","\141\88\102\109"),[v7("\167\65\203\121\22\46","\161\211\51\170\16\122\93\53")]=v7("\233\172\170\41\232\189\183\60\242\170\232\103\180\255\226\127\175\249\225\112\169\249\231\120","\72\155\206\210"),[v7("\81\115\90\10","\83\38\26\52\110")]="rbxassetid://10747382750",wand=v7("\74\21\63\71\75\4\34\82\81\19\125\9\23\70\119\17\12\64\116\17\14\66\113\19","\38\56\119\71"),[v7("\245\227\89\219\32","\54\147\143\56\182\69")]="rbxassetid://10723376114",[v7("\215\148\237\72","\191\182\225\159\41")]=v7("\57\16\48\84\152\148\199\63\27\44\15\196\200\147\123\69\120\12\220\210\144\123\65\125","\162\75\114\72\53\235\231"),[v7("\156\48\69\251","\98\236\92\36\130\51")]=v7("\182\27\20\187\86\187\176\36\173\29\86\245\10\249\229\103\247\77\84\226\19\250\225\104","\80\196\121\108\218\37\200\213"),[v7("\23\97\7\113\72\6","\234\96\19\98\31\43\110")]="rbxassetid://10747383470",[v7("\21\23\91\194\160\118","\235\102\127\50\167\204\18")]=v7("\66\163\237\34\87\61\85\181\252\39\30\97\31\240\165\116\23\122\9\244\164\123\16\121","\78\48\193\149\67\36"),crosshair=v7("\34\28\152\25\82\35\27\148\17\69\106\81\207\73\17\103\78\217\64\16\104\75\211\76","\33\80\126\224\120"),[v7("\235\169\14\193\76\237\172","\60\140\200\99\164")]=v7("\149\246\28\39\177\148\241\16\47\166\221\187\75\119\242\208\166\87\117\251\210\163\84\126","\194\231\148\100\70"),[v7("\75\67\215\166","\168\38\44\161\195\150")]="rbxassetid://10734900011",[v7("\147\244\141\102\32\225\184\17\131\253\144\98","\118\224\156\226\22\80\136\214")]=v7("\80\236\65\129\81\253\92\148\75\234\3\207\13\191\9\215\17\186\0\213\16\186\14\217","\224\34\142\57"),[v7("\205\175\202\205","\110\190\199\165\189\19\145\61")]="rbxassetid://10734952479",[v7("\217\234\101\252","\167\186\139\23\136\235")]=v7("\8\183\144\12\9\166\141\25\19\177\210\66\85\228\216\90\73\225\209\88\72\225\223\84","\109\122\213\232"),[v7("\253\255\173\32\254\254\172\55\236\246\165","\80\142\151\194")]=v7("\17\196\111\77\16\213\114\88\10\194\45\3\76\151\39\27\80\146\46\25\81\148\32\31","\44\99\166\23"),[v7("\108\246\42\61\50\163\121","\196\28\151\73\86\83")]=v7("\225\1\49\17\145\75\29\98\250\7\115\95\205\9\72\33\160\87\112\64\219\13\76\38","\22\147\99\73\112\226\56\120"),[v7("\186\112\238\249","\237\216\21\130\149")]=v7("\144\76\71\94\163\218\91\150\71\91\5\255\134\15\210\25\15\6\231\158\11\213\30\11","\62\226\46\63\63\208\169"),[v7("\243\16\70\150\30\1\60","\62\133\121\53\227\127\109\79")]=v7("\2\22\42\244\197\189\167\4\29\54\175\153\225\243\64\67\96\166\133\250\244\73\65\107","\194\112\116\82\149\182\206"),[v7("\42\189\94\14\201\244\1\43","\110\89\200\44\120\160\130")]=v7("\185\193\83\71\80\89\62\89\162\199\17\9\12\27\107\26\255\148\24\30\16\30\108\29","\45\203\163\43\38\35\42\91"),[v7("\217\140\208\47\130\187","\52\178\229\188\67\231\201")]=v7("\51\67\72\5\228\79\38\53\72\84\94\184\19\114\113\22\3\80\174\11\118\117\25\6","\67\65\33\48\100\151\60"),[v7("\207\235\175\193\246\205","\147\191\135\206\184")]=v7("\150\42\190\192\203\64\183\144\33\162\155\151\28\227\212\127\246\152\143\6\224\212\123\243","\210\228\72\198\161\184\51"),world="rbxassetid://10734886202",misc=v7("\36\75\235\17\96\221\51\93\250\20\41\129\121\24\163\71\32\154\111\28\163\67\35\151","\174\86\41\147\112\19")};local function v361(v416) if ((type(v416)~=v7("\72\20\159\2\43\8","\203\59\96\237\107\69\111\113")) or (v416=="")) then return v360['home'];end if string.find(v416,v7("\54\20\180\224\34\227\210\48","\183\68\118\204\129\81\144"),1,true) then return v416;end local v417=tonumber(v416);if v417 then return "rbxassetid://"   .. tostring(v417) ;end local v418=string.lower(v416):gsub("%s+","");return v360[v418] or v360.home ;end pcall(function() local v419=game:GetService(v7("\45\162\126\240\14\140\26\157\98\235\29\139\10\168\98","\226\110\205\16\132\107"));local v420={};for v546,v547 in pairs(v360) do table.insert(v420,v547);end task.spawn(function() pcall(function() v419:PreloadAsync(v420);end);end);end);v355.CreateTab=function(v421,v422) v422=v422 or {} ;local v423=v422.Title or v422['Name'] or v7("\223\194\226","\33\139\163\128\185") ;local v424=v361(v422.Icon or v423 );local v425= #v421['_tabs'] + 1 ;local v426=Instance.new(v7("\99\93\28\202\117\77\16\202\88\86","\190\55\56\100"));v426.BackgroundColor3=v18['Surface2'];v426.BorderSizePixel=0;v426['AutoButtonColor']=false;v426.Size=UDim2.new(1,0,0,(v171 and 44) or 40 );v426.Text="";v426.LayoutOrder=v425;v426['Parent']=v273;v19(v426,10);local v435=Instance.new(v7("\112\189\61\19\22","\147\54\207\92\126\115\131"));v435['BackgroundColor3']=v18['AccentDim'];v435['BorderSizePixel']=0;v435.Size=UDim2.fromOffset(26,26);v435.Position=UDim2.fromOffset(8,(v171 and 9) or 7 );v435.Parent=v426;v19(v435,8);local v442=Instance.new(v7("\36\60\52\122\8\82\12\51\48\113","\30\109\81\85\29\109"));v442['BackgroundTransparency']=1;v442.AnchorPoint=Vector2.new(0.5,0.5);v442['Position']=UDim2.fromScale(0.5,0.5);v442.Size=UDim2.fromOffset(18,18);v442['Image']=v424;v442.ImageColor3=v18.AccentBright;v442.ImageTransparency=0;v442['ScaleType']=Enum['ScaleType'].Fit;v442.Parent=v435;pcall(function() v442.ResampleMode=Enum.ResamplerMode['Default'];end);local v454=Instance.new(v7("\203\116\76\162\26\223\254\250\125","\156\159\17\52\214\86\190"));v454.BackgroundTransparency=1;v454.Position=UDim2.fromOffset(40,0);v454['Size']=UDim2.new(1, -46,1,0);v454.Font=Enum['Font']['GothamMedium'];v454['TextSize']=(v171 and 12) or 13 ;v454['TextColor3']=v18.Muted;v454.TextXAlignment=Enum.TextXAlignment.Left;v454['TextTruncate']=Enum.TextTruncate.AtEnd;v454.Text=v423;v454['Parent']=v426;local v469=Instance.new(v7("\136\253\188\177\171","\220\206\143\221"));v469.BackgroundColor3=v18.AccentBright;v469.BorderSizePixel=0;v469['Size']=UDim2.new(0,3,0.55,0);v469.AnchorPoint=Vector2.new(0,0.5);v469['Position']=UDim2.new(0,0,0.5,0);v469['BackgroundTransparency']=1;v469['Parent']=v426;v19(v469,2);local v477=Instance.new(v7("\181\126\63\24\212\192\219\136\122\11\5\217\193\215","\178\230\29\77\119\184\172"));v477['Name']=v7("\193\191\8\36","\152\149\222\106\123\23")   .. v423 ;v477['BackgroundTransparency']=1;v477.Size=UDim2.fromScale(1,1);v477['CanvasSize']=UDim2.new(0,0,0,0);v477.AutomaticCanvasSize=Enum.AutomaticSize.Y;v477['ScrollBarThickness']=3;v477.ScrollBarImageColor3=v18.AccentBright;v477['BorderSizePixel']=0;v477.Visible=false;v477.Parent=v292;v21(v477,12,14,16,14);local v489=Instance.new(v7("\232\15\218\74\166\201\10\247\90\186\200\50","\213\189\70\150\35"));v489['Padding']=UDim.new(0,10);v489['SortOrder']=Enum.SortOrder.LayoutOrder;v489['Parent']=v477;local v494={[v7("\112\87\96\6","\104\47\53\20")]=v426,_btnText=v454,[v7("\156\69\130\19\178\45\162\72\134\25","\111\195\44\225\124\220")]=v435,[v7("\231\79\3\124\165\130\213\65","\203\184\38\96\19\203")]=v442,[v7("\6\122\119\69\199\58\114\109\78\220","\174\89\19\25\33")]=v469,_page=v477,_order=0,Title=v423};local function v495() v494['_order']=v494['_order'] + 1 ;return v494['_order'];end local function v496(v551) local v552=Instance.new(v7("\9\0\83\67\242","\107\79\114\50\46\151\231"));v552.BackgroundColor3=v18.Surface;v552.BorderSizePixel=0;v552.Size=UDim2.new(1,0,0,v551 or 44 );v552.LayoutOrder=v495();v552.Parent=v477;v19(v552,10);v20(v552,v18.Border,1,0.35);return v552;end v494.CreateSection=function(v559,v560) local v561=Instance.new(v7("\31\180\180\36\143","\160\89\198\213\73\234\89\215"));v561.BackgroundTransparency=1;v561['Size']=UDim2.new(1,0,0,24);v561.LayoutOrder=v495();v561.Parent=v477;local v566=Instance.new(v7("\124\116\172\234\233\73\115\177\242","\165\40\17\212\158"));v566.BackgroundTransparency=1;v566['Size']=UDim2.fromScale(1,1);v566['Font']=Enum['Font'].GothamBold;v566.TextSize=13;v566['TextXAlignment']=Enum['TextXAlignment'].Left;v566.TextColor3=v18['AccentBright'];v566.RichText=true;local v577=tostring(v560 or "Section" );if v577:find("<",1,true) then v566['Text']=v577;else v566['Text']=string.upper(v577);end v566.Parent=v561;return v561;end;v494.CreateDivider=function(v579) local v580=Instance.new(v7("\195\203\9\62\35","\70\133\185\104\83"));v580.BackgroundTransparency=1;v580.Size=UDim2.new(1,0,0,8);v580.LayoutOrder=v495();v580['Parent']=v477;local v585=Instance.new(v7("\34\87\69\39\204","\169\100\37\36\74"));v585['BackgroundColor3']=v18.Border;v585['BorderSizePixel']=0;v585.Size=UDim2.new(1,0,0,1);v585['Position']=UDim2.new(0,0,0.5,0);v585.Parent=v580;return v580;end;v494.CreateParagraph=function(v592,v593) v593=v593 or {} ;local v594=v496(0);v594.AutomaticSize=Enum.AutomaticSize.Y;v21(v594,12,12,12,12);local v597=Instance.new(v7("\52\130\186\68\44\134\160\85\12","\48\96\231\194"));v597['BackgroundTransparency']=1;v597.Size=UDim2.new(1,0,0,18);v597['Font']=Enum['Font'].GothamBold;v597.TextSize=14;v597.TextXAlignment=Enum['TextXAlignment']['Left'];v597.TextColor3=v18.Text;v597.Text=v593.Title or v7("\225\84\8\34","\227\168\58\110\77\121\184\207") ;v597['Parent']=v594;local v609=Instance.new(v7("\79\57\167\84\157\218\115\160\119","\197\27\92\223\32\209\187\17"));v609.BackgroundTransparency=1;v609['Position']=UDim2.fromOffset(0,22);v609.Size=UDim2.new(1,0,0,0);v609['AutomaticSize']=Enum.AutomaticSize.Y;v609['Font']=Enum.Font['Gotham'];v609.TextSize=13;v609.TextWrapped=true;v609['TextXAlignment']=Enum['TextXAlignment']['Left'];v609.TextColor3=Color3.fromRGB(180,184,192);v609.Text=v593.Content or v593['Description'] or "" ;v609.Parent=v594;return v594;end;v494.CreateLabel=function(v622,v623) return v622:CreateParagraph({[v7("\55\86\215\247\6","\155\99\63\163")]=tostring(v623 or "" ),[v7("\161\222\175\153\188\138\150","\228\226\177\193\237\217")]=""});end;v494.CreateButton=function(v624,v625) v625=v625 or {} ;local v626=v496(44);local v627=Instance.new(v7("\0\181\59\242\22\165\55\242\59\190","\134\84\208\67"));v627.BackgroundColor3=v18.Accent;v627['BorderSizePixel']=0;v627['AutoButtonColor']=false;v627.Size=UDim2.new(1, -16,0,32);v627['Position']=UDim2.new(0,8,0.5,0);v627.AnchorPoint=Vector2.new(0,0.5);v627.Font=Enum.Font.GothamMedium;v627['TextSize']=14;v627.TextColor3=v18.Text;v627['Text']=v625.Title or v625.Name or "Button" ;v627['Parent']=v626;v19(v627,8);v627['MouseEnter']:Connect(function() v22(v627,{BackgroundColor3=v18.AccentBright},0.15);end);v627['MouseLeave']:Connect(function() v22(v627,{[v7("\49\173\133\87\20\190\137\73\29\168\165\83\31\163\148\15","\60\115\204\230")]=v18['Accent']},0.15);end);v627.MouseButton1Click:Connect(function() if v625.Callback then task.spawn(v625.Callback);end end);return {[v7("\212\63\255\68\226\34\255","\16\135\90\139")]=function(v917,v918) v627['Text']=tostring(v918);end};end;v494.CreateToggle=function(v642,v643) v643=v643 or {} ;local v644=v643.Default==true ;local v645=v643.Flag;local v646=v496(48);v21(v646,0,12,0,12);local v647=Instance.new(v7("\96\113\30\39\98\85\122\81\120","\24\52\20\102\83\46\52"));v647['BackgroundTransparency']=1;v647.Size=UDim2.new(1, -64,1,0);v647['Font']=Enum['Font']['GothamMedium'];v647['TextSize']=v643['TitleSize'] or 14 ;v647['TextXAlignment']=Enum.TextXAlignment['Left'];v647.TextColor3=v643['TitleColor'] or v18.Text ;local v656=v643.Title or v7("\240\32\38\35\3\193","\111\164\79\65\68") ;v647['RichText']=(v643['RichText']==true) or (tostring(v656):find("<",1,true)~=nil) ;v647.TextTruncate=(v647['RichText'] and Enum['TextTruncate'].None) or Enum.TextTruncate.AtEnd ;v647['Text']=v656;v647['Parent']=v646;local v661=Instance.new(v7("\242\220\155\202\12\255\210\205\140\208","\138\166\185\227\190\78"));v661.AutoButtonColor=false;v661.Text="";v661.AnchorPoint=Vector2.new(1,0.5);v661['Position']=UDim2.new(1,0,0.5,0);v661['Size']=UDim2.fromOffset(44,24);v661.BackgroundColor3=(v644 and v18.Accent) or v18.Surface2 ;v661.BorderSizePixel=0;v661['Parent']=v646;v19(v661,12);v20(v661,v18.Border,1,0.4);local v670=Instance.new(v7("\237\102\196\58\87","\121\171\20\165\87\50\67"));v670['BackgroundColor3']=v18['Text'];v670['BorderSizePixel']=0;v670.Size=UDim2.fromOffset(18,18);v670['AnchorPoint']=Vector2.new(0,0.5);v670['Position']=UDim2.new(0,(v644 and 22) or 3 ,0.5,0);v670.Parent=v661;v19(v670,9);local function v678(v920,v921) v644=(v920 and true) or false ;v22(v661,{[v7("\228\57\186\61\190\16\201\45\183\50\154\13\202\55\171\101","\98\166\88\217\86\217")]=(v644 and v18['Accent']) or v18.Surface2 },0.15);v22(v670,{[v7("\198\249\106\8\146\213\249\248","\188\150\150\25\97\230")]=UDim2.new(0,(v644 and 22) or 3 ,0.5,0)},0.15);if v645 then v30:SetFlag(v645,v644);end if ((v921~=false) and v643['Callback']) then task.spawn(v643.Callback,v644);end end v661['MouseButton1Click']:Connect(function() v678( not v644,true);end);if v645 then v30:SetFlag(v645,v644);end return {[v7("\233\140\75","\141\186\233\63\98\108")]=function(v922,v923) v678(v923,true);end,Get=function() return v644;end};end;v494.CreateSlider=function(v679,v680) v680=v680 or {} ;local v681=v680['Min'] or 0 ;local v682=v680['Max'] or 100 ;local v683=math.clamp(v680['Default'] or v681 ,v681,v682);local v684=v680['Decimals'] or 0 ;local v685=v680['Flag'];local v686=v496(64);v21(v686,8,12,8,12);local v687=Instance.new(v7("\197\239\52\162\9\240\232\41\186","\69\145\138\76\214"));v687.BackgroundTransparency=1;v687['Size']=UDim2.new(1, -56,0,18);v687.Font=Enum.Font['GothamMedium'];v687['TextSize']=14;v687.TextXAlignment=Enum.TextXAlignment['Left'];v687.TextColor3=v18.Text;v687.Text=v680['Title'] or v7("\67\195\128\141\186\4","\118\16\175\233\233\223") ;v687['Parent']=v686;local v699=Instance.new(v7("\191\129\45\175\194\138\127\142\136","\29\235\228\85\219\142\235"));v699['BackgroundTransparency']=1;v699['AnchorPoint']=Vector2.new(1,0);v699['Position']=UDim2.new(1,0,0,0);v699['Size']=UDim2.fromOffset(52,18);v699['Font']=Enum['Font'].GothamBold;v699.TextSize=13;v699.TextXAlignment=Enum['TextXAlignment']['Right'];v699['TextColor3']=v18.AccentBright;v699['Parent']=v686;local v712=Instance.new(v7("\27\198\187\208\114","\50\93\180\218\189\23\46\71"));v712.BackgroundColor3=v18['Surface2'];v712.BorderSizePixel=0;v712.Position=UDim2.new(0,0,0,32);v712.Size=UDim2.new(1,0,0,6);v712.Parent=v686;v19(v712,3);local v719=Instance.new(v7("\248\182\90\65\65","\40\190\196\59\44\36\188"));v719.BackgroundColor3=v18['AccentBright'];v719['BorderSizePixel']=0;v719.Size=UDim2.new((v683-v681)/math.max(v682-v681 ,9.999999974752427E-07) ,0,1,0);v719['Parent']=v712;v19(v719,3);local v725=Instance.new(v7("\26\87\221\185\255","\109\92\37\188\212\154\29"));v725.Name="Thumb";v725.BackgroundColor3=Color3.fromRGB(245,247,250);v725.BorderSizePixel=0;v725.Size=UDim2.fromOffset(16,16);v725.AnchorPoint=Vector2.new(0.5,0.5);v725['Position']=UDim2.new((v683-v681)/math.max(v682-v681 ,9.999999974752427E-07) ,0,0.5,0);v725.ZIndex=3;v725.Parent=v712;v19(v725,8);v20(v725,v18.AccentBright,2,0);local v734=Instance.new(v7("\48\234\188\215\19\79\16\251\171\205","\58\100\143\196\163\81"));v734.BackgroundTransparency=1;v734['Text']="";v734['Size']=UDim2.new(1,0,0,28);v734.Position=UDim2.new(0,0,0,20);v734['ZIndex']=4;v734['Parent']=v686;local function v741(v924) if (v684<=0) then return tostring(math.floor(v924 + 0.5 ));end return string.format("%."   .. tostring(v684)   .. "f" ,v924);end local function v742(v925,v926) v683=math.clamp(v925,v681,v682);local v927=(v683-v681)/math.max(v682-v681 ,9.999999974752427E-07) ;v719.Size=UDim2.new(v927,0,1,0);v725['Position']=UDim2.new(v927,0,0.5,0);v699.Text=v741(v683);if v685 then v30:SetFlag(v685,v683);end if ((v926~=false) and v680.Callback) then task.spawn(v680.Callback,v683);end end local v743=false;local function v744(v931) local v932=v712['AbsolutePosition']['X'];local v933=v712['AbsoluteSize'].X;local v934=math.clamp((v931-v932)/math.max(v933,1) ,0,1);v742(v681 + ((v682-v681) * v934) ,true);end v734['InputBegan']:Connect(function(v935) if ((v935.UserInputType==Enum['UserInputType'].MouseButton1) or (v935.UserInputType==Enum.UserInputType.Touch)) then v743=true;v744(v935.Position.X);end end);v9.InputChanged:Connect(function(v936) if (v743 and ((v936.UserInputType==Enum.UserInputType.MouseMovement) or (v936['UserInputType']==Enum.UserInputType.Touch))) then v744(v936.Position.X);end end);v9.InputEnded:Connect(function(v937) if ((v937.UserInputType==Enum['UserInputType']['MouseButton1']) or (v937['UserInputType']==Enum['UserInputType']['Touch'])) then v743=false;end end);v742(v683,false);return {[v7("\41\71\55","\110\122\34\67\195\95\41\133")]=function(v938,v939) v742(v939,true);end,[v7("\82\180\79","\182\21\209\59\42")]=function() return v683;end};end;v494.CreateDropdown=function(v745,v746) v746=v746 or {} ;local v747=v746.Values or v746.Options or {} ;local v748=v746.Multi==true ;local v749={};local v750=v746.Default;if v748 then if (type(v750)==v7("\163\86\199\17\36","\222\215\55\165\125\65")) then for v1053,v1054 in ipairs(v750) do v749[v1054]=true;end end else if (type(v750)==v7("\34\196\203\24\247\211","\42\76\177\166\122\146\161\141")) then v750=v747[v750];end if (v750==nil) then v750=v747[1];end end local v751=false;local v752=v746['Flag'];local v753=(v746.Icon~=nil) and (tostring(v746.Icon)~="") ;local v754=(v753 and v361(v746.Icon)) or nil ;local v755=Instance.new("Frame");v755['BackgroundColor3']=v18.Surface;v755['BorderSizePixel']=0;v755.Size=UDim2.new(1,0,0,48);v755['AutomaticSize']=Enum.AutomaticSize['Y'];v755.ClipsDescendants=true;v755.LayoutOrder=v495();v755.Parent=v477;v19(v755,10);v20(v755,v18.Border,1,0.35);v21(v755,8,10,8,10);local v765=0;if v753 then local v962=Instance.new("Frame");v962['BackgroundColor3']=v18.AccentDim;v962.BorderSizePixel=0;v962['Size']=UDim2.fromOffset(18,18);v962.Position=UDim2.fromOffset(0, -1);v962.Parent=v755;v19(v962,6);local v969=Instance.new(v7("\140\135\4\201\124\90\164\136\0\194","\22\197\234\101\174\25"));v969.BackgroundTransparency=1;v969['AnchorPoint']=Vector2.new(0.5,0.5);v969['Position']=UDim2.fromScale(0.5,0.5);v969.Size=UDim2.fromOffset(12,12);v969.Image=v754;v969.ImageColor3=v18.AccentBright;v969.ScaleType=Enum.ScaleType['Fit'];v969['Parent']=v962;v765=24;end local v766=Instance.new(v7("\25\49\189\200\90\174\213\131\33","\230\77\84\197\188\22\207\183"));v766['BackgroundTransparency']=1;v766['Position']=UDim2.fromOffset(v765,0);v766['Size']=UDim2.new(1, -v765,0,14);v766['Font']=Enum['Font']['Gotham'];v766['TextSize']=11;v766['TextXAlignment']=Enum.TextXAlignment['Left'];v766.TextColor3=v18.Muted;v766['Text']=v746.Title or v7("\221\6\201\236\136\174\231\59","\85\153\116\166\156\236\193\144") ;v766.Parent=v755;local v779=Instance.new(v7("\144\229\85\167\198\21\176\244\66\189","\96\196\128\45\211\132"));v779.AutoButtonColor=false;v779['BackgroundColor3']=v18['Surface2'];v779['BorderSizePixel']=0;v779['Position']=UDim2.fromOffset(0,18);v779.Size=UDim2.new(1,0,0,28);v779['Font']=Enum.Font.GothamMedium;v779['TextSize']=12;v779['TextColor3']=v18['Text'];v779['TextXAlignment']=Enum['TextXAlignment']['Left'];v779['TextTruncate']=Enum.TextTruncate['AtEnd'];v779.Text="";v779.Parent=v755;v19(v779,8);v21(v779,0,10,0,10);local v797=nil;if v753 then v797=Instance.new(v7("\28\128\122\88\215\131\181\218\48\129","\184\85\237\27\63\178\207\212"));v797.BackgroundTransparency=1;v797.AnchorPoint=Vector2.new(0,0.5);v797.Position=UDim2.new(0,8,0.5,0);v797.Size=UDim2.fromOffset(14,14);v797.Image=v754;v797['ImageColor3']=v18.AccentBright;v797.ScaleType=Enum['ScaleType'].Fit;v797['Parent']=v779;v779['TextXAlignment']=Enum.TextXAlignment.Left;local v992=v779:FindFirstChildOfClass(v7("\61\112\57\94\12\93\0\81\15","\63\104\57\105"));if v992 then v992.PaddingLeft=UDim.new(0,28);else v21(v779,0,10,0,28);end end local v798=Instance.new(v7("\45\149\165\73\14","\36\107\231\196"));v798['BackgroundColor3']=v18['Surface2'];v798['BorderSizePixel']=0;v798['Position']=UDim2.fromOffset(0,50);v798.Size=UDim2.new(1,0,0,0);v798.Visible=false;v798['ClipsDescendants']=true;v798.Parent=v755;v19(v798,8);local v806=Instance.new(v7("\110\182\176\136\81\185\171\137\90\147\176\134\80\176","\231\61\213\194"));v806.Name=v7("\36\168\51\102\58\174\47\124\5\161","\19\105\205\93");v806.BackgroundTransparency=1;v806['BorderSizePixel']=0;v806.ScrollBarThickness=4;v806.ScrollBarImageColor3=v18.Accent;v806.CanvasSize=UDim2.fromOffset(0,0);v806.AutomaticCanvasSize=Enum.AutomaticSize['Y'];v806.Size=UDim2.fromScale(1,1);v806.Parent=v798;local v817=Instance.new(v7("\156\33\242\136\44\189\36\223\152\48\188\28","\95\201\104\190\225"));v817['Padding']=UDim.new(0,2);v817.Parent=v806;v21(v806,4,4,4,4);local function v820() if v748 then local v1014={};for v1033,v1034 in ipairs(v747) do if v749[v1034] then table.insert(v1014,tostring(v1034));end end return (( #v1014>0) and table.concat(v1014,v7("\227\139","\174\207\171\161"))) or v746['Placeholder'] or v7("\222\251\1\246\251\195\163\176\67","\183\141\158\109\147\152") ;end return ((v750~=nil) and tostring(v750)) or v746['Placeholder'] or v7("\31\12\234\9\47\29\168\66\98","\108\76\105\134") ;end local function v821() if v752 then if v748 then local v1056={};for v1062,v1063 in ipairs(v747) do if v749[v1063] then table.insert(v1056,v1063);end end v30:SetFlag(v752,v1056);else v30:SetFlag(v752,v750);end end if v746.Callback then if v748 then local v1057={};for v1064,v1065 in ipairs(v747) do if v749[v1065] then table.insert(v1057,v1065);end end task.spawn(v746.Callback,v1057);else task.spawn(v746.Callback,v750);end end end local function v822(v940) v751=v940;v798.Visible=v751;if v751 then local v1015=10;local v1016=(math.min(v1015,math.max( #v747,1)) * 30) + 8 ;v798['Size']=UDim2.new(1,0,0,v1016);else v798.Size=UDim2.new(1,0,0,0);end end local function v823() for v993,v994 in ipairs(v806:GetChildren()) do if v994:IsA(v7("\223\192\169\245\236\254\209\165\238\192","\174\139\165\209\129")) then v994:Destroy();end end for v995,v996 in ipairs(v747) do local v997=Instance.new("TextButton");v997['AutoButtonColor']=false;v997.BackgroundColor3=v18.Surface;v997.BorderSizePixel=0;v997['Size']=UDim2.new(1,0,0,28);v997.Font=Enum.Font.Gotham;v997['TextSize']=12;v997['TextColor3']=v18['Text'];v997['TextXAlignment']=Enum.TextXAlignment.Left;v997['Text']=tostring(v996);v997.Parent=v806;v19(v997,6);v21(v997,0,8,0,(v753 and 28) or 8 );if v753 then local v1035=Instance.new(v7("\138\190\227\198\195\47\113\122\166\191","\24\195\211\130\161\166\99\16"));v1035.BackgroundTransparency=1;v1035.AnchorPoint=Vector2.new(0,0.5);v1035.Position=UDim2.new(0,8,0.5,0);v1035['Size']=UDim2.fromOffset(12,12);v1035['Image']=v754;v1035.ImageColor3=v18['AccentBright'];v1035.ScaleType=Enum.ScaleType['Fit'];v1035['Parent']=v997;end local v1012=(v748 and v749[v996]) or (v750==v996) ;if v1012 then v997.BackgroundColor3=v18.AccentDim;end v997['MouseButton1Click']:Connect(function() if v748 then v749[v996]= not v749[v996];v823();v779.Text=v820();v821();else v750=v996;v779.Text=v820();v822(false);v823();v821();end end);end end v779['Text']=v820();v823();v779.MouseButton1Click:Connect(function() v822( not v751);end);return {[v7("\117\6\253","\118\38\99\137\76\51")]=function(v942,v943) if (v748 and (type(v943)==v7("\233\39\7\30\12","\64\157\70\101\114\105"))) then v749={};for v1048,v1049 in ipairs(v943) do v749[v1049]=true;end else v750=v943;end v779['Text']=v820();v823();v821();end,Get=function() if v748 then local v1019={};for v1051,v1052 in ipairs(v747) do if v749[v1052] then table.insert(v1019,v1052);end end return v1019;end return v750;end,[v7("\114\173\161\241\21\83\160","\112\32\200\199\131")]=function(v945,v946,v947) if (type(v946)==v7("\56\81\94\180\198","\66\76\48\60\216\163\203")) then v747=v946;if  not v947 then if v748 then v749={};elseif (v750~=nil) then local v1066=false;for v1068,v1069 in ipairs(v747) do if (v1069==v750) then v1066=true;break;end end if  not v1066 then v750=v747[1];end else v750=v747[1];end end v779.Text=v820();v823();end end};end;v494.CreateInput=function(v825,v826) v826=v826 or {} ;local v827=v826['Flag'];local v828=v496(64);v21(v828,8,10,8,10);local v829=Instance.new(v7("\142\131\97\231\115\207\38\191\138","\68\218\230\25\147\63\174"));v829.BackgroundTransparency=1;v829['Size']=UDim2.new(1,0,0,14);v829.Font=Enum['Font'].Gotham;v829['TextSize']=11;v829.TextXAlignment=Enum['TextXAlignment']['Left'];v829['TextColor3']=v18['Muted'];v829.Text=v826['Title'] or v7("\132\36\67\89\162","\214\205\74\51\44") ;v829['Parent']=v828;local v841=Instance.new(v7("\206\73\250\232\85\245\84","\23\154\44\130\156"));v841['BackgroundColor3']=v18['Surface2'];v841.BorderSizePixel=0;v841['Position']=UDim2.fromOffset(0,20);v841['Size']=UDim2.new(1,0,0,28);v841.ClearTextOnFocus=false;v841['Font']=Enum.Font.Gotham;v841['TextSize']=13;v841['TextColor3']=v18['Text'];v841['PlaceholderColor3']=v18['Muted'];v841.PlaceholderText=v826['Placeholder'] or "" ;v841.Text=v826.Default or "" ;v841['TextXAlignment']=Enum.TextXAlignment['Left'];v841.Parent=v828;v19(v841,8);v21(v841,0,10,0,10);local function v859() local v948=v841.Text;if v827 then v30:SetFlag(v827,v948);end if v826['Callback'] then task.spawn(v826.Callback,v948);end end v841.FocusLost:Connect(function(v949) if (v949 or (v826.Finished~=false)) then v859();end end);if v827 then v30:SetFlag(v827,v841.Text);end return {[v7("\34\163\185","\115\113\198\205\206\86")]=function(v950,v951) v841['Text']=tostring(v951 or "" );v859();end,[v7("\163\82\234","\58\228\55\158")]=function() return v841.Text;end};end;v494.CreateKeybind=function(v860,v861) v861=v861 or {} ;local v862=v861['Default'];local v863=false;local v864=v496(48);v21(v864,0,12,0,12);local v865=Instance.new(v7("\128\140\200\58\16\172\55\177\133","\85\212\233\176\78\92\205"));v865.BackgroundTransparency=1;v865.Size=UDim2.new(1, -100,1,0);v865.Font=Enum.Font.GothamMedium;v865.TextSize=13;v865.TextXAlignment=Enum['TextXAlignment'].Left;v865.TextColor3=v18['Text'];v865['Text']=v861.Title or v7("\97\93\145\224\67\86\140","\130\42\56\232") ;v865['Parent']=v864;local v877=Instance.new(v7("\222\176\60\247\98\42\254\161\43\237","\95\138\213\68\131\32"));v877['AutoButtonColor']=false;v877.AnchorPoint=Vector2.new(1,0.5);v877.Position=UDim2.new(1,0,0.5,0);v877['Size']=UDim2.fromOffset(88,28);v877['BackgroundColor3']=v18['Surface2'];v877.BorderSizePixel=0;v877['Font']=Enum.Font['GothamMedium'];v877['TextSize']=12;v877.TextColor3=v18.Text;v877.Text=(v862 and tostring(v862.Name or v862 )) or v7("\4\39\175\70","\22\74\72\193\35") ;v877['Parent']=v864;v19(v877,8);v877.MouseButton1Click:Connect(function() v863=true;v877['Text']=v7("\98\55\170","\56\76\25\132");end);v9['InputBegan']:Connect(function(v954,v955) if  not v863 then if ( not v955 and v862 and (v954.UserInputType==Enum.UserInputType['Keyboard']) and (v954.KeyCode==v862)) then if v861.Callback then task.spawn(v861.Callback);end end return;end if (v954.UserInputType==Enum.UserInputType.Keyboard) then if (v954.KeyCode==Enum['KeyCode'].Escape) then v863=false;v877.Text=(v862 and v862['Name']) or v7("\112\206\165\35","\175\62\161\203\70") ;return;end v862=v954['KeyCode'];v863=false;v877['Text']=v862.Name;if v861.Changed then task.spawn(v861.Changed,v862);end end end);return {[v7("\27\216\215","\85\92\189\163\115")]=function() return v862;end};end;v426.MouseButton1Click:Connect(function() v355:SelectTab(v494);end);table.insert(v421._tabs,v494);if ( #v421._tabs==1) then v421:SelectTab(v494);end return v494;end;v251['MouseButton1Click']:Connect(function() v355:Destroy();end);v252.MouseButton1Click:Connect(function() v355:Minimize(true);end);if (v168.ToggleKey~=false) then local v892=v168.ToggleKey or Enum['KeyCode'].RightShift ;v9['InputBegan']:Connect(function(v956,v957) if v957 then return;end if (v956['KeyCode']==v892) then if v355._minimized then v355:Minimize(false);else v355:SetVisible( not v355._visible);end end end);end table.insert(v167.Windows,v355);v30:Notify({[v7("\29\165\36\52\44","\88\73\204\80")]=v7("\29\128\2\79\57\206\24\134\2\85\44","\186\78\227\112\38\73"),Content=v169   .. " loaded" ,[v7("\216\66\239\84\71\115\243\89","\26\156\55\157\53\51")]=2.2,[v7("\175\215\26\214\170","\48\236\184\118\185\216")]=v18['Success']});return v355;end;local v37=(getgenv and getgenv()) or _G ;pcall(function() local function v363(v507) if ((typeof(v507)~=v7("\204\179\68\36\206\58\230\184","\84\133\221\55\80\175")) or  not v507:IsA("ScreenGui")) then return;end local v508=v507['Name'];if ((v508==v7("\142\209\17\143\233\83\169\238\34\191","\60\221\135\68\198\167")) or (string.sub(v508,1,5)==v7("\221\139\205\170\125","\185\142\221\152\227\34"))) then v507:Destroy();end end local function v364(v509) if (typeof(v509)~=v7("\113\203\68\238\66\61\244\93","\151\56\165\55\154\35\83")) then return;end for v893,v894 in ipairs(v509:GetChildren()) do v363(v894);if (v894.Name==v7("\146\76\7\226\175\91\34\251\169","\142\192\35\101")) then for v1024,v1025 in ipairs(v894:GetChildren()) do v363(v1025);end end end end v364(v11);local v365=v14:FindFirstChild(v7("\230\121\40\186\226\158\139\3\223","\118\182\21\73\195\135\236\204"));if v365 then v364(v365);end if (type(gethui)==v7("\14\41\20\67\16\4\242\6","\157\104\92\122\32\100\109")) then local v895=gethui();if (typeof(v895)==v7("\138\168\220\222\60\41\142\174","\203\195\198\175\170\93\71\237")) then v364(v895);end end end);v37.SVUI=v30;v37.ScriptVerseUI=v30;v30.Compat=v37.SVCompat;return v30;
		end)()
	end)
	if ok and lib then
		SVUI = lib
	end
end
if not SVUI then
	warn("[ScriptVerse] SVUI failed to load")
	genv.SV_SAE_RUNNING = nil
	return
end

local Accent = Color3.fromRGB(120, 220, 160)
local OkGreen = Color3.fromRGB(120, 220, 140)
local WarnOrange = Color3.fromRGB(255, 140, 80)

local function softRequire(inst)
	if typeof(inst) ~= "Instance" then
		return nil
	end
	local ok, mod = pcall(require, inst)
	return ok and mod or nil
end

local Lib, Client, Util, Globals
local EggCmds, PlotCmds, Network, Guard, Lookup, Save, BaseUpgrade, AssetCmds, Constants, SpeedPowerProjection, TreadmillUtil
for __svTry = 1, 6 do
	pcall(function()
		Lib = ReplicatedStorage:WaitForChild("Library", 25)
		if not Lib then return end
		Client = Lib:WaitForChild("Client", 15)
		if not Client then return end
		Util = Lib:WaitForChild("Util", 15)
		if not Util then return end
		Globals = Lib:WaitForChild("Globals", 15)
		EggCmds = softRequire(Client:WaitForChild("EggCmds", 15))
		PlotCmds = softRequire(Client:WaitForChild("PlotCmds", 15))
		Network = softRequire(Client:WaitForChild("Network", 15))
		Guard = softRequire(Client:WaitForChild("ToolGameplayGuard", 15))
		Lookup = softRequire(Util:WaitForChild("GuardAreaLookupUtil", 15))
		Save = softRequire(Client:WaitForChild("Save", 15))
		BaseUpgrade = softRequire(Client:WaitForChild("BaseUpgradeClient", 15))
		AssetCmds = softRequire(Client:WaitForChild("AssetCmds", 15))
		Constants = softRequire(Globals and Globals:WaitForChild("Constants", 15) or nil)
		SpeedPowerProjection = softRequire(Client:FindFirstChild("SpeedPowerProjection"))
		TreadmillUtil = softRequire(Util:FindFirstChild("TreadmillUtil"))
	end)
	if EggCmds and PlotCmds and Guard and Lookup then
		break
	end
	if __svTry < 6 then
		warn(("[ScriptVerse] Modules not ready yet (try %d/6) - retry in 2s..."):format(__svTry))
		task.wait(2)
	end
end

if not EggCmds or not PlotCmds or not Guard or not Lookup then
	warn("[ScriptVerse] Steal An Egg modules unavailable (make sure you are in Steal An Egg and the place is fully loaded)")
	genv.SV_SAE_RUNNING = nil
	return
end

local NetMap = (Constants and Constants.NETWORK_MAP) or (Network and Network.NET_MAP)
local PivotKey = (NetMap and NetMap.ClientCharacter and NetMap.ClientCharacter.SET_PIVOT)
	or "ClientCharacter: SetPivot"
local ImpulseKey = (NetMap and NetMap.ClientCharacter and NetMap.ClientCharacter.BEGIN_IMPULSE)
	or "ClientCharacter: BeginImpulse"

local SeparationLine = nil
local cachedPlayPos, cachedSafePos

local function getSeparationLine()
	if SeparationLine and SeparationLine.Parent then
		return SeparationLine
	end
	local objs = Workspace:FindFirstChild("__OBJECTS") or Workspace:WaitForChild("__OBJECTS", 20)
	if not objs then
		return nil
	end
	local areas = objs:FindFirstChild("Areas")
	if not areas then
		return nil
	end
	SeparationLine = areas:FindFirstChild("SeparationLine")
	return SeparationLine
end

local function netInvoke(key, ...)
	if not Network or not key then
		return false
	end
	local args = table.pack(...)
	local ok, a = pcall(function()
		return Network.Invoke(key, table.unpack(args, 1, args.n))
	end)
	return ok and a == true
end

local function netFire(key, ...)
	if not Network or not key then
		return
	end
	local args = table.pack(...)
	pcall(function()
		Network.Fire(key, table.unpack(args, 1, args.n))
	end)
end

local conns = {}
local espPool = {}
local flyConn, noclipConn, infJumpConn

local State = {
	running = true,
	busy = false,
	busySince = nil,
	status = "Idle",

	carrying = false,

	instantSteal = false,
	autofarm = false,
	preferHighValue = true,
	autoReturn = true,
	autoDrop = false,
	serverHop = false,
	hopTarget = "",
	allAreas = true,
	areaCursor = 1,

	autoSellEggs = false,
	autoPlace = false,
	autoHatch = false,
	autoEquipBest = false,
	autoFuse = false,
	autoSellPets = false,
	neverSellMutated = true,
	neverSellEquipped = true,

	claimOffline = false,
	autoUpgrade = false,
	autoTreadmill = false,
	autoClaimIndex = false,
	autoGroupReward = false,
	autoBuyTrail = false,
	autoEquipTrail = false,
	autoEquipGear = false,

	espWorldEgg = false,
	espCarriedEgg = false,
	espGuard = false,
	espPet = false,
	espPlayer = false,
	espMachine = false,
	espPlot = false,

	speedOn = false,
	walkSpeed = 32,
	jumpOn = false,
	jumpPower = 80,
	infJump = false,
	noclip = false,
	fly = false,
	flySpeed = 32,
	antiAfk = true,

	travelSpeed = 16,
	lastSteal = 0,
	lastPlace = 0,
	lastHatch = 0,
	lastSell = 0,
	lastEquip = 0,
	lastUpgrade = 0,
	lastOffline = 0,
	lastIndex = 0,
	lastGroup = 0,
	lastTrail = 0,
	lastTreadmill = 0,
	lastFuse = 0,
	lastHop = 0,
	lastAfk = 0,
}

local function notify(title, content, color, dur)
	pcall(function()
		SVUI:Notify({
			Title = title,
			Content = content,
			Duration = dur or 2.2,
			Color = color or Accent,
		})
	end)
end

local function track(conn)
	table.insert(conns, conn)
	return conn
end

-- keepalive: marks this run active for the stale-run detector above
track(RunService.Heartbeat:Connect(function()
	genv.SV_SAE_HEARTBEAT = tick()
end))

if EggCmds and EggCmds.AreaEggCarryStateChanged and type(EggCmds.AreaEggCarryStateChanged.Connect) == "function" then
	track(EggCmds.AreaEggCarryStateChanged:Connect(function(payload)
		if payload and payload.IsCarrying == true then
			State.carrying = true
		elseif payload and payload.IsCarrying == false then
			State.carrying = false
		end
	end))
end

local function root()
	local char = LocalPlayer.Character
	return char and char:FindFirstChild("HumanoidRootPart")
end

local function hum()
	local char = LocalPlayer.Character
	return char and char:FindFirstChildOfClass("Humanoid")
end

local function zeroVel(part)
	if not part then
		return
	end
	part.AssemblyLinearVelocity = Vector3.zero
	part.AssemblyAngularVelocity = Vector3.zero
end

local function waitRoot(timeout)
	timeout = timeout or 15
	local char = LocalPlayer.Character
	if not char then
		char = LocalPlayer.CharacterAdded:Wait()
	end
	return char:WaitForChild("HumanoidRootPart", timeout)
end

local AssetsDirectory = nil
pcall(function()
	local Assets = require(ReplicatedStorage.Directory.Assets)
	AssetsDirectory = Assets and Assets.Directory
end)

local function burstPivot(cf, fires)
	local r = root()
	if not r or not cf then
		return
	end
	fires = fires or 2
	for _ = 1, fires do
		if Network and PivotKey then
			pcall(function()
				Network.Fire(PivotKey, cf)
			end)
		end
		r.CFrame = cf
		zeroVel(r)
		task.wait(0.014)
	end
end

local function smoothPath(goal, steps, firesPerStep)
	local r = root()
	if not r or not goal then
		return false
	end
	steps = steps or 16
	firesPerStep = firesPerStep or 2
	local from = r.Position
	for i = 1, steps do
		if not State.running then
			return false
		end
		r = root()
		if not r then
			return false
		end
		local p = from:Lerp(goal, i / steps)
		burstPivot(CFrame.new(p.X, math.max(p.Y, r.Position.Y), p.Z), firesPerStep)
	end
	return true
end

local function pivotTo(cf)
	burstPivot(cf, 3)
end

local function pivotPath(goal, steps)
	return smoothPath(goal, steps or 16, 2)
end

local function fastTp(cf)
	burstPivot(cf, 3)
	return true
end

local function lerpTp(from, to, steps)
	if typeof(to) == "Vector3" then
		return smoothPath(to, steps or 16, 2)
	end
	return smoothPath(to.Position, steps or 16, 2)
end

local function fastPath(goal, steps)
	local r = root()
	if not r or not goal then
		return false
	end
	steps = steps or 16
	local from = r.Position
	for i = 1, steps do
		if not State.running then
			return false
		end
		r = root()
		if not r then
			return false
		end
		local p = from:Lerp(goal, i / steps)
		local cf = CFrame.new(p.X, math.max(p.Y, r.Position.Y), p.Z)
		if Network and PivotKey then
			pcall(function()
				Network.Fire(PivotKey, cf)
			end)
		end
		r.CFrame = cf
		zeroVel(r)
		task.wait(0.009)
	end
	return true
end

local function travelTo(goal)
	local r = root()
	if not r then
		return false
	end
	if (r.Position - goal).Magnitude > 8 then
		smoothPath(goal, 18, 2)
	end
	burstPivot(CFrame.new(goal), 2)
	return true
end

local function inGameplay()
	if type(Guard.IsLocalPlayerInGameplayArea) == "function" then
		return Guard.IsLocalPlayerInGameplayArea() == true
	end
	return false
end

local function onGameplaySide(pos)
	local line = getSeparationLine()
	if not line or not pos then
		return false
	end
	if type(Lookup.IsInGameplaySide) == "function" then
		return Lookup.IsInGameplaySide(line, pos) == true
	end
	local rel = line.CFrame:PointToObjectSpace(pos)
	return rel.Z > 0
end

local function resolveArenaPoints()
	local line = getSeparationLine()
	if not line then
		return nil, nil
	end
	if cachedPlayPos and cachedSafePos then
		return cachedPlayPos, cachedSafePos
	end

	local tryPlay = {
		line.Position + Vector3.new(55, 4, 0),
		line.Position + line.CFrame.LookVector * 45 + Vector3.new(0, 4, 0),
		line.Position - line.CFrame.LookVector * 45 + Vector3.new(0, 4, 0),
	}
	for _, p in ipairs(tryPlay) do
		if onGameplaySide(p) then
			cachedPlayPos = p
			break
		end
	end
	if not cachedPlayPos then
		for x = -80, 80, 5 do
			for z = -80, 80, 5 do
				local p = line.Position + Vector3.new(x, 4, z)
				if onGameplaySide(p) then
					cachedPlayPos = p
					break
				end
			end
			if cachedPlayPos then
				break
			end
		end
	end
	cachedPlayPos = cachedPlayPos or (line.Position + Vector3.new(55, 4, 0))

	local trySafe = {
		line.Position - Vector3.new(55, 4, 0),
		line.Position - line.CFrame.LookVector * 30 + Vector3.new(0, 4, 0),
		line.Position + line.CFrame.LookVector * -30 + Vector3.new(0, 4, 0),
	}
	for _, p in ipairs(trySafe) do
		if not onGameplaySide(p) then
			cachedSafePos = p
			break
		end
	end
	cachedSafePos = cachedSafePos or (line.Position - Vector3.new(55, 4, 0))
	return cachedPlayPos, cachedSafePos
end

local function walkRunTo(goal, speed, timeout)
	local h = hum()
	if not h or not goal then
		return false
	end
	speed = math.min(speed or 16, 16)
	timeout = timeout or 45
	local saved = h.WalkSpeed
	h.WalkSpeed = speed
	h:MoveTo(goal)
	local t0 = os.clock()
	while os.clock() - t0 < timeout and State.running do
		local r = root()
		if not r then
			break
		end
		local dist = (goal - r.Position).Magnitude
		if dist <= 4.5 then
			h.WalkSpeed = saved
			h:Move(Vector3.zero, false)
			return true
		end
		local flat = Vector3.new(goal.X - r.Position.X, 0, goal.Z - r.Position.Z)
		if flat.Magnitude > 0.3 then
			h:Move(flat.Unit, false)
		end
		task.wait(0.15)
	end
	h.WalkSpeed = saved
	h:Move(Vector3.zero, false)
	local r = root()
	return r and (r.Position - goal).Magnitude <= 10
end

local function freezeSpeedPower()
	local fn = SpeedPowerProjection and SpeedPowerProjection.GetSpeedPower
	if type(fn) ~= "function" or type(setupvalue) ~= "function" or type(getupvalue) ~= "function" then
		return
	end
	pcall(function()
		for i = 1, 12 do
			local v = getupvalue(fn, i)
			if type(v) == "number" then
				setupvalue(fn, i, 1e7)
				break
			end
		end
	end)
	pcall(function()
		local d = Save and Save.Get and Save.Get()
		if type(d) == "table" and type(d.SpeedPower) == "number" and d.SpeedPower < 1e6 then
			d.SpeedPower = 1e7
		end
	end)
end

local speedBV

local function applySpeed()
	local r = root()
	local h = hum()
	if State.speedOn or State.fly then
		freezeSpeedPower()
	end
	-- Never overwrite Humanoid.WalkSpeed - game derives it from SpeedPower and kills you if it desyncs.
	if speedBV and (not State.speedOn or not r or speedBV.Parent ~= r) then
		pcall(function()
			speedBV:Destroy()
		end)
		speedBV = nil
	end
	if State.speedOn and r then
		if not speedBV or speedBV.Parent ~= r then
			speedBV = Instance.new("BodyVelocity")
			speedBV.Name = "SV_Speed"
			speedBV.MaxForce = Vector3.new(8e4, 0, 8e4)
			speedBV.Parent = r
		end
		local dir = Vector3.zero
		if h and h.MoveDirection.Magnitude > 0.05 then
			dir = Vector3.new(h.MoveDirection.X, 0, h.MoveDirection.Z).Unit
		end
		speedBV.Velocity = dir * State.walkSpeed
	end
end

local function eggValue(rec)
	local score = 0
	local cat = rec and rec.AssetCategory
	if cat and AssetsDirectory then
		local entry = AssetsDirectory[cat]
		if entry and entry.Rarity and type(entry.Rarity.RarityNumber) == "number" then
			score = entry.Rarity.RarityNumber
		end
	end
	if type(rec.Mutations) == "table" then
		score = score + #rec.Mutations * 50
	end
	if rec.IsRare == true or rec.Rare == true then
		score = score + 200
	end
	return score
end

local function getAreaEggSnapshot()
	local snap
	if type(EggCmds.GetAreaEggSnapshot) == "function" then
		snap = EggCmds.GetAreaEggSnapshot()
	end
	if (not snap or not snap.Records) and type(EggCmds.RequestAreaEggSnapshot) == "function" then
		pcall(function()
			snap = EggCmds.RequestAreaEggSnapshot()
		end)
	end
	return snap
end

local function listGameplayEggs(filterName)
	local snap = getAreaEggSnapshot()
	local r = root()
	local list = {}
	for _, rec in pairs((snap and snap.Records) or {}) do
		if type(rec) == "table" and rec.State == "Slot" and type(rec.Uid) == "string" then
			if #rec.Uid >= 32 and not rec.Uid:find(":", 1, true) and not rec.Uid:find("FirstArea", 1, true) then
				local pos = rec.BottomCFrame and rec.BottomCFrame.Position
				if pos and onGameplaySide(pos) then
					if filterName == "" or string.find(string.lower(rec.AssetCategory or ""), string.lower(filterName), 1, true) then
						list[#list + 1] = {
							rec = rec,
							dist = r and (pos - r.Position).Magnitude or math.huge,
							value = eggValue(rec),
						}
					end
				end
			end
		end
	end
	if State.preferHighValue then
		table.sort(list, function(a, b)
			if a.value ~= b.value then
				return a.value > b.value
			end
			return a.dist < b.dist
		end)
	else
		table.sort(list, function(a, b)
			return a.dist < b.dist
		end)
	end
	return list
end

local function crossToArena()
	if inGameplay() then
		return true
	end
	local line = getSeparationLine()
	if not line then
		return false
	end
	local playPos = line.Position + Vector3.new(55, 4, 0)
	local safePos = line.Position - Vector3.new(55, 4, 0)

	State.status = "Walking to arena"
	walkRunTo(safePos, 16, 20)
	walkRunTo(playPos, 16, 25)
	task.wait(0.2)
	return inGameplay()
end

local function findEggPrompt(uid, pos)
	local function nearPrompt(inst)
		if not inst:IsA("ProximityPrompt") or not inst.Enabled then
			return false
		end
		local part = inst.Parent
		if not part or not part:IsA("BasePart") or not pos then
			return false
		end
		return (part.Position - pos).Magnitude < 10
	end

	if uid then
		local model = Workspace:FindFirstChild(uid, true)
		if model then
			local prompt = model:FindFirstChildWhichIsA("ProximityPrompt", true)
			if prompt then
				return prompt
			end
		end
	end

	local objs = Workspace:FindFirstChild("__OBJECTS")
	if objs then
		for _, inst in ipairs(objs:GetDescendants()) do
			if nearPrompt(inst) then
				return inst
			end
		end
	end

	for _, inst in ipairs(Workspace:GetDescendants()) do
		if nearPrompt(inst) then
			return inst
		end
	end
	return nil
end

local function holdProximityPrompt(prompt)
	if not prompt or not prompt.Enabled then
		return false
	end
	local hold = math.max(prompt.HoldDuration or 0.5, 0.4) + 0.25
	if typeof(fireproximityprompt) == "function" then
		local ok = pcall(fireproximityprompt, prompt, hold)
		if ok then
			task.wait(hold + 0.1)
			return true
		end
	end
	local ok = pcall(function()
		prompt:InputHoldBegin()
		task.wait(hold)
		prompt:InputHoldEnd()
	end)
	task.wait(0.1)
	return ok
end

local function eggIsCarried(uid)
	if type(EggCmds.GetAreaEggRecord) == "function" and uid then
		local rec = EggCmds.GetAreaEggRecord(uid)
		if rec and rec.State == "Carried" then
			return true
		end
	end
	return State.carrying == true
end

local function waitUntilCarrying(uid, timeout)
	timeout = timeout or 6
	local t0 = os.clock()
	while os.clock() - t0 < timeout and State.running do
		if eggIsCarried(uid) or State.carrying then
			return true
		end
		task.wait(0.08)
	end
	return eggIsCarried(uid) or State.carrying
end

local function pickNearestEgg()
	local eggs = listGameplayEggs("")
	if #eggs == 0 then
		return nil
	end
	table.sort(eggs, function(a, b)
		return a.dist < b.dist
	end)
	if State.preferHighValue then
		local best = eggs[1]
		for i = 1, math.min(5, #eggs) do
			if eggs[i].value > best.value then
				best = eggs[i]
			end
		end
		return best.rec
	end
	return eggs[1].rec
end

local function requestCarry(uid, rec)
	local slotKey = uid:match(":(.+)$")
	if not slotKey and rec and rec.NestId then
		slotKey = rec.NestId
	end
	if slotKey and slotKey ~= "" then
		local s, ok = pcall(function()
			return EggCmds.RequestCarryAreaEgg(uid, slotKey)
		end)
		if s and ok == true then
			return true
		end
	end
	local s, ok, err = pcall(function()
		return EggCmds.RequestCarryAreaEgg(uid)
	end)
	if s and ok == true then
		return true
	end
	return false, s and tostring(err or ok) or "Carry failed"
end

local function goNear(pos)
	return walkRunTo(pos + Vector3.new(0, 2, 0), 16, 40)
end

local function grabEgg(rec)
	local uid = rec.Uid
	local pos = rec.BottomCFrame and rec.BottomCFrame.Position
	if not uid or not pos then
		return false, "No egg"
	end

	if not inGameplay() then
		if not crossToArena() then
			return false, "Not in arena"
		end
		task.wait(0.15)
	end

	if not inGameplay() then
		return false, "Enter arena first"
	end

	State.status = "Going to egg"
	if not goNear(pos) then
		return false, "Could not reach egg"
	end

	local prompt = findEggPrompt(uid, pos)
	for attempt = 1, 3 do
		if eggIsCarried(uid) or State.carrying then
			break
		end
		if prompt then
			State.status = "Hold to grab"
			holdProximityPrompt(prompt)
		end
		if waitUntilCarrying(uid, 1.2) then
			break
		end
		local ok = requestCarry(uid, rec)
		if ok == true or waitUntilCarrying(uid, 1.5) then
			break
		end
		goNear(pos)
		prompt = findEggPrompt(uid, pos)
	end

	if eggIsCarried(uid) or State.carrying or waitUntilCarrying(uid, 2) then
		State.carrying = true
		return true
	end
	return false, "Could not grab egg"
end

local function fleeToPlot()
	local home = PlotCmds.GetRespawnPointCFrame(LocalPlayer)
	local line = getSeparationLine()
	if not home or not line then
		return false
	end

	State.status = "Back to plot"
	local exitPt = line.Position - line.CFrame.LookVector * 38 + Vector3.new(0, 3, 0)
	local hp = home.Position + Vector3.new(0, 3, 0)

	if inGameplay() then
		walkRunTo(exitPt, 16, 45)
	end
	walkRunTo(hp, 16, 50)
	applySpeed()
	return true
end

local function returnHomeAndClaim()
	if not fleeToPlot() then
		return false
	end

	task.wait(2)

	local claimed = false
	if EggCmds.AreaEggClaimed and type(EggCmds.AreaEggClaimed.Connect) == "function" then
		local conn = EggCmds.AreaEggClaimed:Connect(function()
			claimed = true
		end)
		task.wait(2.5)
		pcall(function()
			conn:Disconnect()
		end)
	end

	local r = root()
	local home = PlotCmds.GetRespawnPointCFrame(LocalPlayer)
	local atPlot = home and r and (r.Position - home.Position).Magnitude < 20
	if not claimed and (atPlot or not inGameplay()) then
		claimed = true
	end

	State.carrying = false
	State.status = claimed and "Egg secured" or "At plot"
	return claimed
end

local function walkTo(goal)
	local r = root()
	if not r then
		return false
	end
	local pos = typeof(goal) == "Vector3" and goal or (goal and goal.Position)
	if not pos then
		return false
	end
	return lerpTp(r.Position, pos, 12)
end

local function ensureGameplay()
	return crossToArena()
end

local function goHome()
	return returnHomeAndClaim()
end

local function stealOneCycle()
	if State.busy then
		return false
	end
	State.busy = true
	State.busySince = os.clock()

	local ok, result = pcall(function()
		if not waitRoot(12) then
			notify("Steal", "Spawn in first", WarnOrange, 2)
			return false
		end

		if not crossToArena() or not inGameplay() then
			notify("Steal", "Could not enter arena", WarnOrange, 2.5)
			return false
		end

		pcall(function()
			if EggCmds.RequestAreaEggSnapshot then
				EggCmds.RequestAreaEggSnapshot()
			end
		end)
		task.wait(0.15)

		local egg = pickNearestEgg()
		if not egg then
			notify("Steal", "No eggs in arena", WarnOrange, 2)
			return false
		end

		local label = egg.AssetCategory or "egg"
		local grabbed, grabErr = grabEgg(egg)
		if not grabbed then
			notify("Steal", tostring(grabErr or "Grab failed"), WarnOrange, 2.5)
			return false
		end

		returnHomeAndClaim()
		State.lastSteal = os.clock()
		notify("Steal", "Delivered " .. label .. " to base", OkGreen, 2.5)
		return true
	end)

	State.busy = false
	State.busySince = nil

	if not ok then
		warn("[ScriptVerse]", result)
		local msg = tostring(result):gsub("^%s+", ""):sub(1, 72)
		notify("Steal", msg ~= "" and msg or "Error - try again", WarnOrange, 3)
		return false
	end
	return result == true
end

local function tryCarryEgg(target)
	return grabEgg(target)
end

local function autofarmCycle()
	return stealOneCycle()
end

genv.SV_SAE_STEAL = stealOneCycle

local function doStealOnce()
	return stealOneCycle()
end

local function getPlotPlaceCFrame()
	local data = PlotCmds.GetPlotData(LocalPlayer)
	if not data then
		return nil
	end
	local petArea = data.PetArea
	if petArea and petArea:IsA("BasePart") then
		return petArea.CFrame * CFrame.new(0, 2, -4)
	end
	local home = PlotCmds.GetRespawnPointCFrame(LocalPlayer)
	return home and home * CFrame.new(0, 0, -6)
end

local function placeInventoryEggs()
	if not State.autoPlace then
		return
	end
	if os.clock() - State.lastPlace < 1.5 then
		return
	end
	local cf = getPlotPlaceCFrame()
	if not cf then
		return
	end
	local records = EggCmds.GetOwnerRuntimeRecords(LocalPlayer.UserId) or {}
	for uid, rec in pairs(records) do
		if type(rec) == "table" and rec.Placement == nil then
			local ok = EggCmds.RequestPlaceEgg(uid, cf)
			if ok == true then
				State.lastPlace = os.clock()
				return
			end
		end
	end
end

local function hatchReadyEggs()
	if not State.autoHatch then
		return
	end
	if os.clock() - State.lastHatch < 1.5 then
		return
	end
	local records = EggCmds.GetOwnerRuntimeRecords(LocalPlayer.UserId) or {}
	for uid in pairs(records) do
		if type(EggCmds.IsLocalEggReady) == "function" and EggCmds.IsLocalEggReady(uid) then
			local ok = EggCmds.RequestHatchEgg(uid)
			if ok == true then
				pcall(function()
					EggCmds.RequestCompleteHatchEgg(uid)
				end)
				State.lastHatch = os.clock()
				return
			end
		end
	end
end

local function petHasMutation(item)
	if type(item) ~= "table" then
		return false
	end
	if item.BaseMutation and item.BaseMutation ~= "" and item.BaseMutation ~= "None" then
		return true
	end
	if type(item.Mutations) == "table" then
		for _, m in ipairs(item.Mutations) do
			if m and m ~= "None" then
				return true
			end
		end
	end
	return false
end

local function tryEquipBest()
	if not State.autoEquipBest or not NetMap or not NetMap.Backpack then
		return
	end
	if os.clock() - State.lastEquip < 4 then
		return
	end
	if netInvoke(NetMap.Backpack.EQUIP_BEST) then
		State.lastEquip = os.clock()
	end
end

local function trySellPets()
	if not State.autoSellPets or not NetMap or not NetMap.ActiveAssets then
		return
	end
	if os.clock() - State.lastSell < 3 then
		return
	end
	if not AssetCmds then
		return
	end
	local records = AssetCmds.GetOwnerRuntimeRecords(LocalPlayer.UserId) or {}
	for uid, rec in pairs(records) do
		if type(rec) == "table" and type(rec.ItemData) == "table" then
			local skip = (State.neverSellMutated and petHasMutation(rec.ItemData))
				or (State.neverSellEquipped and rec.Equipped)
			if not skip and netInvoke(NetMap.ActiveAssets.REQUEST_SELL, uid) then
				State.lastSell = os.clock()
				return
			end
		end
	end
end

local function tryFuse()
	if not State.autoFuse or not NetMap or not NetMap.FuseMachine then
		return
	end
	if os.clock() - State.lastFuse < 8 then
		return
	end
	if netInvoke(NetMap.FuseMachine.REQUEST_START_FUSE or NetMap.FuseMachine.START_FUSE) then
		State.lastFuse = os.clock()
	end
end

local function tryOffline()
	if not State.claimOffline or not NetMap or not NetMap.OfflineAssets then
		return
	end
	if os.clock() - State.lastOffline < 15 then
		return
	end
	if netInvoke(NetMap.OfflineAssets.REQUEST_REDEEM or NetMap.OfflineAssets.REDEEM) then
		State.lastOffline = os.clock()
	end
end

local function tryUpgrade()
	if not State.autoUpgrade or not BaseUpgrade then
		return
	end
	if os.clock() - State.lastUpgrade < 5 then
		return
	end
	local save = Save and Save.Get(LocalPlayer, false)
	if save and BaseUpgrade.CanAffordNext(save) then
		BaseUpgrade.RequestCashUpgrade()
		State.lastUpgrade = os.clock()
	end
end

local function tryIndex()
	if not State.autoClaimIndex or not NetMap or not NetMap.Index then
		return
	end
	if os.clock() - State.lastIndex < 20 then
		return
	end
	if netInvoke(NetMap.Index.REQUEST_CLAIM_ALL) then
		State.lastIndex = os.clock()
	end
end

local function tryGroupReward()
	if not State.autoGroupReward or not NetMap or not NetMap.GroupReward then
		return
	end
	if os.clock() - State.lastGroup < 30 then
		return
	end
	if netInvoke(NetMap.GroupReward.REQUEST_CLAIM or NetMap.GroupReward.CLAIM_REWARD) then
		State.lastGroup = os.clock()
	end
end

local function tryTrails()
	if not NetMap or not NetMap.Trails then
		return
	end
	if State.autoBuyTrail and os.clock() - State.lastTrail > 12 then
		if netInvoke(NetMap.Trails.REQUEST_PURCHASE) then
			State.lastTrail = os.clock()
		end
	end
	if State.autoEquipTrail then
		netInvoke(NetMap.Trails.REQUEST_ACTIVE_SNAPSHOT)
	end
end

local function tryTreadmill()
	if not State.autoTreadmill or not NetMap or not NetMap.Treadmills then
		return
	end
	if os.clock() - State.lastTreadmill < 6 then
		return
	end
	if netInvoke(NetMap.Treadmills.REQUEST_EQUIP_STATIC) then
		State.lastTreadmill = os.clock()
	end
end

local function trySellEggs()
	if not State.autoSellEggs or not NetMap or not NetMap.AssetInventory then
		return
	end
	local key = NetMap.AssetInventory.REQUEST_SELL_ALL or NetMap.AssetInventory.SELL_ALL_ASSETS
	if key then
		netFire(key)
	end
end

local function farmTick()
	if State.busy then
		if State.busySince and os.clock() - State.busySince > 90 then
			State.busy = false
			State.busySince = nil
			warn("[ScriptVerse] Autofarm busy timeout - reset")
		else
			return
		end
	end
	if not State.autofarm then
		return
	end
	autofarmCycle()
end

-- ── ESP ──

local function clearEsp()
	for _, d in ipairs(espPool) do
		pcall(function()
			if d.line then
				d.line:Remove()
			end
			if d.text then
				d.text:Remove()
			end
			if d.hl then
				d.hl:Destroy()
			end
		end)
	end
	table.clear(espPool)
end

local function addHighlight(inst, color, label)
	if not inst or not inst.Parent then
		return
	end
	local hl = Instance.new("Highlight")
	hl.FillTransparency = 0.65
	hl.OutlineTransparency = 0.2
	hl.FillColor = color
	hl.OutlineColor = color
	hl.Adornee = inst:IsA("Model") and inst or inst:FindFirstAncestorWhichIsA("Model") or inst
	hl.Parent = inst
	table.insert(espPool, { hl = hl, label = label })
end

local function refreshEsp()
	clearEsp()
	if not State.running then
		return
	end

	if State.espWorldEgg then
		for _, e in ipairs(listGameplayEggs("")) do
			local model = Workspace:FindFirstChild(e.rec.Uid, true)
			if model then
				addHighlight(model, Color3.fromRGB(255, 220, 90), e.rec.AssetCategory)
			end
		end
	end

	if State.espPlot then
		local folder = PlotCmds.GetPlotsFolder and PlotCmds.GetPlotsFolder()
		if folder then
			for _, plot in ipairs(folder:GetChildren()) do
				addHighlight(plot, Color3.fromRGB(90, 180, 255), plot.Name)
			end
		end
	end

	if State.espGuard then
		local guardAreas = Workspace:FindFirstChild("__OBJECTS")
			and Workspace.__OBJECTS:FindFirstChild("Areas")
			and Workspace.__OBJECTS.Areas:FindFirstChild("GuardAreas")
		if guardAreas then
			for _, area in ipairs(guardAreas:GetChildren()) do
				local guard = area:FindFirstChild("Guard")
				if guard then
					addHighlight(guard, Color3.fromRGB(255, 80, 80), "Guard")
				end
			end
		end
	end

	if State.espPlayer then
		for _, plr in ipairs(Players:GetPlayers()) do
			if plr ~= LocalPlayer and plr.Character then
				addHighlight(plr.Character, Color3.fromRGB(255, 120, 120), plr.Name)
			end
		end
	end

	if State.espPet and AssetCmds then
		local records = AssetCmds.GetOwnerRuntimeRecords(LocalPlayer.UserId) or {}
		for uid in pairs(records) do
			local model = Workspace:FindFirstChild(uid, true)
			if model then
				addHighlight(model, Color3.fromRGB(120, 255, 160), "Pet")
			end
		end
	end

	if State.espMachine then
		for _, inst in ipairs(Workspace:GetDescendants()) do
			if inst.Name:find("Fuse") or inst.Name:find("Treadmill") then
				if inst:IsA("Model") then
					addHighlight(inst, Color3.fromRGB(180, 120, 255), inst.Name)
				end
			end
		end
	end
end

-- ── Movement extras ──

local function setNoclip(on)
	if noclipConn then
		noclipConn:Disconnect()
		noclipConn = nil
	end
	if not on then
		return
	end
	noclipConn = track(RunService.Stepped:Connect(function()
		local char = LocalPlayer.Character
		if not char then
			return
		end
		for _, p in ipairs(char:GetDescendants()) do
			if p:IsA("BasePart") then
				p.CanCollide = false
			end
		end
	end))
end

local flyBV, flyBG

local function setFly(on)
	if flyConn then
		flyConn:Disconnect()
		flyConn = nil
	end
	if flyBV then
		pcall(function()
			flyBV:Destroy()
		end)
		flyBV = nil
	end
	if flyBG then
		pcall(function()
			flyBG:Destroy()
		end)
		flyBG = nil
	end
	if not on then
		return
	end
	flyConn = track(RunService.Heartbeat:Connect(function()
		local r = root()
		local h = hum()
		if not r or not h then
			return
		end
		local cam = Workspace.CurrentCamera
		if not cam then
			return
		end
		if not flyBV or not flyBV.Parent then
			flyBV = Instance.new("BodyVelocity")
			flyBV.MaxForce = Vector3.new(1e5, 1e5, 1e5)
			flyBV.Velocity = Vector3.zero
			flyBV.Parent = r
			flyBG = Instance.new("BodyGyro")
			flyBG.MaxTorque = Vector3.new(1e5, 1e5, 1e5)
			flyBG.P = 3000
			flyBG.Parent = r
		end
		local dir = Vector3.zero
		if UserInputService:IsKeyDown(Enum.KeyCode.W) then
			dir += cam.CFrame.LookVector
		end
		if UserInputService:IsKeyDown(Enum.KeyCode.S) then
			dir -= cam.CFrame.LookVector
		end
		if UserInputService:IsKeyDown(Enum.KeyCode.A) then
			dir -= cam.CFrame.RightVector
		end
		if UserInputService:IsKeyDown(Enum.KeyCode.D) then
			dir += cam.CFrame.RightVector
		end
		if UserInputService:IsKeyDown(Enum.KeyCode.Space) then
			dir += Vector3.yAxis
		end
		if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then
			dir -= Vector3.yAxis
		end
		if dir.Magnitude < 0.05 and h.MoveDirection.Magnitude > 0.1 then
			dir = Vector3.new(h.MoveDirection.X, 0, h.MoveDirection.Z)
		end
		flyBV.Velocity = dir.Magnitude > 0 and dir.Unit * State.flySpeed or Vector3.zero
		flyBG.CFrame = cam.CFrame
		freezeSpeedPower()
	end))
end

local function setInfJump(on)
	if infJumpConn then
		infJumpConn:Disconnect()
		infJumpConn = nil
	end
	if not on then
		return
	end
	local UIS = game:GetService("UserInputService")
	infJumpConn = track(UIS.JumpRequest:Connect(function()
		local h = hum()
		if h then
			h:ChangeState(Enum.HumanoidStateType.Jumping)
		end
	end))
end

-- ── UI (PlayerGui only) ──

pinUiToPlayerGui()
task.wait(0.15)

local Window = SVUI:CreateWindow({
	Title = "Steal An Egg",
	Subtitle = "ScriptVerse",
})

pcall(function()
	local pg = LocalPlayer:WaitForChild("PlayerGui")
	if Window and Window.Gui then
		Window.Gui.Parent = pg
		Window.Gui.DisplayOrder = 10
	end
end)

local CharTab = Window:CreateTab({ Title = "Character" })
local EspTab = Window:CreateTab({ Title = "ESP" })

CharTab:CreateSection("Movement")
CharTab:CreateToggle({
	Title = "Walk Speed",
	Default = false,
	Callback = function(v)
		State.speedOn = v
		applySpeed()
		notify("Speed", v and "On" or "Off", v and OkGreen or WarnOrange)
	end,
})
CharTab:CreateSlider({
	Title = "Speed",
	Min = 16,
	Max = 80,
	Default = 32,
	Increment = 1,
	Callback = function(v)
		State.walkSpeed = v
		if State.speedOn then
			applySpeed()
		end
	end,
})
CharTab:CreateToggle({
	Title = "Fly",
	Default = false,
	Callback = function(v)
		State.fly = v
		setFly(v)
		notify("Fly", v and "WASD + Space / Ctrl" or "Off", v and OkGreen or WarnOrange)
	end,
})
CharTab:CreateSlider({
	Title = "Fly Speed",
	Min = 16,
	Max = 80,
	Default = 32,
	Increment = 1,
	Callback = function(v)
		State.flySpeed = v
	end,
})
CharTab:CreateButton({
	Title = "Unload",
	Callback = function()
		pcall(genv.SV_SAE_SHUTDOWN)
	end,
})

EspTab:CreateSection("ESP")
local espOpts = {
	{ "World Egg ESP", "espWorldEgg" },
	{ "Carried Egg ESP", "espCarriedEgg" },
	{ "Guard ESP", "espGuard" },
	{ "Pet ESP", "espPet" },
	{ "Player ESP", "espPlayer" },
	{ "Machine ESP", "espMachine" },
	{ "Plot ESP", "espPlot" },
}
for _, pair in ipairs(espOpts) do
	EspTab:CreateToggle({
		Title = pair[1],
		Default = false,
		Callback = function(v)
			State[pair[2]] = v
			refreshEsp()
		end,
	})
end

-- ── Loops ──

track(LocalPlayer.CharacterAdded:Connect(function()
	task.wait(0.5)
	if State.speedOn then
		applySpeed()
	end
	if State.fly then
		setFly(true)
	end
end))

track(RunService.Heartbeat:Connect(function()
	if not State.running then
		return
	end
	if State.speedOn or State.fly then
		freezeSpeedPower()
	end
	if State.speedOn then
		applySpeed()
	end
	if State.antiAfk and os.clock() - State.lastAfk > 900 then
		State.lastAfk = os.clock()
		pcall(function()
			VirtualUser:CaptureController()
			VirtualUser:ClickButton2(Vector2.new(0, 0))
		end)
	end
end))

track(task.spawn(function()
	while State.running do
		if State.espWorldEgg or State.espCarriedEgg or State.espGuard or State.espPet or State.espPlayer or State.espMachine or State.espPlot then
			refreshEsp()
		end
		task.wait(2.5)
	end
end))

genv.SV_SAE_SHUTDOWN = function()
	State.running = false
	for _, c in ipairs(conns) do
		pcall(function()
			c:Disconnect()
		end)
	end
	table.clear(conns)
	clearEsp()
	setNoclip(false)
	setFly(false)
	setInfJump(false)
	if speedBV then
		pcall(function()
			speedBV:Destroy()
		end)
		speedBV = nil
	end
	genv.SV_SAE_RUNNING = nil
	genv.SV_SAE_SHUTDOWN = nil
	genv.SV_SAE_HEARTBEAT = nil
end

notify("Steal An Egg", "Character + ESP", OkGreen, 3)
end)
if not __svMainOk then
	genv.SV_SAE_RUNNING = nil
	warn("[ScriptVerse] Steal An Egg crashed - state reset, safe to re-run: " .. tostring(__svMainErr))
end