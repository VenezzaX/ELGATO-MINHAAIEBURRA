--[[
	El Gato Hack — Minha IA é Burra (Full System Rewrite)
	Alinhado 100% aos arquivos de Config / Shared / Remotes / UI do jogo.
	Atalho UI: RightShift ou Insert (inicia totalmente oculta).
]]

do
	-- Cleanup seguro em caso de re-execucao
	if type(_G.__MizuUtilityCleanup) == "function" then
		pcall(_G.__MizuUtilityCleanup)
	end

	local Players = game:GetService("Players")
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local UserInputService = game:GetService("UserInputService")
	local TweenService = game:GetService("TweenService")
	local StarterGui = game:GetService("StarterGui")

	local LocalPlayer = Players.LocalPlayer or Players:GetPropertyChangedSignal("LocalPlayer"):Wait() and Players.LocalPlayer
	local PlayerGui = LocalPlayer:WaitForChild("PlayerGui", 15)

	-- =========================================================================
	-- Carregamento seguro dos Configs & Modulos Shared
	-- =========================================================================
	local function SafeRequire(parent, name)
		if not parent then
			return nil
		end
		local child = parent:FindFirstChild(name) or parent:WaitForChild(name, 2)
		if not child then
			return nil
		end
		local ok, mod = pcall(require, child)
		return ok and type(mod) == "table" and mod or nil
	end

	local SharedFolder = ReplicatedStorage:FindFirstChild("Shared") or ReplicatedStorage:WaitForChild("Shared", 5)

	local Mods = {
		Config = SafeRequire(ReplicatedStorage, "Config"),
		ConfigPoder = SafeRequire(ReplicatedStorage, "ConfigPoder"),
		ConfigProjeto = SafeRequire(ReplicatedStorage, "ConfigProjeto"),
		ConfigEstudio = SafeRequire(ReplicatedStorage, "ConfigEstudio"),
		ConfigDesafios = SafeRequire(ReplicatedStorage, "ConfigDesafios"),
		ConfigSorte = SafeRequire(ReplicatedStorage, "ConfigSorte"),
		ConfigTokens = SafeRequire(ReplicatedStorage, "ConfigTokens"),
		ConfigUpd = SafeRequire(ReplicatedStorage, "ConfigUpd"),
		ConfigDecorar = SafeRequire(ReplicatedStorage, "ConfigDecorar"),
		ConfigFabrica = SafeRequire(ReplicatedStorage, "ConfigFabrica"),
		ConfigLocomocao = SafeRequire(ReplicatedStorage, "ConfigLocomocao"),
		ConfigCidade = SafeRequire(ReplicatedStorage, "ConfigCidade"),
		ConfigEventos = SafeRequire(ReplicatedStorage, "ConfigEventos"),
		ConfigCopiar = SafeRequire(ReplicatedStorage, "ConfigCopiar"),
		ConfigDiario = SafeRequire(ReplicatedStorage, "ConfigDiario"),
		Moda = SafeRequire(SharedFolder, "Moda"),
		Fama = SafeRequire(SharedFolder, "Fama"),
	}

	-- =========================================================================
	-- Remotes verificados em ReplicatedStorage.Remotes
	-- =========================================================================
	local RemotesFolder = ReplicatedStorage:WaitForChild("Remotes", 15)
	local function GetRemote(name)
		return RemotesFolder and (RemotesFolder:FindFirstChild(name) or RemotesFolder:WaitForChild(name, 3)) or nil
	end

	local Remotes = {
		Pedir = GetRemote("Pedir"),
		Evento = GetRemote("Evento"),
		SortePedir = GetRemote("SortePedir"),
		SorteEvento = GetRemote("SorteEvento"),
		UpdPedir = GetRemote("UpdPedir"),
		EventosPedir = GetRemote("EventosPedir"),
		EventosEvento = GetRemote("EventosEvento"),
	}

	-- =========================================================================
	-- Configuracoes do Utilitario (Persistencia na sessao via _G)
	-- =========================================================================
	local DefaultCfg = {
		-- Aba Auto (Producao, Humor, Minigames, Sorte)
		AutoIntro = true,
		AutoOfflineAnuncio = true,
		AutoFecharPopups = true,
		AutoFarm = true,
		AutoLogica = true,
		AutoModa = true,
		AutoOrdens = true,
		AutoLancar = true,
		AutoMinigames = true,
		DinoModo = "tirar", -- "tirar" | "deixar"
		AutoDesafios = true,
		AutoPropina = true,
		PropinaModo = "Arriscar", -- "Arriscar" | "Pagar" | "Smart"
		AutoSurto = true,
		SurtoModo = "desculpa", -- "desculpa" | "xingar"
		AutoCafe = true,
		AutoCliquesRevelacao = true,
		AutoHype = true,

		-- Aba Prog (Estudio, Upd, Tokens, Fabrica, Decor)
		AutoGaragem = true,
		AutoBateriaTokens = false, -- Recarregar bateria usando tokens (15)
		AutoEnergetico = false, -- Comprar energetico com dinheiro quando 0 cargas
		AutoUpd = true,
		AutoUpgrades = true,
		AutoEquipe = true,
		AutoFaseEstudio = true,
		AutoDedo = true,
		AutoDiario = true,
		AutoFabricaAbrir = true,
		AutoFabricaUpar = true,
		AutoDecorar = false,
		AutoShow = false, -- Rebirth de temporada (reseta estudio)

		-- Aba Mundo (Cidade, Eventos, Jetpack, Seguranca)
		AutoCidadePedidos = true,
		AutoUsarIdeia = true,
		AutoColetarMundo = false, -- TP para coletar baloes, autografos, entregas e drops
		AutoEventos = true, -- Toque em chefes, consertar apagao, pegar drops proximos
		EventosPropina = false, -- Pagar propina em eventos pessoais
		AutoJetpack = false,
		AutoDefesaCopiar = false,
		AutoFecharGaragem = false,
	}

	_G.MizuUtilityCfg = _G.MizuUtilityCfg or {}
	local Cfg = _G.MizuUtilityCfg
	for k, v in pairs(DefaultCfg) do
		if Cfg[k] == nil then
			Cfg[k] = v
		end
	end

	-- =========================================================================
	-- Estado em tempo real
	-- =========================================================================
	local Exec = {
		Rodando = true,
		Conns = {},
		Cooldowns = {},
		UltimoCombo = nil,
		UltimaAcao = "Iniciando...",
		BesteiraIniClock = 0,
		BesteiraSerial = nil,
		DesafioAtivoId = nil,
		PropinaResolvendo = false,
		CliquesAtivos = {},
		OficinaPos = nil,
		OficinaTentado = false,
	}

	local St = nil -- ultimo table completo recebido via "Estado"
	local StClock = 0
	local TokenClock = 0
	local Sorte = {
		Estado = nil,
		ProxSync = 0,
	}
	local Ev = {
		Servidor = nil,
		Pessoal = nil,
		Ideia = nil,
		UltimoSync = 0,
		DesafioPendente = nil,
		PoderBesteira = nil,
	}

	local function SetAcao(msg)
		Exec.UltimaAcao = tostring(msg)
	end

	local function ConnectSafe(signal, fn)
		if not signal then
			return nil
		end
		local conn = signal:Connect(function(...)
			if not Exec.Rodando then
				return
			end
			local ok, err = pcall(fn, ...)
			if not ok then
				-- evita crash silencioso de callback mantendo loop vivo
				SetAcao("Erro evt: " .. tostring(err))
			end
		end)
		table.insert(Exec.Conns, conn)
		return conn
	end

	local function CanRun(key, cd)
		local now = os.clock()
		if (Exec.Cooldowns[key] or 0) > now then
			return false
		end
		Exec.Cooldowns[key] = now + (cd or 0.4)
		return true
	end

	local function InvokeSafe(remote, cmd, arg, cdKey, cd)
		if not remote then
			return false, "no_remote"
		end
		if cdKey and not CanRun(cdKey, cd or 0.35) then
			return false, "cooldown"
		end
		local ok, res1, res2 = pcall(function()
			return remote:InvokeServer(cmd, arg)
		end)
		if not ok then
			return false, res1
		end
		return true, res1, res2
	end

	local function Pedir(cmd, arg, cdKey, cd)
		return InvokeSafe(Remotes.Pedir, cmd, arg, cdKey, cd)
	end

	local function DinheiroAtual()
		return (St and tonumber(St.dinheiro)) or 0
	end

	local function ReservandoGaragem()
		if not Cfg.AutoGaragem or not St or St.etapa ~= "juntar_garagem" then
			return false
		end
		local custoGaragem = (Mods.Config and Mods.Config.Capitulo and tonumber(Mods.Config.Capitulo.CustoGaragem)) or 500
		return DinheiroAtual() < custoGaragem
	end

	-- =========================================================================
	-- Formatacao e Helpers Matematicos
	-- =========================================================================
	local function FmtNum(n)
		n = tonumber(n) or 0
		if n >= 1e12 then
			return string.format("%.2fT", n / 1e12)
		elseif n >= 1e9 then
			return string.format("%.2fB", n / 1e9)
		elseif n >= 1e6 then
			return string.format("%.2fM", n / 1e6)
		elseif n >= 1e3 then
			return string.format("%.1fK", n / 1e3)
		end
		return tostring(math.floor(n + 0.5))
	end

	local function ServerNow()
		local ok, t = pcall(function()
			return workspace:GetServerTimeNow()
		end)
		return ok and tonumber(t) or os.time()
	end

	-- Replicacao exata de Bateria.nocollide.luau -> previsto()
	local function CargasPrevistas()
		local tk = St and St.tokens
		if type(tk) ~= "table" or tk.ligado ~= true or tk.ativa ~= true then
			return nil, nil, 0
		end
		local c = tonumber(tk.cargas)
		local m = tonumber(tk.max)
		if not (c and m) then
			return nil, nil, 0
		end
		local inter = math.max(1, tonumber(tk.intervalo) or 180)
		if c >= m then
			return c, m, 0
		end
		local prox = (tonumber(tk.proxima) or inter) - (os.clock() - TokenClock)
		while prox <= 0 and c < m do
			c = c + 1
			prox = prox + inter
		end
		if c >= m then
			return m, m, 0
		end
		return c, m, math.max(0, prox)
	end

	-- =========================================================================
	-- Sincronizacao de Eventos do Jogo
	-- =========================================================================
	local function AplicarEstado(dados)
		if type(dados) ~= "table" then
			return
		end
		-- Se trocou a besteira atual, reinicia timer de seguranca (evita "Rapido demais!")
		if type(dados.besteira) == "table" then
			local newKey = tostring(dados.besteira.tipo) .. "_" .. tostring(dados.besteira.serial or "")
			if Exec.BesteiraSerial ~= newKey then
				Exec.BesteiraSerial = newKey
				Exec.BesteiraIniClock = os.clock()
			end
		elseif dados.fase ~= "trabalhando" and dados.fase ~= "ordens" then
			Exec.BesteiraSerial = nil
		end

		St = dados
		StClock = os.clock()
		if type(dados.tokens) == "table" then
			TokenClock = os.clock()
		end
	end

	ConnectSafe(Remotes.Evento and Remotes.Evento.OnClientEvent, function(tipo, payload)
		if tipo == "Estado" and type(payload) == "table" then
			AplicarEstado(payload)
		elseif tipo == "Tick" and type(payload) == "table" then
			if St then
				if tonumber(payload.dinheiro) then
					St.dinheiro = tonumber(payload.dinheiro)
				end
				if tonumber(payload.rendaPorSeg) then
					St.rendaPorSeg = tonumber(payload.rendaPorSeg)
				end
				if tonumber(payload.paciencia) then
					St.paciencia = tonumber(payload.paciencia)
				end
				if tonumber(payload.pacienciaMax) then
					St.pacienciaMax = tonumber(payload.pacienciaMax)
				end
				if tonumber(payload.cafeRestante) then
					St.cafeRestante = tonumber(payload.cafeRestante)
				end
			end
		elseif tipo == "Besteira" and type(payload) == "table" then
			if St then
				St.besteira = payload
			end
			Exec.BesteiraSerial = tostring(payload.tipo) .. "_" .. tostring(payload.serial or "")
			Exec.BesteiraIniClock = os.clock()
		elseif tipo == "BesteiraFim" then
			if St then
				St.besteira = nil
			end
			Exec.BesteiraSerial = nil
		elseif tipo == "PoderHumor" and type(payload) == "table" then
			if St and type(St.propina) == "table" then
				St.propina.humor = payload.humor or St.propina.humor
			end
		elseif tipo == "PoderBesteira" and type(payload) == "table" then
			Ev.PoderBesteira = payload
			if St and type(St.propina) == "table" then
				St.propina.besteira = payload
			end
		elseif tipo == "PoderBesteiraFim" then
			Ev.PoderBesteira = nil
			if St and type(St.propina) == "table" then
				St.propina.besteira = nil
			end
		elseif tipo == "Surto" then
			if St then
				St.surto = true
			end
		elseif tipo == "SurtoFim" then
			if St then
				St.surto = false
			end
		elseif tipo == "Bateria" or tipo == "BateriaVazia" then
			if St and type(payload) == "table" then
				St.tokens = payload
				TokenClock = os.clock()
			end
		elseif tipo == "DesafioNovo" and type(payload) == "table" then
			Ev.DesafioPendente = payload
		elseif tipo == "DesafioCancelado" then
			Ev.DesafioPendente = nil
			Exec.DesafioAtivoId = nil
		elseif tipo == "Offline" and type(payload) == "table" then
			if Cfg.AutoOfflineAnuncio and payload.podeDobrar == true then
				task.spawn(function()
					task.wait(0.25)
					Pedir("AssistirAnuncio", nil, "anuncio", 3)
					SetAcao("Offline x2 reivindicado")
				end)
			end
		elseif tipo == "DiarioPego" then
			if St and type(St.premiodiario) == "table" then
				St.premiodiario.pode = false
			end
		end
	end)

	-- =========================================================================
	-- Revelacoes SorteEvento("Cliques") & SorteEstado
	-- =========================================================================
	local function ProcessarCliquesRevelacao(data)
		if not Cfg.AutoCliquesRevelacao or type(data) ~= "table" or not data.id then
			return
		end
		if Exec.CliquesAtivos[data.id] then
			return
		end
		Exec.CliquesAtivos[data.id] = true

		task.spawn(function()
			local cs = Mods.ConfigSorte and Mods.ConfigSorte.CliquesValem
			local maxToques = (cs and tonumber(cs.MaxToques)) or 12
			local intervalo = math.max(0.14, (cs and tonumber(cs.IntervaloMin)) or 0.12)
			local id = data.id

			InvokeSafe(Remotes.SortePedir, "Abri")
			task.wait(intervalo)

			for _ = 1, maxToques do
				if not Exec.Rodando or not Cfg.AutoCliquesRevelacao or not Exec.CliquesAtivos[id] then
					break
				end
				local ok, res1, res2 = InvokeSafe(Remotes.SortePedir, "Toque", { id = id })
				local resp = type(res1) == "table" and res1 or (type(res2) == "table" and res2 or nil)
				if not ok or (resp and (resp.fim or resp.fechada or resp.subiu == false)) then
					break
				end
				task.wait(intervalo)
			end

			InvokeSafe(Remotes.SortePedir, "Pular", { id = id })
			Exec.CliquesAtivos[id] = nil
			SetAcao("Cliques de revelacao concluidos")
		end)
	end

	ConnectSafe(Remotes.SorteEvento and Remotes.SorteEvento.OnClientEvent, function(cmd, data)
		if cmd == "Estado" and type(data) == "table" then
			Sorte.Estado = data
		elseif cmd == "Cliques" and type(data) == "table" then
			ProcessarCliquesRevelacao(data)
		end
	end)

	-- =========================================================================
	-- Eventos do Servidor & Pessoais (EventosEvento / EventosPedir)
	-- =========================================================================
	ConnectSafe(Remotes.EventosEvento and Remotes.EventosEvento.OnClientEvent, function(cmd, data)
		if cmd == "Inicio" and type(data) == "table" then
			Ev.Servidor = data
		elseif cmd == "Fim" then
			Ev.Servidor = nil
		elseif cmd == "Progresso" and type(data) == "table" and Ev.Servidor and Ev.Servidor.id == data.id then
			Ev.Servidor.total = tonumber(data.total) or Ev.Servidor.total
			Ev.Servidor.alvo = tonumber(data.alvo) or Ev.Servidor.alvo
		elseif cmd == "Gigante" and type(data) == "table" and Ev.Servidor and Ev.Servidor.id == data.id then
			if data.estado == "acalmado" then
				Ev.Servidor.acalmado = true
			end
		elseif cmd == "PessoalInicio" and type(data) == "table" then
			Ev.Pessoal = data
		elseif cmd == "PessoalFim" then
			Ev.Pessoal = nil
		elseif cmd == "Ideia" and type(data) == "table" then
			Ev.Ideia = data
		elseif cmd == "IdeiaFim" then
			Ev.Ideia = nil
		end
	end)

	-- =========================================================================
	-- Helper de Movimento Seguro no Mundo (para AutoColetarMundo / Entrega)
	-- =========================================================================
	local function GetHRP()
		local char = LocalPlayer.Character
		if not char then
			return nil
		end
		local hrp = char:FindFirstChild("HumanoidRootPart")
		return (hrp and hrp:IsA("BasePart")) and hrp or nil
	end

	local function DistXZ(a, b)
		if typeof(a) ~= "Vector3" or typeof(b) ~= "Vector3" then
			return math.huge
		end
		return Vector2.new(a.X - b.X, a.Z - b.Z).Magnitude
	end

	local function PodeTeleportarNoMundo()
		if not Cfg.AutoColetarMundo then
			return false
		end
		if St and (St.surto == true or St.besteira ~= nil or (St.propina and St.propina.besteira ~= nil)) then
			return false
		end
		return GetHRP() ~= nil
	end

	local function ComPosicaoTemporaria(targetPos, fn)
		local hrp = GetHRP()
		if not hrp or typeof(targetPos) ~= "Vector3" then
			return false
		end
		local origCFrame = hrp.CFrame
		local destCFrame = CFrame.new(targetPos + Vector3.new(0, 3, 0))
		hrp.CFrame = destCFrame
		task.wait(0.08)
		local ok = pcall(fn)
		if hrp and hrp.Parent then
			hrp.CFrame = origCFrame
		end
		return ok
	end

	-- =========================================================================
	-- Solver Universal de Desafios (Nota "perfeito" garantida)
	-- =========================================================================
	local function ResolverDesafio(req)
		if type(req) ~= "table" or not req.id or not req.tipo then
			return false
		end
		if Exec.DesafioAtivoId == req.id then
			return false
		end
		Exec.DesafioAtivoId = req.id

		local cd = Mods.ConfigDesafios
		local info = cd and type(cd.parametros) == "function" and cd.parametros(req.tipo, req.dif or 1)
		local minT = (info and tonumber(info.minimo)) or 1.4
		local perfT = (info and tonumber(info.perfeito)) or 2.8
		local passos = (info and tonumber(info.total)) or 3

		-- Tempo dentro da janela [minimo, perfeito] respeitando clock real do servidor
		if perfT <= minT then
			perfT = minT + 0.5
		end
		local alvoTempo = math.clamp(math.max(minT + 0.18, perfT * 0.72), minT + 0.12, math.max(minT + 0.14, perfT - 0.12))

		Pedir("DesafioComecar", { id = req.id })
		task.wait(alvoTempo + 0.05)

		local ok, res = Pedir("DesafioResultado", {
			id = req.id,
			tempo = alvoTempo,
			erros = 0,
			passos = passos,
			completou = true,
			desistiu = false,
		})

		Exec.DesafioAtivoId = nil
		Ev.DesafioPendente = nil
		SetAcao("Desafio [" .. tostring(req.tipo) .. "] perfeito")
		return ok and res ~= false
	end

	-- =========================================================================
	-- Melhor Combo (Logica + Combos + Moda x2 + Pedido da Cidade)
	-- =========================================================================
	local function ModaGeneroAtual()
		if not Cfg.AutoModa or not Mods.Moda then
			return nil
		end
		local okL, ligado = pcall(Mods.Moda.ligada)
		if not okL or not ligado then
			return nil
		end
		local okA, info = pcall(Mods.Moda.atual, ServerNow())
		if okA and type(info) == "table" and type(info.genero) == "string" then
			return info.genero
		end
		return nil
	end

	local function MelhorCombo()
		local cfg = Mods.Config
		if not cfg then
			return "aventura", "espaco"
		end

		local logica = St and St.propina and St.propina.logica
		local logicaOn = Cfg.AutoLogica and cfg.Expansao and cfg.Expansao.Logica == true
			and type(logica) == "table" and logica.ligado == true
		local poderOn = St and St.propina and St.propina.ligado == true

		-- Lista de generos desbloqueados
		local gens = {}
		for _, g in ipairs(cfg.Generos or {}) do
			if logicaOn then
				if type(logica.generos) == "table" and logica.generos[g.id] and logica.generos[g.id].aberto then
					table.insert(gens, g.id)
				end
			else
				if g.chave ~= "logica" and (g.chave ~= "poder" or poderOn) then
					table.insert(gens, g.id)
				end
			end
		end
		if #gens == 0 and cfg.Generos and cfg.Generos[1] then
			table.insert(gens, cfg.Generos[1].id)
		end

		-- Lista de temas desbloqueados
		local temas = {}
		for _, t in ipairs(cfg.Temas or {}) do
			if logicaOn then
				if type(logica.cenarios) == "table" and logica.cenarios[t.id] and logica.cenarios[t.id].aberto then
					table.insert(temas, t.id)
				end
			else
				if t.chave ~= "logica" and (t.chave ~= "poder" or poderOn) then
					table.insert(temas, t.id)
				end
			end
		end
		if #temas == 0 and cfg.Temas and cfg.Temas[1] then
			table.insert(temas, cfg.Temas[1].id)
		end

		local modaG = ModaGeneroAtual()
		local aceito = (Cfg.AutoCidadePedidos and St and St.cidade and St.cidade.aceito and not St.cidade.aceito.pronto)
			and St.cidade.aceito or nil

		local bestG, bestT, bestScore = gens[1], temas[1], -math.huge
		local classicMap = { otimo = 3.0, bom = 2.0, normal = 1.2, ruim = 0.25 }
		local logicaMap = { [2] = 3.2, [1] = 2.1, [0] = 1.2, [-2] = 0.25 }

		for _, g in ipairs(gens) do
			for _, t in ipairs(temas) do
				local baseMult = 1.0
				if logicaOn and cfg.CombosLogica and cfg.CombosLogica[g] then
					local pts = tonumber(cfg.CombosLogica[g][t]) or 0
					baseMult = logicaMap[pts] or 1.2
				elseif cfg.Combos then
					local c = cfg.Combos[g .. "_" .. t] or cfg.Combos[t .. "_" .. g]
					if type(c) == "number" then
						baseMult = (c >= 2 and 3.0) or (c >= 1 and 2.0) or (c <= 0.5 and 0.3) or 1.2
					elseif type(c) == "string" then
						baseMult = classicMap[c] or 1.2
					end
				end

				local score = baseMult * ((modaG == g) and 2.0 or 1.0)

				-- Penalidade de repeticao (a menos que pedido da cidade exija)
				local matchesCity = false
				if aceito then
					local gMatch = (aceito.g == nil or aceito.g == g)
					local tMatch = (aceito.t == nil or aceito.t == t)
					if aceito.g and aceito.t and aceito.g == g and aceito.t == t then
						score = score + 1000
						matchesCity = true
					elseif (aceito.g and aceito.g == g and tMatch) or (aceito.t and aceito.t == t and gMatch) then
						score = score + 400
						matchesCity = true
					end
				end

				if not matchesCity and Exec.UltimoCombo == (g .. "_" .. t) and (#gens * #temas > 1) then
					score = score * 0.78
				end

				if score > bestScore then
					bestScore = score
					bestG = g
					bestT = t
				end
			end
		end

		return bestG, bestT, modaG
	end

	-- =========================================================================
	-- Engine 1: Sessao, UI Popups, Cafe, Propina, Surto, Minigames & Producao
	-- =========================================================================
	local function FecharPopupsBloqueantes()
		if not Cfg.AutoFecharPopups or not PlayerGui then
			return
		end
		local jogo = PlayerGui:FindFirstChild("Jogo")
		if not jogo then
			return
		end
		-- Se tela de titulo estiver aberta e AutoIntro ligado, chama Pronto
		local titulo = jogo:FindFirstChild("Titulo")
		if Cfg.AutoIntro and titulo and titulo.Visible == true and CanRun("pronto_btn", 1.5) then
			local ok, res = Pedir("Pronto")
			if ok and type(res) == "table" and (res.dinheiro ~= nil or res.fase ~= nil) then
				AplicarEstado(res)
			end
			titulo.Visible = false
		end
		-- Fecha paineis modais que marcam "ocupado" ou ocultam visao se visiveis
		for _, panelName in ipairs({ "Offline", "Resultado", "Diario", "EstudioAviso" }) do
			local f = jogo:FindFirstChild(panelName)
			if f and f:IsA("GuiObject") and f.Visible then
				-- Nota: apenas fecha overlays locais nao destrutivos quando AutoFarm estiver ativo
				if panelName == "Resultado" or panelName == "Offline" then
					local okBtn = f:FindFirstChild("Ok", true) or f:FindFirstChild("Continuar", true)
					if okBtn and okBtn:IsA("GuiButton") then
						pcall(function()
							if type(firesignal) == "function" then
								firesignal(okBtn.Activated)
							else
								f.Visible = false
							end
						end)
					else
						f.Visible = false
					end
				end
			end
		end
	end

	local function PassoBateria()
		local c, m = CargasPrevistas()
		if not c or c > 0 then
			return true -- tem bateria ou modo sem bateria
		end
		local tk = St and St.tokens
		if type(tk) ~= "table" then
			return false
		end
		local elapsed = os.clock() - TokenClock

		-- 1) Energetico com dinheiro
		local en = type(tk.energetico) == "table" and tk.energetico or nil
		if Cfg.AutoEnergetico and en and en.pode ~= false and not ReservandoGaragem() then
			local libera = math.max(0, (tonumber(en.liberaEm) or 0) - elapsed)
			local preco = tonumber(en.preco) or 0
			local usados = tonumber(en.usados) or 0
			local maxEn = tonumber(en.max) or 6
			if libera <= 0 and usados < maxEn and preco > 0 and DinheiroAtual() >= preco then
				if CanRun("tk_energ", 1.5) then
					local ok = Pedir("TokensEnergetico", { preco = preco })
					if ok then
						SetAcao("Energetico tomado")
						return true
					end
				end
			end
		end

		-- 2) Recarga usando Tokens
		if Cfg.AutoBateriaTokens then
			local custoTk = (Mods.ConfigTokens and Mods.ConfigTokens.Precos and tonumber(Mods.ConfigTokens.Precos.RecargaBateria)) or 15
			local liberaRec = math.max(0, (tonumber(tk.recargaLiberaEm) or 0) - elapsed)
			if (tonumber(tk.saldo) or 0) >= custoTk and liberaRec <= 0 then
				if CanRun("tk_rec", 2.0) then
					local ok = Pedir("TokensRecarregar")
					if ok then
						SetAcao("Bateria recarregada (" .. custoTk .. " tokens)")
						return true
					end
				end
			end
		end

		return false
	end

	local function PassoCafe()
		if not Cfg.AutoCafe or not St or ReservandoGaragem() then
			return
		end
		local pr = St.propina
		local precisa = false
		if type(pr) == "table" and pr.ligado == true then
			precisa = (pr.humor or "feliz") ~= "feliz"
		else
			local pMax = tonumber(St.pacienciaMax) or 100
			local pac = tonumber(St.paciencia) or pMax
			precisa = pMax > 0 and (pac / pMax) < 0.6
		end

		if not precisa then
			return
		end

		local preco = tonumber(St.precoCafe) or 0
		if DinheiroAtual() >= preco and CanRun("cafe", 1.8) then
			local ok = Pedir("Cafe")
			if ok then
				SetAcao("Cafe servido (humor/paciencia)")
			end
		end
	end

	local function PassoPropina()
		if not Cfg.AutoPropina or Exec.PropinaResolvendo then
			return false
		end
		local pr = St and St.propina
		local b = (pr and pr.besteira) or Ev.PoderBesteira
		if type(b) ~= "table" then
			return false
		end

		Exec.PropinaResolvendo = true
		task.spawn(function()
			local modo = Cfg.PropinaModo
			local escolha = "arriscar"
			if modo == "Pagar" then
				escolha = "pagar"
			elseif modo == "Smart" and b.pagaComCafe == true and (DinheiroAtual() >= (tonumber(b.preco) or 0)) then
				escolha = "pagar"
			end

			if escolha == "pagar" then
				local ok = Pedir("PropinaEscolher", { escolha = "pagar" })
				if not ok and CanRun("prop_arr_fb", 1) then
					escolha = "arriscar"
				else
					if pr then pr.besteira = nil end
					Ev.PoderBesteira = nil
					Exec.PropinaResolvendo = false
					SetAcao("Besteira Poder resolvida (pagar)")
					return
				end
			end

			Pedir("PropinaEscolher", { escolha = "arriscar" })
			local okReq, req = Pedir("DesafioBesteira", { tipo = b.tipo })
			if okReq and type(req) == "table" and req.id then
				ResolverDesafio(req)
			elseif Ev.DesafioPendente then
				ResolverDesafio(Ev.DesafioPendente)
			end
			if pr then pr.besteira = nil end
			Ev.PoderBesteira = nil
			Exec.PropinaResolvendo = false
		end)

		return true
	end

	local function PassoMinigameBesteira()
		if not Cfg.AutoMinigames or not St or type(St.besteira) ~= "table" then
			return false
		end
		local b = St.besteira
		local tipo = b.tipo
		if not tipo then
			return false
		end

		local cfgB = Mods.Config and Mods.Config.Besteiras and Mods.Config.Besteiras[tipo]
		local minWait = (cfgB and tonumber(cfgB.minimo)) or 0.35
		local decorrido = os.clock() - (Exec.BesteiraIniClock or 0)
		if decorrido < (minWait + 0.22) then
			return true -- aguardando timer minimo seguro (evita "Rapido demais!")
		end

		if not CanRun("besteira_" .. tostring(tipo), 0.7) then
			return true
		end

		local payload = nil
		if tipo == "cidade_apagada" then
			payload = { acao = "segurou" }
		elseif tipo == "personagem_branco" then
			payload = { escolha = tonumber(b.certo) or 1 }
		elseif tipo == "8000_prints" then
			payload = { acao = "fechou" }
		elseif tipo == "dinossauro" then
			payload = { escolha = (Cfg.DinoModo == "deixar") and "deixar" or "tirar" }
		else
			payload = { acao = "fechou" }
		end

		local ok, res1, res2 = Pedir("ResolverBesteira", payload)
		if ok and res1 ~= false then
			St.besteira = nil
			SetAcao("Besteira limpa: " .. tostring(tipo))
		elseif tostring(res2) == "Rápido demais!" then
			Exec.BesteiraIniClock = os.clock() - minWait * 0.5
		end
		return true
	end

	local function PassoProducao()
		if not St then
			return
		end

		-- Prioridade 1: Surto
		if St.surto == true then
			if Cfg.AutoSurto and CanRun("surto", 0.9) then
				local modo = (Cfg.SurtoModo == "xingar") and "xingar" or "desculpa"
				Pedir("Surto", modo)
				SetAcao("Surto resolvido: " .. modo)
			end
			return
		end

		-- Prioridade 2: Desafios & Propina & Besteiras
		if Cfg.AutoDesafios and Ev.DesafioPendente and not Exec.DesafioAtivoId then
			task.spawn(ResolverDesafio, Ev.DesafioPendente)
			return
		end
		if PassoPropina() then
			return
		end
		if PassoMinigameBesteira() then
			return
		end

		-- Usar Ideia da Cidade no projeto aberto quando apropriado
		if Cfg.AutoUsarIdeia and St.projeto and St.cidade and St.cidade.podeIdeia == true
			and type(St.cidade.ideias) == "table" and #St.cidade.ideias > 0 then
			if CanRun("usar_ideia", 1.5) then
				Pedir("CidadeUsarIdeia", {})
				SetAcao("Ideia aplicada no projeto!")
			end
		end

		-- Cafe proativo se humor caiu
		PassoCafe()

		if not Cfg.AutoFarm then
			return
		end

		-- Intro / Tutorial inicial
		if St.etapa == "intro" then
			if Cfg.AutoIntro and CanRun("dialogo_visto", 2.0) then
				Pedir("DialogoVisto", { missao = "pular" })
			end
			return
		end

		-- Fase: LIVRE -> Iniciar Novo Projeto
		if St.fase == "livre" and not St.projeto then
			if not PassoBateria() then
				SetAcao("Aguardando bateria...")
				return
			end
			if CanRun("novo_proj", 0.55) then
				local g, t, modaG = MelhorCombo()
				Exec.UltimoCombo = g .. "_" .. t
				local ok, res = Pedir("NovoProjeto", { genero = g, tema = t })
				if ok and res ~= false then
					local tag = (modaG == g) and " [MODA x2]" or ""
					SetAcao(string.format("Projeto: %s + %s%s", tostring(g), tostring(t), tag))
				end
			end
			return
		end

		-- Fase: ORDENS -> Escolher melhor ordem (Logica "certa" ou Ordem sequencial)
		if St.fase == "ordens" and Cfg.AutoOrdens then
			if not CanRun("dar_ordem", 0.28) then
				return
			end
			local pr = St.propina
			local escolhaId = nil

			if type(pr) == "table" and pr.ligado == true and type(pr.decisao) == "table"
				and type(pr.decisao.opcoes) == "table" and #pr.decisao.opcoes > 0 then
				local projG = St.projeto and St.projeto.genero
				local cp = Mods.ConfigPoder
				-- 1) Resposta garantida pelo ConfigPoder.respostaCerta (Logica)
				if cp and type(cp.respostaCerta) == "function" and projG then
					for _, op in ipairs(pr.decisao.opcoes) do
						local okC, certa = pcall(cp.respostaCerta, projG, op.pergunta)
						if okC and certa and op.resposta == certa then
							escolhaId = op.id
							break
						end
					end
				end
				-- 2) Fallback: palpite da UI ou primeira opcao
				if not escolhaId then
					escolhaId = (pr.decisao.palpite and pr.decisao.palpite) or pr.decisao.opcoes[1].id
				end
			elseif Mods.Config and Mods.Config.Ordens then
				-- Modo Classico: pega ordem exata pelo indice ("mapa", "personagem", "som", "bugs")
				local idx = tonumber(St.ordemAtual) or 1
				local ord = Mods.Config.Ordens[idx] or Mods.Config.Ordens[1]
				escolhaId = ord and ord.id
			end

			if escolhaId then
				Pedir("DarOrdem", escolhaId)
				SetAcao("Ordem enviada: " .. tostring(escolhaId))
			end
			return
		end

		-- Fase: PRONTO -> Lancar
		if St.fase == "pronto" and Cfg.AutoLancar then
			if CanRun("lancar", 0.45) then
				Pedir("Lancar")
				SetAcao("Jogo lancado!")
			end
		end
	end

	-- =========================================================================
	-- Engine 2: ROI & Progressao (Garagem, UpdPedir, Setup, Equipe, Fases, etc.)
	-- =========================================================================
	-- Replicacao do calculo de payback de ConfigUpd + Resultado
	local function PaybackMelhorJogo()
		local ren = St and St.renda
		local jogos = ren and ren.jogos
		if type(jogos) ~= "table" or #jogos == 0 then
			return nil
		end

		local cu = Mods.ConfigUpd
		local meiaVida = (tonumber(ren.meiaVida) and tonumber(ren.meiaVida) > 0) and tonumber(ren.meiaVida) or 600
		local piso = math.clamp(tonumber(ren.piso) or 0.1, 0, 1)
		local clkDiff = math.max(0, os.clock() - StClock)
		local dinheiro = DinheiroAtual()
		local reservaPct = (cu and cu.MeusJogosClaro and tonumber(cu.MeusJogosClaro.ReservaMin)) or 0.05
		local oracleMax = (cu and cu.MeusJogosClaro and tonumber(cu.MeusJogosClaro.PaybackVale)) or 900
		local minCansado = (cu and cu.MeusJogosClaro and tonumber(cu.MeusJogosClaro.BateriaCheia)) or 0.6

		local orcamento = dinheiro * (1 - reservaPct)
		local melhor = nil
		local bestPayback = math.huge

		for _, j in ipairs(jogos) do
			if type(j) == "table" and j.id and j.max ~= true then
				local pico = tonumber(j.pico) or 0
				local prox = tonumber(j.prox) or 0
				local preco = tonumber(j.preco) or 0
				if preco > 0 and preco <= orcamento and prox > 0 then
					local idade = (tonumber(j.idade) or 0) + clkDiff
					local fator = math.clamp(piso + (1 - piso) * (0.5 ^ (idade / meiaVida)), 0, 1)
					local atual = pico * fator
					local deltaGanhoSeg = math.max(0, prox - atual)
					if deltaGanhoSeg > 0 and fator < math.max(minCansado, piso + 0.02) then
						local payback = preco / deltaGanhoSeg
						if payback <= oracleMax and payback < bestPayback then
							bestPayback = payback
							melhor = { id = j.id, preco = preco, nome = j.nome or tostring(j.id), payback = payback }
						end
					end
				end
			end
		end
		return melhor
	end

	-- Replicacao de Estudio.proximaFase()
	local function InfoProximaFase()
		local est = St and St.estudio
		local ce = Mods.ConfigEstudio
		if type(est) ~= "table" or not ce or type(ce.totalFases) ~= "function" then
			return nil
		end
		local atual = tonumber(est.fase) or 1
		if atual >= ce.totalFases() then
			return nil
		end
		local proxIdx = atual + 1
		local info = ce.fase(proxIdx)
		if type(info) ~= "table" then
			return nil
		end
		local p = type(est.proxima) == "table" and est.proxima or {}
		local fasReq = tonumber(p.fasPede) or tonumber(info.fasPede) or 0
		local garagemOk = (p.garagemOk ~= false) and (info.requer ~= "garagem" or est.garagem == true)
		local chefaoOk = (p.chefaoOk ~= false)
		return {
			idx = proxIdx,
			nome = info.nome or ("Fase " .. proxIdx),
			preco = tonumber(info.preco) or 0,
			fasOk = (tonumber(St.fas) or 0) >= fasReq,
			garagemOk = garagemOk,
			chefaoOk = chefaoOk,
		}
	end

	local function PassoProgressao()
		if not St then
			return
		end
		local dinheiro = DinheiroAtual()

		-- 1) Comprar Garagem (Desbloqueia estudio / mundo)
		if Cfg.AutoGaragem and St.etapa == "juntar_garagem" then
			local custoG = (Mods.Config and Mods.Config.Capitulo and tonumber(Mods.Config.Capitulo.CustoGaragem)) or 500
			if dinheiro >= custoG and CanRun("garagem", 2.0) then
				Pedir("ComprarGaragem")
				SetAcao("Garagem alugada!")
				return
			end
		end

		-- 2) Premio Diario & Fabrica Abrir (nao gastam dinheiro)
		if Cfg.AutoDiario and type(St.premiodiario) == "table"
			and St.premiodiario.liberado == true and St.premiodiario.pode == true then
			if CanRun("diario", 3.0) then
				Pedir("DiarioPegar")
				SetAcao("Premio diario coletado!")
			end
		end

		if Cfg.AutoFabricaAbrir and type(St.fabrica) == "table" and (tonumber(St.fabrica.estoque) or 0) > 0 then
			if CanRun("fab_abrir", 1.2) then
				Pedir("FabricaAbrir")
				SetAcao("Caixa da fabrica aberta!")
			end
		end

		-- Reserva de seguranca antes da garagem
		if ReservandoGaragem() then
			return
		end

		-- 3) Atualizacao de Jogos cansados (UpdPedir) por ROI
		if Cfg.AutoUpd and Remotes.UpdPedir and CanRun("upd_jogo", 2.0) then
			local alvo = PaybackMelhorJogo()
			if alvo then
				local ok = InvokeSafe(Remotes.UpdPedir, "Atualizar", { id = alvo.id, preco = alvo.preco })
				if ok then
					SetAcao(string.format("Upd: %s (ROI %ds)", alvo.nome, math.floor(alvo.payback)))
					return
				end
			end
		end

		-- 4) Dedo Turbo (SortePedir)
		if Cfg.AutoDedo and Remotes.SortePedir then
			if os.clock() >= Sorte.ProxSync then
				Sorte.ProxSync = os.clock() + 4
				local ok, res = InvokeSafe(Remotes.SortePedir, "Estado")
				if ok and type(res) == "table" then
					Sorte.Estado = res
				end
			end
			local custoDedo = Sorte.Estado and tonumber(Sorte.Estado.custoDedo)
			if custoDedo and dinheiro >= custoDedo and CanRun("dedo_buy", 1.5) then
				local ok, res = InvokeSafe(Remotes.SortePedir, "ComprarDedo")
				if ok and type(res) == "table" then
					Sorte.Estado = res
					SetAcao("Dedo Turbo melhorado!")
					return
				end
			end
		end

		-- 5) Estudio Show (Rebirth - apenas se ativado pelo usuario)
		local est = St.estudio
		if Cfg.AutoShow and type(est) == "table" and type(est.show) == "table" and est.show.aberto == true then
			local ce = Mods.ConfigEstudio
			local minF = (ce and ce.Show and tonumber(ce.Show.FaseMinima)) or 4
			if (tonumber(est.fase) or 1) >= minF and CanRun("est_show", 4.0) then
				Pedir("EstudioShow", { temporada = (tonumber(est.temporada) or 1) + 1 })
				SetAcao("Estudio Show iniciado!")
				return
			end
		end

		-- 6) Avancar Fase do Estudio (Prioritario quando elegivel e acessivel)
		local proxFase = Cfg.AutoFaseEstudio and InfoProximaFase() or nil
		if proxFase and proxFase.garagemOk and proxFase.fasOk and proxFase.chefaoOk then
			if dinheiro >= proxFase.preco and CanRun("est_fase", 2.0) then
				local ok = Pedir("EstudioFase")
				if ok then
					SetAcao("Estudio avancou para: " .. proxFase.nome)
					return
				end
			end
		end

		-- 7) Escolher compra mais barata/eficiente entre Setup Upgrades e Equipe
		local candidatos = {}

		if Cfg.AutoUpgrades and Mods.Config and type(Mods.Config.Upgrades) == "table" then
			local ups = type(St.upgrades) == "table" and St.upgrades or {}
			for _, u in ipairs(Mods.Config.Upgrades) do
				local lv = tonumber(ups[u.id]) or 0
				local custo = math.floor((u.custoBase or 100) * ((u.custoMult or 1.5) ^ lv))
				if custo > 0 and dinheiro >= custo then
					table.insert(candidatos, { kind = "setup", id = u.id, nome = u.nome or u.id, custo = custo })
				end
			end
		end

		if Cfg.AutoEquipe and type(est) == "table" and Mods.ConfigEstudio and type(Mods.ConfigEstudio.Equipe) == "table" then
			local ce = Mods.ConfigEstudio
			local eq = type(est.equipe) == "table" and est.equipe or {}
			local faseAtual = tonumber(est.fase) or 1
			for _, m in ipairs(ce.Equipe) do
				local lv = tonumber(eq[m.id]) or 0
				local maxLv = tonumber(m.maxNivel) or 999
				local liberado = faseAtual >= (tonumber(m.fase) or 1)
				if liberado and lv < maxLv and type(ce.custo) == "function" then
					local custo = tonumber(ce.custo(m, lv)) or math.huge
					if custo > 0 and dinheiro >= custo then
						local qtd = 1
						local ok10, custo10 = pcall(ce.custo, m, lv, 10)
						if ok10 and tonumber(custo10) and tonumber(custo10) <= (dinheiro * 0.25) and (lv + 10) <= maxLv then
							qtd = 10
						end
						table.insert(candidatos, { kind = "equipe", id = m.id, nome = m.nome or m.id, custo = custo, qtd = qtd })
					end
				end
			end
		end

		if #candidatos > 0 then
			table.sort(candidatos, function(a, b) return a.custo < b.custo end)
			local melhor = candidatos[1]
			-- Se estivermos quase alcancando a proxima fase (>40% do preco da fase) e ela esta desbloqueada, economiza
			local pouparParaFase = proxFase and proxFase.garagemOk and proxFase.fasOk and proxFase.chefaoOk
				and (melhor.custo > proxFase.preco * 0.4) and (dinheiro >= proxFase.preco * 0.4)
			if not pouparParaFase and CanRun("buy_best", 0.65) then
				if melhor.kind == "setup" then
					Pedir("Upgrade", melhor.id)
				else
					Pedir("EstudioUpar", { id = melhor.id, qtd = melhor.qtd or 1 })
				end
				SetAcao(string.format("Up: %s ($%s)", melhor.nome, FmtNum(melhor.custo)))
				return
			end
		end

		-- 8) Fabrica Upar
		if Cfg.AutoFabricaUpar and type(St.fabrica) == "table" and Mods.ConfigFabrica then
			local nvAtual = tonumber(St.fabrica.nivel) or 0
			local proxNv = Mods.ConfigFabrica.Niveis and Mods.ConfigFabrica.Niveis[nvAtual + 1]
			if proxNv and tonumber(proxNv.preco) and dinheiro >= tonumber(proxNv.preco) then
				if CanRun("fab_up", 3.0) then
					Pedir("FabricaComprar")
					SetAcao("Fabrica nivel " .. (nvAtual + 1))
					return
				end
			end
		end

		-- 9) Decorar (Comprar e Equipar itens nao-ouro / nao-raros)
		if Cfg.AutoDecorar and type(St.decorar) == "table" and CanRun("decor", 2.5) then
			local dec = St.decorar
			local precos = type(dec.precos) == "table" and dec.precos or {}
			local itens = type(dec.itens) == "table" and dec.itens or {}
			local equip = type(dec.equip) == "table" and dec.equip or {}

			-- Primeiro equipa algum item possuido se o grupo estiver vazio
			for itemId, dono in pairs(itens) do
				if dono and Mods.ConfigDecorar and type(Mods.ConfigDecorar.item) == "function" then
					local it = Mods.ConfigDecorar.item(itemId)
					if it and it.grupo and equip[it.grupo] == nil then
						Pedir("DecorEquipar", itemId)
						SetAcao("Decor equipado: " .. tostring(itemId))
						return
					end
				end
			end

			-- Compra o item mais barato ainda nao possuido
			local bestId, bestPrice = nil, math.huge
			for itemId, p in pairs(precos) do
				local preco = tonumber(p)
				if preco and preco > 0 and not itens[itemId] and dinheiro >= preco and preco < bestPrice then
					local pode = true
					if Mods.ConfigDecorar and type(Mods.ConfigDecorar.item) == "function" then
						local it = Mods.ConfigDecorar.item(itemId)
						if it and (it.ouro == true or it.raro == true) then
							pode = false
						end
					end
					if pode then
						bestId, bestPrice = itemId, preco
					end
				end
			end
			if bestId then
				Pedir("DecorComprar", { id = bestId, preco = bestPrice })
				SetAcao("Decor comprado: " .. tostring(bestId))
			end
		end
	end

	-- =========================================================================
	-- Engine 3: Cidade, Eventos, Hype, Jetpack, Garagem & Defesa Copiar
	-- =========================================================================
	local function PassoHype()
		if not Cfg.AutoHype or not Remotes.SortePedir or not St then
			return
		end
		if St.surto or St.etapa == "intro" then
			return
		end
		local cs = Mods.ConfigSorte and Mods.ConfigSorte.Hype
		local espera = math.max(0.5, (cs and tonumber(cs.EnvioACada)) or 0.5)
		local porSeg = (cs and tonumber(cs.MaxToquesPorSeg)) or 12
		local maxEnvio = (cs and tonumber(cs.MaxPorEnvio)) or 40
		local qtd = math.clamp(math.floor(porSeg * espera), 1, maxEnvio)

		if CanRun("hype_tap", espera) then
			InvokeSafe(Remotes.SortePedir, "Hype", qtd)
		end
	end

	local function PassoSegurancaEGaragem()
		if not St then
			return
		end
		-- Fechar portao automaticamente se pedido
		if Cfg.AutoFecharGaragem and St.garagemaberta == true and CanRun("garagem_porta", 3.0) then
			Pedir("GaragemMudar", { aberta = false })
			SetAcao("Portao da garagem fechado")
		end

		-- Renovar protecoes contra copia
		if Cfg.AutoDefesaCopiar and type(St.copiar) == "table" and Mods.ConfigCopiar
			and type(Mods.ConfigCopiar.Protecoes) == "table" and CanRun("copiar_def", 3.0) then
			local prot = type(St.copiar.protecoes) == "table" and St.copiar.protecoes or {}
			for _, p in ipairs(Mods.ConfigCopiar.Protecoes) do
				local resta = tonumber(prot[p.id]) or 0
				if resta < 25 then
					local renda = tonumber(St.rendaPorSeg) or 0
					local estCusto = renda * (tonumber(p.segundos) or 180)
					if DinheiroAtual() >= estCusto then
						local ok = Pedir("CopiarComprar", { item = p.id })
						if ok then
							SetAcao("Protecao ativada: " .. tostring(p.nome or p.id))
							break
						end
					end
				end
			end
		end
	end

	local function PassoJetpack()
		if not Cfg.AutoJetpack or not St or type(St.locomocao) ~= "table" or St.locomocao.tem ~= true then
			return
		end
		local loc = St.locomocao
		local cl = Mods.ConfigLocomocao
		local maxLv = (cl and tonumber(cl.MaxNivel)) or 10
		local niveis = type(loc.niveis) == "table" and loc.niveis or {}
		local precos = type(loc.precos) == "table" and loc.precos or {}

		local bestTree, bestCost = nil, math.huge
		for _, arv in ipairs((cl and cl.Arvores) or { { id = "combustivel" }, { id = "velocidade" }, { id = "recarga" } }) do
			local id = type(arv) == "table" and arv.id or tostring(arv)
			local lv = tonumber(niveis[id]) or 0
			local c = tonumber(precos[id])
			if not c and cl and type(cl.preco) == "function" then
				c = tonumber(cl.preco(St.rendaPorSeg or 0, lv))
			end
			if lv < maxLv and c and DinheiroAtual() >= c and c < bestCost then
				bestTree, bestCost = id, c
			end
		end

		if not bestTree or not CanRun("jetpack_up", 3.0) then
			return
		end

		local hrp = GetHRP()
		local oficinaPos = typeof(loc.oficina) == "Vector3" and loc.oficina or Exec.OficinaPos
		if not oficinaPos and not Exec.OficinaTentado and cl and type(cl.oficinaNoMundo) == "function" then
			Exec.OficinaTentado = true
			local okO, pos = pcall(cl.oficinaNoMundo)
			if okO and typeof(pos) == "Vector3" then
				Exec.OficinaPos = pos
				oficinaPos = pos
			end
		end

		local maxDist = (tonumber(loc.oficinaDistancia) or 30) - 3
		local perto = (loc.exigeOficina ~= true) or (hrp and oficinaPos and DistXZ(hrp.Position, oficinaPos) <= maxDist)
		if perto then
			Pedir("JetpackComprar", { arvore = bestTree })
			SetAcao("Jetpack upgrade: " .. bestTree)
		elseif PodeTeleportarNoMundo() and oficinaPos then
			ComPosicaoTemporaria(oficinaPos, function()
				Pedir("JetpackComprar", { arvore = bestTree })
				SetAcao("Jetpack upgrade (TP): " .. bestTree)
			end)
		end
	end

	local function PassoCidade()
		local cid = St and St.cidade
		if type(cid) ~= "table" or cid.liberado ~= true then
			return
		end

		-- Entregar pedido pronto
		if Cfg.AutoCidadePedidos and type(cid.aceito) == "table" and cid.aceito.pronto == true then
			local entregas = type(cid.entregas) == "table" and cid.entregas or {}
			local dest = entregas[cid.aceito.cliente]
			local hrp = GetHRP()
			local raio = (Mods.ConfigCidade and Mods.ConfigCidade.Pedidos and Mods.ConfigCidade.Pedidos.RaioEntrega) or 14

			if typeof(dest) == "Vector3" and hrp then
				if DistXZ(hrp.Position, dest) <= raio and CanRun("cid_entregar", 2.0) then
					Pedir("CidadeEntregar")
					SetAcao("Pedido entregue!")
					return
				elseif PodeTeleportarNoMundo() and CanRun("cid_entregar", 2.5) then
					ComPosicaoTemporaria(dest, function()
						Pedir("CidadeEntregar")
						SetAcao("Pedido entregue (TP)!")
					end)
					return
				end
			end
		end

		-- Aceitar pedido disponivel se nao houver um ativo
		if Cfg.AutoCidadePedidos and cid.pedidosOn == true and not cid.aceito
			and type(cid.pedidos) == "table" and #cid.pedidos > 0 then
			local primeiro = cid.pedidos[1]
			if type(primeiro) == "table" and primeiro.id then
				local hrp = GetHRP()
				local balcao = cid.balcao
				local raio = (Mods.ConfigCidade and Mods.ConfigCidade.Pedidos and Mods.ConfigCidade.Pedidos.RaioBalcao) or 14
				local perto = (typeof(balcao) ~= "Vector3") or (hrp and DistXZ(hrp.Position, balcao) <= raio)

				if perto and CanRun("cid_aceitar", 2.0) then
					Pedir("CidadeAceitar", { id = primeiro.id })
					SetAcao("Pedido aceito: #" .. tostring(primeiro.id))
					return
				elseif PodeTeleportarNoMundo() and typeof(balcao) == "Vector3" and CanRun("cid_aceitar", 2.5) then
					ComPosicaoTemporaria(balcao, function()
						Pedir("CidadeAceitar", { id = primeiro.id })
						SetAcao("Pedido aceito no balcao!")
					end)
					return
				end
			end
		end

		-- Coletas de mundo na cidade: Baloes & Fila de Autografos
		if PodeTeleportarNoMundo() and St.areas and St.areas.rua == true then
			if type(cid.baloes) == "table" and #cid.baloes > 0 and CanRun("cid_baloes", 1.2) then
				for _, b in ipairs(cid.baloes) do
					if type(b) == "table" and b.i and typeof(b.p) == "Vector3" then
						ComPosicaoTemporaria(b.p, function()
							Pedir("CidadeBalao", { i = b.i })
						end)
						SetAcao("Balao coletado (#" .. tostring(b.i) .. ")")
						break
					end
				end
			elseif type(cid.fila) == "table" and cid.fila.pos and CanRun("cid_autog", 1.5) then
				local pos = typeof(cid.fila.pos) == "Vector3" and cid.fila.pos or cid.balcao
				if typeof(pos) == "Vector3" then
					ComPosicaoTemporaria(pos, function()
						Pedir("CidadeAutografoInicio")
						task.wait(0.15)
						Pedir("CidadeAutografar")
						SetAcao("Fa autografado!")
					end)
				end
			end
		end
	end

	local function PassoEventos()
		if not Remotes.EventosPedir then
			return
		end
		-- Sincroniza eventos inicialmente
		if Ev.UltimoSync == 0 then
			Ev.UltimoSync = os.clock()
			local ok, res = InvokeSafe(Remotes.EventosPedir, "Sync")
			if ok and type(res) == "table" then
				Ev.Servidor = res.servidor or Ev.Servidor
				Ev.Pessoal = res.pessoal or Ev.Pessoal
				Ev.Ideia = res.ideia or Ev.Ideia
			end
		end

		if not Cfg.AutoEventos then
			return
		end

		-- Mantem estado desocupado para nao travar eventos pessoais
		if CanRun("ev_ocup", 12) then
			InvokeSafe(Remotes.EventosPedir, "Ocupado", false)
		end

		-- Evento pessoal: Apagao / ChuvaBugs
		if type(Ev.Pessoal) == "table" and not Ev.Pessoal.terminou and Ev.Pessoal.id then
			local evId = Ev.Pessoal.id
			if Cfg.EventosPropina and not Ev.Pessoal.protegido and CanRun("ev_prop", 3.0) then
				InvokeSafe(Remotes.EventosPedir, "Propina", { ev = evId })
				SetAcao("Propina de evento paga")
			elseif Ev.Pessoal.tipo == "apagao" and CanRun("ev_consert", 2.5) then
				-- Tenta consertar apagao
				local ok, res = InvokeSafe(Remotes.EventosPedir, "Consertar", { ev = evId })
				if ok and res ~= false then
					SetAcao("Apagao consertado!")
				end
			end
		end

		-- Evento servidor: Toques em chefes (bugzao / craude_gigante / dinos / copiao)
		if type(Ev.Servidor) == "table" and not Ev.Servidor.terminou and Ev.Servidor.id then
			local t = Ev.Servidor.tipo
			if t == "bugzao" or t == "craude_gigante" or t == "dinos" or t == "copiao" then
				if CanRun("ev_toque", 0.35) then
					local maxEnvio = (Mods.ConfigEventos and Mods.ConfigEventos.Geral and tonumber(Mods.ConfigEventos.Geral.ToquesPorEnvio)) or 10
					InvokeSafe(Remotes.EventosPedir, "Toque", { ev = Ev.Servidor.id, n = maxEnvio })
				end
			end
		end

		-- Ideia Perdida
		if PodeTeleportarNoMundo() and type(Ev.Ideia) == "table" and Ev.Ideia.id and not Ev.Ideia.pego
			and tonumber(Ev.Ideia.x) and tonumber(Ev.Ideia.z) and CanRun("ev_ideia", 2.0) then
			local pos = Vector3.new(Ev.Ideia.x, 3, Ev.Ideia.z)
			ComPosicaoTemporaria(pos, function()
				local ok = InvokeSafe(Remotes.EventosPedir, "Pegar", { ev = Ev.Ideia.id, alvo = "ideia", n = 1 })
				if ok then
					Ev.Ideia.pego = true
					SetAcao("Ideia Perdida coletada!")
				end
			end)
		end
	end

	-- =========================================================================
	-- Interface Minimalista Escuro + Dourado (MizuUtilityUI) - 4 Abas
	-- =========================================================================
	local OldGui = PlayerGui:FindFirstChild("MizuUtilityUI")
	if OldGui then
		OldGui:Destroy()
	end

	local Pal = {
		Bg = Color3.fromRGB(14, 14, 16),
		Card = Color3.fromRGB(20, 20, 24),
		CardAlt = Color3.fromRGB(26, 26, 31),
		Border = Color3.fromRGB(196, 154, 69),
		BorderDim = Color3.fromRGB(58, 52, 40),
		Text = Color3.fromRGB(240, 240, 244),
		Muted = Color3.fromRGB(150, 150, 162),
		Gold = Color3.fromRGB(218, 173, 82),
		Green = Color3.fromRGB(80, 210, 130),
		Off = Color3.fromRGB(52, 52, 60),
	}

	local Screen = Instance.new("ScreenGui")
	Screen.Name = "MizuUtilityUI"
	Screen.ResetOnSpawn = false
	Screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	Screen.DisplayOrder = 999
	Screen.Enabled = false -- Inicia oculto (RightShift ou Insert para abrir)
	Screen.Parent = PlayerGui

	local Main = Instance.new("Frame")
	Main.Name = "Main"
	Main.Size = UDim2.fromOffset(470, 560)
	Main.Position = UDim2.new(0.5, -235, 0.5, -280)
	Main.BackgroundColor3 = Pal.Bg
	Main.BorderSizePixel = 0
	Main.Active = true
	Main.Parent = Screen

	local MainCorner = Instance.new("UICorner")
	MainCorner.CornerRadius = UDim.new(0, 10)
	MainCorner.Parent = Main

	local MainStroke = Instance.new("UIStroke")
	MainStroke.Color = Pal.Border
	MainStroke.Thickness = 1.4
	MainStroke.Transparency = 0.25
	MainStroke.Parent = Main

	-- Topbar + Drag
	local Header = Instance.new("Frame")
	Header.Size = UDim2.new(1, 0, 0, 40)
	Header.BackgroundColor3 = Pal.Card
	Header.BorderSizePixel = 0
	Header.Parent = Main

	local HeaderCorner = Instance.new("UICorner")
	HeaderCorner.CornerRadius = UDim.new(0, 10)
	HeaderCorner.Parent = Header

	local Title = Instance.new("TextLabel")
	Title.BackgroundTransparency = 1
	Title.Position = UDim2.fromOffset(14, 0)
	Title.Size = UDim2.new(1, -110, 1, 0)
	Title.Font = Enum.Font.GothamBold
	Title.TextSize = 14
	Title.TextColor3 = Pal.Gold
	Title.TextXAlignment = Enum.TextXAlignment.Left
	Title.Text = "El Gato Hack  ·  MINHA IA É BURRA"
	Title.Parent = Header

	local function MakeHdrBtn(txt, offsetRight, cb)
		local b = Instance.new("TextButton")
		b.Size = UDim2.fromOffset(26, 26)
		b.Position = UDim2.new(1, -offsetRight, 0.5, -13)
		b.BackgroundColor3 = Pal.CardAlt
		b.BorderSizePixel = 0
		b.Font = Enum.Font.GothamBold
		b.TextSize = 14
		b.TextColor3 = Pal.Text
		b.Text = txt
		b.Parent = Header
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0, 6)
		c.Parent = b
		ConnectSafe(b.Activated, cb)
		return b
	end

	local Minimizado = false
	local Body = Instance.new("Frame")
	Body.Size = UDim2.new(1, 0, 1, -40)
	Body.Position = UDim2.fromOffset(0, 40)
	Body.BackgroundTransparency = 1
	Body.Parent = Main

	MakeHdrBtn("−", 64, function()
		Minimizado = not Minimizado
		Body.Visible = not Minimizado
		TweenService:Create(Main, TweenInfo.new(0.18, Enum.EasingStyle.Quad), {
			Size = Minimizado and UDim2.fromOffset(470, 40) or UDim2.fromOffset(470, 560)
		}):Play()
	end)

	MakeHdrBtn("×", 32, function()
		Screen.Enabled = false
	end)

	-- Dragging
	do
		local dragging, dragStart, startPos
		ConnectSafe(Header.InputBegan, function(inp)
			if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
				dragging = true
				dragStart = inp.Position
				startPos = Main.Position
			end
		end)
		ConnectSafe(UserInputService.InputChanged, function(inp)
			if dragging and (inp.UserInputType == Enum.UserInputType.MouseMovement or inp.UserInputType == Enum.UserInputType.Touch) then
				local delta = inp.Position - dragStart
				Main.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
			end
		end)
		ConnectSafe(UserInputService.InputEnded, function(inp)
			if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
				dragging = false
			end
		end)
	end

	-- Barra de Abas
	local TabBar = Instance.new("Frame")
	TabBar.Size = UDim2.new(1, -20, 0, 32)
	TabBar.Position = UDim2.fromOffset(10, 8)
	TabBar.BackgroundTransparency = 1
	TabBar.Parent = Body

	local TabLayout = Instance.new("UIListLayout")
	TabLayout.FillDirection = Enum.FillDirection.Horizontal
	TabLayout.Padding = UDim.new(0, 6)
	TabLayout.Parent = TabBar

	local Tabs = {}
	local ActiveTab = nil
	local StatusLabels = {}

	local function SelectTab(name)
		ActiveTab = name
		for tName, tObj in pairs(Tabs) do
			local on = (tName == name)
			tObj.Page.Visible = on
			tObj.Btn.BackgroundColor3 = on and Pal.Gold or Pal.CardAlt
			tObj.Btn.TextColor3 = on and Pal.Bg or Pal.Muted
		end
	end

	local function NewTab(name, label)
		local btn = Instance.new("TextButton")
		btn.Size = UDim2.new(0.25, -5, 1, 0)
		btn.BackgroundColor3 = Pal.CardAlt
		btn.BorderSizePixel = 0
		btn.Font = Enum.Font.GothamBold
		btn.TextSize = 12
		btn.Text = label
		btn.Parent = TabBar
		local bc = Instance.new("UICorner")
		bc.CornerRadius = UDim.new(0, 6)
		bc.Parent = btn

		local page = Instance.new("ScrollingFrame")
		page.Size = UDim2.new(1, -20, 1, -54)
		page.Position = UDim2.fromOffset(10, 46)
		page.BackgroundTransparency = 1
		page.BorderSizePixel = 0
		page.ScrollBarThickness = 4
		page.ScrollBarImageColor3 = Pal.Border
		page.AutomaticCanvasSize = Enum.AutomaticSize.Y
		page.CanvasSize = UDim2.new(0, 0, 0, 0)
		page.Visible = false
		page.Parent = Body

		local layout = Instance.new("UIListLayout")
		layout.Padding = UDim.new(0, 6)
		layout.SortOrder = Enum.SortOrder.LayoutOrder
		layout.Parent = page

		Tabs[name] = { Btn = btn, Page = page }
		ConnectSafe(btn.Activated, function()
			SelectTab(name)
		end)
		return page
	end

	local function AddSection(page, titleText)
		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(1, -4, 0, 22)
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.GothamBold
		lbl.TextSize = 11
		lbl.TextColor3 = Pal.Gold
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.Text = "  " .. string.upper(titleText)
		lbl.Parent = page
	end

	local function AddToggle(page, cfgKey, label, hint)
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, -6, 0, hint and 46 or 34)
		row.BackgroundColor3 = Pal.Card
		row.BorderSizePixel = 0
		row.Parent = page
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0, 7)
		c.Parent = row

		local tLbl = Instance.new("TextLabel")
		tLbl.BackgroundTransparency = 1
		tLbl.Position = UDim2.fromOffset(10, hint and 4 or 0)
		tLbl.Size = UDim2.new(1, -68, 0, hint and 22 or 34)
		tLbl.Font = Enum.Font.GothamMedium
		tLbl.TextSize = 12
		tLbl.TextColor3 = Pal.Text
		tLbl.TextXAlignment = Enum.TextXAlignment.Left
		tLbl.Text = label
		tLbl.Parent = row

		if hint then
			local hLbl = Instance.new("TextLabel")
			hLbl.BackgroundTransparency = 1
			hLbl.Position = UDim2.fromOffset(10, 24)
			hLbl.Size = UDim2.new(1, -68, 0, 18)
			hLbl.Font = Enum.Font.Gotham
			hLbl.TextSize = 10
			hLbl.TextColor3 = Pal.Muted
			hLbl.TextXAlignment = Enum.TextXAlignment.Left
			hLbl.Text = hint
			hLbl.Parent = row
		end

		local pill = Instance.new("TextButton")
		pill.Size = UDim2.fromOffset(44, 22)
		pill.Position = UDim2.new(1, -54, 0.5, -11)
		pill.BorderSizePixel = 0
		pill.Text = ""
		pill.Parent = row
		local pc = Instance.new("UICorner")
		pc.CornerRadius = UDim.new(0.5, 0)
		pc.Parent = pill

		local knob = Instance.new("Frame")
		knob.Size = UDim2.fromOffset(16, 16)
		knob.BackgroundColor3 = Color3.new(1, 1, 1)
		knob.BorderSizePixel = 0
		knob.Parent = pill
		local kc = Instance.new("UICorner")
		kc.CornerRadius = UDim.new(0.5, 0)
		kc.Parent = knob

		local function Paint(anim)
			local on = Cfg[cfgKey] == true
			local targetBg = on and Pal.Gold or Pal.Off
			local targetPos = on and UDim2.fromOffset(25, 3) or UDim2.fromOffset(3, 3)
			if anim then
				TweenService:Create(pill, TweenInfo.new(0.14), { BackgroundColor3 = targetBg }):Play()
				TweenService:Create(knob, TweenInfo.new(0.14), { Position = targetPos }):Play()
			else
				pill.BackgroundColor3 = targetBg
				knob.Position = targetPos
			end
		end
		Paint(false)

		ConnectSafe(pill.Activated, function()
			Cfg[cfgKey] = not Cfg[cfgKey]
			Paint(true)
		end)
		return Paint
	end

	local function AddCycle(page, cfgKey, label, options)
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, -6, 0, 34)
		row.BackgroundColor3 = Pal.Card
		row.BorderSizePixel = 0
		row.Parent = page
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0, 7)
		c.Parent = row

		local tLbl = Instance.new("TextLabel")
		tLbl.BackgroundTransparency = 1
		tLbl.Position = UDim2.fromOffset(10, 0)
		tLbl.Size = UDim2.new(1, -130, 1, 0)
		tLbl.Font = Enum.Font.GothamMedium
		tLbl.TextSize = 12
		tLbl.TextColor3 = Pal.Text
		tLbl.TextXAlignment = Enum.TextXAlignment.Left
		tLbl.Text = label
		tLbl.Parent = row

		local btn = Instance.new("TextButton")
		btn.Size = UDim2.fromOffset(112, 24)
		btn.Position = UDim2.new(1, -120, 0.5, -12)
		btn.BackgroundColor3 = Pal.CardAlt
		btn.BorderSizePixel = 0
		btn.Font = Enum.Font.GothamBold
		btn.TextSize = 11
		btn.TextColor3 = Pal.Gold
		btn.Text = tostring(Cfg[cfgKey] or options[1])
		btn.Parent = row
		local bc = Instance.new("UICorner")
		bc.CornerRadius = UDim.new(0, 6)
		bc.Parent = btn

		ConnectSafe(btn.Activated, function()
			local idx = table.find(options, Cfg[cfgKey]) or 0
			local nextVal = options[(idx % #options) + 1]
			Cfg[cfgKey] = nextVal
			btn.Text = tostring(nextVal)
		end)
	end

	local function AddButton(page, label, cb)
		local btn = Instance.new("TextButton")
		btn.Size = UDim2.new(1, -6, 0, 34)
		btn.BackgroundColor3 = Pal.CardAlt
		btn.BorderSizePixel = 0
		btn.Font = Enum.Font.GothamBold
		btn.TextSize = 12
		btn.TextColor3 = Pal.Gold
		btn.Text = label
		btn.Parent = page
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0, 7)
		c.Parent = btn
		local s = Instance.new("UIStroke")
		s.Color = Pal.BorderDim
		s.Thickness = 1
		s.Parent = btn
		ConnectSafe(btn.Activated, cb)
	end

	local function AddStat(page, key, titleTxt)
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, -6, 0, 30)
		row.BackgroundColor3 = Pal.Card
		row.BorderSizePixel = 0
		row.Parent = page
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0, 7)
		c.Parent = row

		local l1 = Instance.new("TextLabel")
		l1.BackgroundTransparency = 1
		l1.Position = UDim2.fromOffset(10, 0)
		l1.Size = UDim2.new(0.42, 0, 1, 0)
		l1.Font = Enum.Font.Gotham
		l1.TextSize = 11
		l1.TextColor3 = Pal.Muted
		l1.TextXAlignment = Enum.TextXAlignment.Left
		l1.Text = titleTxt
		l1.Parent = row

		local l2 = Instance.new("TextLabel")
		l2.BackgroundTransparency = 1
		l2.Position = UDim2.new(0.42, 0, 0, 0)
		l2.Size = UDim2.new(0.58, -10, 1, 0)
		l2.Font = Enum.Font.GothamBold
		l2.TextSize = 11
		l2.TextColor3 = Pal.Text
		l2.TextXAlignment = Enum.TextXAlignment.Right
		l2.Text = "—"
		l2.Parent = row
		StatusLabels[key] = l2
	end

	-- Construcao das 4 abas
	local pAuto = NewTab("Auto", "Auto")
	local pProg = NewTab("Prog", "Prog")
	local pMundo = NewTab("Mundo", "Mundo")
	local pStatus = NewTab("Status", "Status")
	SelectTab("Auto")

	-- Aba Auto
	AddSection(pAuto, "Producao & Projetos")
	AddToggle(pAuto, "AutoFarm", "Auto Criar Projetos", "Seleciona melhor combo desbloqueado + Moda + Cidade")
	AddToggle(pAuto, "AutoLogica", "Auto Logica (Respostas Certas)", "Usa ConfigPoder.respostaCerta para 100% certas")
	AddToggle(pAuto, "AutoModa", "Priorizar Moda x2", "Multiplica pontuacao do genero em tendencia")
	AddToggle(pAuto, "AutoOrdens", "Auto Dar Ordens", "Envia ordens exatas (Logica e Classico)")
	AddToggle(pAuto, "AutoLancar", "Auto Lancar Jogo")

	AddSection(pAuto, "Minigames, Humor & Sorte")
	AddToggle(pAuto, "AutoMinigames", "Auto Besteiras Classicas", "Respeita timer minimo de Config.Besteiras")
	AddCycle(pAuto, "DinoModo", "Dinossauro:", { "tirar", "deixar" })
	AddToggle(pAuto, "AutoDesafios", "Auto Desafios (Nota Perfeita)", "Calcula janela perfeito de ConfigDesafios")
	AddToggle(pAuto, "AutoPropina", "Auto Resolver Besteira (Poder)")
	AddCycle(pAuto, "PropinaModo", "Modo Poder:", { "Arriscar", "Smart", "Pagar" })
	AddToggle(pAuto, "AutoSurto", "Auto Surto")
	AddCycle(pAuto, "SurtoModo", "Modo Surto:", { "desculpa", "xingar" })
	AddToggle(pAuto, "AutoCafe", "Auto Cafe", "Mantem humor feliz / paciencia > 60%")
	AddToggle(pAuto, "AutoCliquesRevelacao", "Auto Cliques da Revelacao", "Abri + Toques maximos + Pular no SortePedir")
	AddToggle(pAuto, "AutoHype", "Auto Hype Clicker", "Envia toques no SortePedir respeitando limite")

	AddSection(pAuto, "Sessao & Popups")
	AddToggle(pAuto, "AutoIntro", "Auto Jogar / Pular Intro")
	AddToggle(pAuto, "AutoOfflineAnuncio", "Auto Dobrar Ganho Offline")
	AddToggle(pAuto, "AutoFecharPopups", "Auto Fechar Cartoes Resultado/Offline")

	-- Aba Prog
	AddSection(pProg, "Economia Inteligente & Estudio")
	AddToggle(pProg, "AutoGaragem", "Auto Alugar Garagem ($500)", "Reserva saldo ate liberar o estudio")
	AddToggle(pProg, "AutoUpd", "Auto Atualizar Jogos (UpdPedir)", "Calcula payback ROI exato de ConfigUpd")
	AddToggle(pProg, "AutoUpgrades", "Auto Upgrades Setup", "PC, Cadeira, Cafe, Monitor, Poster")
	AddToggle(pProg, "AutoEquipe", "Auto Contratar/Upar Equipe", "Craude, Prog, Arte, Teste, Mkt, Gerente")
	AddToggle(pProg, "AutoFaseEstudio", "Auto Avancar Fase Estudio", "Respeita Fas, Garagem e Chefao")
	AddToggle(pProg, "AutoDedo", "Auto Dedo Turbo (SortePedir)")
	AddToggle(pProg, "AutoShow", "Auto Show / Rebirth Temporada", "CUIDADO: Reinicia fase para ganhar Coroas")

	AddSection(pProg, "Bateria & Recompensas")
	AddToggle(pProg, "AutoBateriaTokens", "Auto Recarregar Bateria (15 Tokens)")
	AddToggle(pProg, "AutoEnergetico", "Auto Comprar Energetico ($)")
	AddToggle(pProg, "AutoDiario", "Auto Premio Diario")
	AddToggle(pProg, "AutoFabricaAbrir", "Auto Abrir Caixas Fabrica")
	AddToggle(pProg, "AutoFabricaUpar", "Auto Melhorar Fabrica")
	AddToggle(pProg, "AutoDecorar", "Auto Comprar & Equipar Decor")

	-- Aba Mundo
	AddSection(pMundo, "Cidade & Pedidos")
	AddToggle(pMundo, "AutoCidadePedidos", "Auto Pedidos Cidade", "Aceita, prioriza combo e entrega pedidos")
	AddToggle(pMundo, "AutoUsarIdeia", "Auto Usar Ideia no Projeto", "Aplica lampada de raridade no PC")
	AddToggle(pMundo, "AutoColetarMundo", "Auto TP Mundo (Baloes/Fila/Eventos)", "Move ate o alvo e retorna ao ponto original")

	AddSection(pMundo, "Eventos & Seguranca")
	AddToggle(pMundo, "AutoEventos", "Auto Eventos", "Bate em Bugzao/Dinos/Craude, conserta Apagao")
	AddToggle(pMundo, "EventosPropina", "Auto Propina em Eventos Pessoais")
	AddToggle(pMundo, "AutoJetpack", "Auto Upgrades Jetpack", "Combustivel, Velocidade e Recarga")
	AddToggle(pMundo, "AutoDefesaCopiar", "Auto Renovar Seguranca Garagem", "Tranca, Alarme, IA Seguranca e Seguro")
	AddToggle(pMundo, "AutoFecharGaragem", "Manter Portao Fechado")

	-- Aba Status
	AddSection(pStatus, "Telemetria ao Vivo")
	AddStat(pStatus, "saldo", "Saldo / Renda")
	AddStat(pStatus, "fas", "Fãs / Estudio")
	AddStat(pStatus, "bateria", "Bateria / Tokens")
	AddStat(pStatus, "moda", "Moda x2 Atual")
	AddStat(pStatus, "fase", "Fase / Projeto")
	AddStat(pStatus, "cidade", "Cidade / Pedido")
	AddStat(pStatus, "evento", "Eventos Ativos")
	AddStat(pStatus, "acao", "Ultima Acao")

	AddSection(pStatus, "Acoes Rapidas")
	AddButton(pStatus, "Forcar Sync Remotes (BarraMeta / Sorte / Eventos)", function()
		task.spawn(function()
			Pedir("BarraMetaPronta")
			local okS, s = InvokeSafe(Remotes.SortePedir, "Estado")
			if okS and type(s) == "table" then Sorte.Estado = s end
			local okE, e = InvokeSafe(Remotes.EventosPedir, "Sync")
			if okE and type(e) == "table" then
				Ev.Servidor = e.servidor
				Ev.Pessoal = e.pessoal
				Ev.Ideia = e.ideia
			end
			SetAcao("Remotes sincronizados!")
		end)
	end)

	AddButton(pStatus, "Pausar Tudo / Retomar AutoFarm", function()
		local novo = not Cfg.AutoFarm
		Cfg.AutoFarm = novo
		Cfg.AutoHype = novo
		SetAcao(novo and "AutoFarm ativado" or "AutoFarm pausado")
	end)

	-- Atalho RightShift / Insert para alternar visibilidade
	ConnectSafe(UserInputService.InputBegan, function(inp, gpe)
		if gpe then
			return
		end
		if inp.KeyCode == Enum.KeyCode.RightShift or inp.KeyCode == Enum.KeyCode.Insert then
			Screen.Enabled = not Screen.Enabled
		end
	end)

	-- =========================================================================
	-- Loops Principais & Bootstrap Inicial
	-- =========================================================================
	task.spawn(function()
		-- Registra prontidao de BarraMeta e sincroniza Sorte/Eventos uma vez
		task.wait(0.8)
		if not Exec.Rodando then return end
		Pedir("BarraMetaPronta", nil, "bm_init", 2)
		local okS, s = InvokeSafe(Remotes.SortePedir, "Estado")
		if okS and type(s) == "table" then
			Sorte.Estado = s
		end
		local okE, e = InvokeSafe(Remotes.EventosPedir, "Sync")
		if okE and type(e) == "table" then
			Ev.Servidor = e.servidor
			Ev.Pessoal = e.pessoal
			Ev.Ideia = e.ideia
			Ev.UltimoSync = os.clock()
		end
		-- Se usuario ja estiver na tela titulo ou injetou depois sem Estado recebido
		FecharPopupsBloqueantes()
		if not St and Cfg.AutoIntro then
			local okP, res = Pedir("Pronto", nil, "pronto_init", 2)
			if okP and type(res) == "table" and (res.dinheiro ~= nil or res.fase ~= nil) then
				AplicarEstado(res)
			end
		end
	end)

	-- Loop 1: Producao + Minigames + Hype (alta responsividade: 0.2s)
	task.spawn(function()
		while Exec.Rodando do
			pcall(FecharPopupsBloqueantes)
			pcall(PassoProducao)
			pcall(PassoHype)
			task.wait(0.2)
		end
	end)

	-- Loop 2: Progressao ROI + Cidade + Eventos + Mundo (cadencia suave: 0.65s)
	task.spawn(function()
		while Exec.Rodando do
			pcall(PassoProgressao)
			pcall(PassoSegurancaEGaragem)
			pcall(PassoJetpack)
			pcall(PassoCidade)
			pcall(PassoEventos)
			task.wait(0.65)
		end
	end)

	-- Loop 3: Atualizacao da telemetria visual (somente quando UI estiver visivel)
	task.spawn(function()
		while Exec.Rodando do
			if Screen.Enabled and pStatus.Visible then
				if St then
					StatusLabels.saldo.Text = string.format("$%s  (+%s/s)", FmtNum(St.dinheiro), FmtNum(St.rendaPorSeg))
					local est = type(St.estudio) == "table" and St.estudio or {}
					StatusLabels.fas.Text = string.format("%s fas · Fase %s (C:%s)", FmtNum(St.fas), tostring(est.fase or 1), tostring(est.coroas or 0))
					local c, m = CargasPrevistas()
					local tkSaldo = (type(St.tokens) == "table" and tonumber(St.tokens.saldo)) or 0
					StatusLabels.bateria.Text = c and string.format("%d/%d  ·  %d 🪙", c, m, tkSaldo) or "Ilimitada"
					local mG = ModaGeneroAtual()
					StatusLabels.moda.Text = mG and (tostring(mG) .. " (x2)") or "Inativa"
					local pStr = St.projeto and (tostring(St.projeto.genero) .. "+" .. tostring(St.projeto.tema)) or "-"
					StatusLabels.fase.Text = string.format("%s · %s", tostring(St.fase or "?"), pStr)
					local cid = St.cidade
					if type(cid) == "table" and cid.aceito then
						StatusLabels.cidade.Text = (cid.aceito.pronto and "Pronto p/ entregar" or (tostring(cid.aceito.g or "?") .. "+" .. tostring(cid.aceito.t or "?")))
					elseif type(cid) == "table" and type(cid.ideias) == "table" then
						StatusLabels.cidade.Text = "Livre · Ideias: " .. #cid.ideias
					else
						StatusLabels.cidade.Text = "Bloqueada"
					end
					local sEv = Ev.Servidor and not Ev.Servidor.terminou and Ev.Servidor.tipo or "-"
					local pEv = Ev.Pessoal and not Ev.Pessoal.terminou and Ev.Pessoal.tipo or "-"
					StatusLabels.evento.Text = string.format("Srv:%s | Pes:%s", tostring(sEv), tostring(pEv))
				else
					StatusLabels.saldo.Text = "Aguardando Estado..."
				end
				StatusLabels.acao.Text = Exec.UltimaAcao
			end
			task.wait(0.4)
		end
	end)

	-- Registra cleanup global seguro
	_G.__MizuUtilityCleanup = function()
		Exec.Rodando = false
		for _, conn in ipairs(Exec.Conns) do
			pcall(function()
				conn:Disconnect()
			end)
		end
		table.clear(Exec.Conns)
		if Screen and Screen.Parent then
			Screen:Destroy()
		end
	end

	pcall(function()
		StarterGui:SetCore("SendNotification", {
			Title = "El Gato Hack",
			Text = "Carregado com sucesso! RightShift ou Insert para abrir.",
			Duration = 4,
		})
	end)
end
