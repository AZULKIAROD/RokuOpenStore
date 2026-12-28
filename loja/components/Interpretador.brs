' Interpretador RokuApp (formato .rokuapp.json)
' Baixado do GitHub (ou copia embutida), o arquivo contem telas, elementos,
' acoes declarativas e assets em base64. Aqui ele vira nos SceneGraph de
' verdade em tempo real: CreateObject("roSGNode", ...) para cada elemento.
' Limite honesto: isto interpreta o subconjunto declarativo do formato,
' nao BrightScript arbitrario (a Roku nao tem eval de codigo baixado).

sub init()
    m.raiz = m.top.findNode("raiz")
    m.videoHost = m.top.findNode("videoHost")
    m.aviso = m.top.findNode("aviso")
    m.app = invalid
    m.pilha = []
    m.focaveis = []
    m.porId = {}
    m.acoes = {}
    m.itensLista = {}
    m.timers = []
    m.video = invalid
    m.baseTmp = ""
end sub

sub iniciar()
    m.app = m.top.appData
    if m.app = invalid then return
    decodificarAssets()
    tela = ""
    if m.app.telaInicial <> invalid then tela = m.app.telaInicial
    if tela = "" and m.app.telas <> invalid and m.app.telas.Count() > 0 then tela = m.app.telas[0].id
    m.pilha = [tela]
    mostrarTela(tela)
end sub

' ---------- assets base64 -> tmp:/ ----------
sub decodificarAssets()
    m.baseTmp = "tmp:/rokuapp/"
    CreateDirectory("tmp:/rokuapp")
    if m.app.assets = invalid then return
    slug = "app"
    if m.app.slug <> invalid then slug = m.app.slug
    m.baseTmp = "tmp:/rokuapp/" + slug + "/"
    CreateDirectory("tmp:/rokuapp/" + slug)
    for each caminho in m.app.assets
        info = m.app.assets[caminho]
        if info <> invalid and info.base64 <> invalid then
            destino = m.baseTmp + caminho
            criarPastas(destino)
            ba = CreateObject("roByteArray")
            if ba.FromBase64String(info.base64) then ba.WriteFile(destino)
        end if
    end for
end sub

sub criarPastas(destino as string)
    partes = destino.Split("/")
    atual = ""
    for i = 0 to partes.Count() - 2
        if i = 0 then
            atual = partes[0]
        else
            atual = atual + "/" + partes[i]
            CreateDirectory(atual)
        end if
    end for
end sub

function resolverUri(uri as dynamic) as string
    if uri = invalid then return ""
    texto = uri
    if Left(texto, 6) = "asset:" then return m.baseTmp + Mid(texto, 7)
    return texto
end function

' ---------- montagem de tela ----------
function acharTela(idTela as string) as object
    if m.app.telas = invalid then return invalid
    for each tela in m.app.telas
        if tela.id = idTela then return tela
    end for
    return invalid
end function

sub mostrarTela(idTela as string)
    tela = acharTela(idTela)
    if tela = invalid then
        m.aviso.text = "Tela nao encontrada no arquivo do app: " + idTela
        return
    end if
    pararTimers()
    m.raiz.RemoveChildrenIndex(m.raiz.GetChildCount(), 0)
    m.focaveis = []
    m.porId = {}
    m.acoes = {}
    m.itensLista = {}
    fundo = CreateObject("roSGNode", "Rectangle")
    fundo.width = 1920
    fundo.height = 1080
    fundo.color = valor(tela.fundo, "#101028")
    m.raiz.AppendChild(fundo)
    if tela.elementos <> invalid then
        for each el in tela.elementos
            criarElemento(el)
        end for
    end if
    foco = invalid
    if tela.foco <> invalid then foco = m.porId[tela.foco]
    if foco = invalid and m.focaveis.Count() > 0 then foco = m.focaveis[0]
    if foco <> invalid then foco.setFocus(true)
end sub

function valor(v as dynamic, padrao as string) as string
    if v = invalid or v = "" then return padrao
    return v
end function

function num(v as dynamic, padrao as float) as float
    if v = invalid then return padrao
    return v
end function

sub posicionar(no as object, el as object)
    no.translation = [num(el.x, 0), num(el.y, 0)]
end sub

sub registrar(no as object, el as object, focavel as boolean)
    if el.id <> invalid and el.id <> "" then m.porId[el.id] = no
    if focavel then m.focaveis.Push(no)
    if el.acao <> invalid then m.acoes[no.id] = el.acao
end sub

sub criarElemento(el as object)
    tipo = valor(el.tipo, "label")
    if tipo = "label" then
        no = CreateObject("roSGNode", "Label")
        no.id = valor(el.id, "")
        posicionar(no, el)
        no.width = num(el.w, 800)
        no.height = num(el.h, 60)
        no.text = valor(el.texto, "")
        no.font = "font:" + valor(el.fonte, "MediumSystemFont")
        no.color = valor(el.cor, "#FFFFFF")
        no.wrap = true
        if el.alinhamento <> invalid then no.horizAlign = el.alinhamento
        m.raiz.AppendChild(no)
        registrar(no, el, false)
    else if tipo = "rectangle" then
        no = CreateObject("roSGNode", "Rectangle")
        no.id = valor(el.id, "")
        posicionar(no, el)
        no.width = num(el.w, 200)
        no.height = num(el.h, 100)
        no.color = valor(el.cor, "#222244")
        m.raiz.AppendChild(no)
        registrar(no, el, false)
    else if tipo = "poster" then
        no = CreateObject("roSGNode", "Poster")
        no.id = valor(el.id, "")
        posicionar(no, el)
        no.width = num(el.w, 400)
        no.height = num(el.h, 300)
        no.loadDisplayMode = "scaleToFit"
        no.uri = resolverUri(el.uri)
        m.raiz.AppendChild(no)
        registrar(no, el, false)
    else if tipo = "button" then
        no = CreateObject("roSGNode", "Button")
        no.id = valor(el.id, "btn" + Str(m.focaveis.Count()))
        posicionar(no, el)
        no.minWidth = num(el.w, 320)
        no.text = valor(el.texto, "Abrir")
        no.observeField("buttonSelected", "botaoApertado")
        m.raiz.AppendChild(no)
        registrar(no, el, true)
    else if tipo = "list" or tipo = "grid" then
        criarLista(el, tipo)
    else if tipo = "fetchList" or tipo = "fetchM3u" or tipo = "fetchRss" then
        criarLista(el, "list")
        buscarLista(el)
    else if tipo = "slideshow" then
        criarSlideshow(el)
    else if tipo = "clock" then
        criarRelogio(el)
    else if tipo = "fetchText" then
        no = CreateObject("roSGNode", "Label")
        no.id = valor(el.id, "fetchText")
        posicionar(no, el)
        no.width = num(el.w, 1200)
        no.height = num(el.h, 200)
        no.wrap = true
        no.font = "font:" + valor(el.fonte, "MediumSystemFont")
        no.color = valor(el.cor, "#FFFFFF")
        no.text = valor(el.texto, "Carregando...")
        m.raiz.AppendChild(no)
        registrar(no, el, false)
        buscarTexto(el, no)
    else if tipo = "video" then
        abrirVideo(valor(el.uri, ""), valor(el.titulo, ""))
    else if tipo = "tictactoe" then
        criarJogoVelha(el)
    else if tipo = "calculator" then
        criarCalculadora(el)
    end if
end sub

' ---------- listas ----------
sub criarLista(el as object, tipo as string)
    if tipo = "grid" then
        no = CreateObject("roSGNode", "MarkupGrid")
        no.numColumns = Int(num(el.colunas, 5))
        no.numRows = Int(num(el.linhas, 3))
        no.itemSize = [num(el.itemW, 280), num(el.itemH, 245)]
    else
        no = CreateObject("roSGNode", "MarkupList")
        no.numRows = Int(num(el.linhas, 8))
        no.itemSize = [num(el.itemW, 900), num(el.itemH, 90)]
    end if
    no.id = valor(el.id, "lista")
    posicionar(no, el)
    no.itemComponentName = "AppItem"
    no.itemSpacing = [16, 16]
    no.observeField("itemSelected", "itemEscolhido")
    m.raiz.AppendChild(no)
    registrar(no, el, true)
    if el.itens <> invalid then preencherLista(no, el.itens)
end sub

sub preencherLista(no as object, itens as object)
    raiz = CreateObject("roSGNode", "ContentNode")
    acoes = []
    for each item in itens
        filho = raiz.CreateChild("ContentNode")
        filho.title = valor(item.titulo, "")
        filho.description = valor(item.descricao, "")
        if item.poster <> invalid then filho.hdPosterUrl = resolverUri(item.poster)
        if item.acao <> invalid then
            acoes.Push(item.acao)
        else if item.url <> invalid then
            acoes.Push({tipo: "openVideo", url: item.url, titulo: valor(item.titulo, "")})
        else
            acoes.Push(invalid)
        end if
    end for
    no.content = raiz
    m.itensLista[no.id] = acoes
end sub

sub itemEscolhido(evento as object)
    no = evento.GetRoSGNode()
    idx = evento.GetData()
    acoes = m.itensLista[no.id]
    if acoes <> invalid and idx >= 0 and idx < acoes.Count() then executarAcao(acoes[idx])
end sub

sub botaoApertado(evento as object)
    no = evento.GetRoSGNode()
    executarAcao(m.acoes[no.id])
end sub

' ---------- acoes declarativas ----------
sub executarAcao(acao as object)
    if acao = invalid then return
    tipo = valor(acao.tipo, "")
    if tipo = "navigate" then
        m.pilha.Push(acao.tela)
        mostrarTela(acao.tela)
    else if tipo = "back" then
        voltar()
    else if tipo = "openVideo" or tipo = "openAudio" then
        abrirVideo(valor(acao.url, ""), valor(acao.titulo, ""))
    else if tipo = "alert" then
        m.aviso.text = valor(acao.texto, "")
    else if tipo = "setText" then
        alvo = m.porId[acao.id]
        if alvo <> invalid then alvo.text = valor(acao.texto, "")
    end if
end sub

sub voltar()
    if m.videoHost.visible then
        fecharVideo()
        return
    end if
    if m.pilha.Count() > 1 then
        m.pilha.Pop()
        mostrarTela(m.pilha[m.pilha.Count() - 1])
    else
        pararTimers()
        m.top.sair = true
    end if
end sub

' ---------- video / audio ----------
sub abrirVideo(url as string, titulo as string)
    if url = "" then return
    fecharVideo()
    conteudo = CreateObject("roSGNode", "ContentNode")
    conteudo.url = resolverUri(url)
    conteudo.title = titulo
    if Instr(1, LCase(url), ".m3u8") > 0 then
        conteudo.streamFormat = "hls"
    else if Instr(1, LCase(url), ".mp3") > 0 then
        conteudo.streamFormat = "mp3"
    else
        conteudo.streamFormat = "mp4"
    end if
    m.video = CreateObject("roSGNode", "Video")
    m.video.width = 1920
    m.video.height = 1080
    m.video.content = conteudo
    m.videoHost.AppendChild(m.video)
    m.videoHost.visible = true
    m.video.control = "play"
    m.video.setFocus(true)
    m.aviso.text = "Voltar fecha o video e retorna ao app."
end sub

sub fecharVideo()
    if m.video <> invalid then
        m.video.control = "stop"
        m.videoHost.RemoveChild(m.video)
        m.video = invalid
    end if
    m.videoHost.visible = false
end sub

' ---------- HTTP (fetchText / fetchList / fetchM3u / fetchRss) ----------
sub buscarTexto(el as object, no as object)
    tarefa = CreateObject("roSGNode", "FetchTask")
    tarefa.url = valor(el.url, "")
    m.fetchPendente = {tarefa: tarefa, elemento: el, no: no, modo: "texto"}
    tarefa.observeField("resultado", "fetchChegou")
    tarefa.control = "RUN"
end sub

sub buscarLista(el as object)
    tarefa = CreateObject("roSGNode", "FetchTask")
    tarefa.url = valor(el.url, "")
    m.fetchPendente = {tarefa: tarefa, elemento: el, modo: el.tipo}
    tarefa.observeField("resultado", "fetchChegou")
    tarefa.control = "RUN"
end sub

sub fetchChegou()
    pendente = m.fetchPendente
    if pendente = invalid then return
    texto = pendente.tarefa.resultado
    el = pendente.elemento
    if texto = invalid or texto = "" then
        m.aviso.text = "Servidor do app nao respondeu: " + valor(el.url, "")
        return
    end if
    if pendente.modo = "texto" then
        dados = ParseJson(texto)
        resultado = texto
        if dados <> invalid and el.caminho <> invalid then
            resultado = Str(extrairCaminho(dados, el.caminho))
        end if
        modelo = valor(el.modelo, "{valor}")
        pendente.no.text = modelo.Replace("{valor}", resultado)
    else if pendente.modo = "fetchList" then
        dados = ParseJson(texto)
        lista = extrairCaminho(dados, valor(el.caminho, ""))
        itens = []
        if lista <> invalid then
            for each registro in lista
                itens.Push({
                    titulo: Str(registro[valor(el.campoTitulo, "title")]),
                    descricao: Str(registro[valor(el.campoDescricao, "description")]),
                    poster: registro[valor(el.campoPoster, "poster")],
                    url: registro[valor(el.campoUrl, "url")]
                })
            end for
        end if
        alvo = m.porId[el.id]
        if alvo <> invalid then preencherLista(alvo, itens)
    else if pendente.modo = "fetchM3u" then
        itens = []
        tituloAtual = ""
        for each linha in texto.Split(Chr(10))
            limpa = linha.Trim()
            if Left(limpa, 8) = "#EXTINF:" then
                partes = limpa.Split(",")
                tituloAtual = partes[partes.Count() - 1]
            else if Left(limpa, 4) = "http" then
                itens.Push({titulo: tituloAtual, descricao: "", url: limpa})
                tituloAtual = ""
            end if
        end for
        alvo = m.porId[el.id]
        if alvo <> invalid then preencherLista(alvo, itens)
    else if pendente.modo = "fetchRss" then
        itens = []
        xml = CreateObject("roXMLElement")
        if xml.Parse(texto) then
            canal = xml.GetChildElements()[0]
            if canal <> invalid then
                for each filho in canal.GetChildElements()
                    if filho.GetName() = "item" then
                        tituloItem = ""
                        urlItem = ""
                        for each campo in filho.GetChildElements()
                            if campo.GetName() = "title" then tituloItem = campo.GetText()
                            if campo.GetName() = "enclosure" then urlItem = campo.GetAttributes().url
                        end for
                        if urlItem <> invalid and urlItem <> "" then itens.Push({titulo: tituloItem, descricao: "", url: urlItem})
                    end if
                end for
            end if
        end if
        alvo = m.porId[el.id]
        if alvo <> invalid then preencherLista(alvo, itens)
    end if
end sub

function extrairCaminho(dados as object, caminho as string) as object
    if caminho = "" then return dados
    atual = dados
    for each parte in caminho.Split(".")
        if atual = invalid then return invalid
        atual = atual[parte]
    end for
    return atual
end function

' ---------- slideshow / relogio ----------
sub criarSlideshow(el as object)
    no = CreateObject("roSGNode", "Poster")
    no.id = valor(el.id, "slideshow")
    posicionar(no, el)
    no.width = num(el.w, 1600)
    no.height = num(el.h, 900)
    no.loadDisplayMode = "scaleToFit"
    m.raiz.AppendChild(no)
    registrar(no, el, false)
    m.slideNo = no
    m.slideImagens = el.imagens
    m.slideIdx = 0
    if m.slideImagens <> invalid and m.slideImagens.Count() > 0 then
        no.uri = resolverUri(m.slideImagens[0])
        timer = CreateObject("roSGNode", "Timer")
        timer.duration = num(el.intervalo, 5)
        timer.repeat = true
        timer.observeField("fire", "proximoSlide")
        timer.control = "start"
        m.timers.Push(timer)
        m.raiz.AppendChild(timer)
    end if
end sub

sub proximoSlide()
    if m.slideImagens = invalid or m.slideImagens.Count() = 0 then return
    m.slideIdx = (m.slideIdx + 1) mod m.slideImagens.Count()
    m.slideNo.uri = resolverUri(m.slideImagens[m.slideIdx])
end sub

sub criarRelogio(el as object)
    no = CreateObject("roSGNode", "Label")
    no.id = valor(el.id, "relogio")
    posicionar(no, el)
    no.width = num(el.w, 1200)
    no.height = num(el.h, 120)
    no.font = "font:" + valor(el.fonte, "LargeBoldSystemFont")
    no.color = valor(el.cor, "#FFFFFF")
    m.raiz.AppendChild(no)
    registrar(no, el, false)
    m.relogioNo = no
    atualizarRelogio()
    timer = CreateObject("roSGNode", "Timer")
    timer.duration = 1
    timer.repeat = true
    timer.observeField("fire", "atualizarRelogio")
    timer.control = "start"
    m.timers.Push(timer)
    m.raiz.AppendChild(timer)
end sub

sub atualizarRelogio()
    if m.relogioNo = invalid then return
    agora = CreateObject("roDateTime")
    agora.ToLocalTime()
    m.relogioNo.text = agora.AsDateString("long-date") + "  " + Right("0" + Str(agora.GetHours()).Trim(), 2) + ":" + Right("0" + Str(agora.GetMinutes()).Trim(), 2) + ":" + Right("0" + Str(agora.GetSeconds()).Trim(), 2)
end sub

sub pararTimers()
    for each timer in m.timers
        timer.control = "stop"
    end for
    m.timers = []
end sub

' ---------- jogo da velha ----------
sub criarJogoVelha(el as object)
    m.velha = ["", "", "", "", "", "", "", "", ""]
    m.velhaVez = "X"
    m.velhaFim = false
    status = CreateObject("roSGNode", "Label")
    status.id = "velhaStatus"
    status.translation = [num(el.x, 660), num(el.y, 120)]
    status.width = 700
    status.font = "font:MediumBoldSystemFont"
    status.text = "Vez do X"
    m.raiz.AppendChild(status)
    m.velhaStatus = status
    for i = 0 to 8
        coluna = i mod 3
        linha = Int(i / 3)
        botao = CreateObject("roSGNode", "Button")
        botao.id = "velha" + Str(i).Trim()
        botao.translation = [num(el.x, 660) + coluna * 210, num(el.y, 120) + 90 + linha * 160]
        botao.minWidth = 190
        botao.text = "."
        botao.observeField("buttonSelected", "velhaJogada")
        m.raiz.AppendChild(botao)
        m.focaveis.Push(botao)
    end for
    reiniciar = CreateObject("roSGNode", "Button")
    reiniciar.id = "velhaReiniciar"
    reiniciar.translation = [num(el.x, 660), num(el.y, 120) + 600]
    reiniciar.minWidth = 400
    reiniciar.text = "Reiniciar"
    reiniciar.observeField("buttonSelected", "velhaReiniciar")
    m.raiz.AppendChild(reiniciar)
    m.focaveis.Push(reiniciar)
end sub

sub velhaJogada(evento as object)
    if m.velhaFim then return
    no = evento.GetRoSGNode()
    idx = Val(Mid(no.id, 6))
    if m.velha[idx] <> "" then return
    m.velha[idx] = m.velhaVez
    no.text = m.velhaVez
    vencedor = velhaVencedor()
    if vencedor <> "" then
        m.velhaFim = true
        m.velhaStatus.text = vencedor + " venceu!"
    else if velhaCheia() then
        m.velhaFim = true
        m.velhaStatus.text = "Empate!"
    else
        if m.velhaVez = "X" then m.velhaVez = "O" else m.velhaVez = "X"
        m.velhaStatus.text = "Vez do " + m.velhaVez
    end if
end sub

function velhaVencedor() as string
    linhas = [[0,1,2],[3,4,5],[6,7,8],[0,3,6],[1,4,7],[2,5,8],[0,4,8],[2,4,6]]
    for each linha in linhas
        a = m.velha[linha[0]]
        if a <> "" and a = m.velha[linha[1]] and a = m.velha[linha[2]] then return a
    end for
    return ""
end function

function velhaCheia() as boolean
    for each casa in m.velha
        if casa = "" then return false
    end for
    return true
end function

sub velhaReiniciar()
    telaAtual = m.pilha[m.pilha.Count() - 1]
    mostrarTela(telaAtual)
end sub

' ---------- calculadora ----------
sub criarCalculadora(el as object)
    m.calcAtual = "0"
    m.calcAnterior = 0.0
    m.calcOperador = ""
    m.calcNovo = true
    visor = CreateObject("roSGNode", "Label")
    visor.id = "calcVisor"
    visor.translation = [num(el.x, 660), num(el.y, 100)]
    visor.width = 700
    visor.font = "font:LargeBoldSystemFont"
    visor.text = "0"
    m.raiz.AppendChild(visor)
    m.calcVisor = visor
    teclas = ["7","8","9","/","4","5","6","*","1","2","3","-","0",".","=","+","C"]
    for i = 0 to teclas.Count() - 1
        coluna = i mod 4
        linha = Int(i / 4)
        botao = CreateObject("roSGNode", "Button")
        botao.id = "calc" + Str(i).Trim()
        botao.translation = [num(el.x, 660) + coluna * 180, num(el.y, 100) + 110 + linha * 110]
        botao.minWidth = 160
        botao.text = teclas[i]
        botao.observeField("buttonSelected", "calcTecla")
        m.raiz.AppendChild(botao)
        m.focaveis.Push(botao)
    end for
end sub

sub calcTecla(evento as object)
    tecla = evento.GetRoSGNode().text
    if tecla = "C" then
        m.calcAtual = "0"
        m.calcAnterior = 0.0
        m.calcOperador = ""
        m.calcNovo = true
    else if tecla = "+" or tecla = "-" or tecla = "*" or tecla = "/" then
        calcResolver()
        m.calcAnterior = Val(m.calcAtual)
        m.calcOperador = tecla
        m.calcNovo = true
    else if tecla = "=" then
        calcResolver()
        m.calcOperador = ""
        m.calcNovo = true
    else
        if m.calcNovo or m.calcAtual = "0" then
            m.calcAtual = tecla
            m.calcNovo = false
        else
            m.calcAtual = m.calcAtual + tecla
        end if
    end if
    m.calcVisor.text = m.calcAtual
end sub

sub calcResolver()
    if m.calcOperador = "" then return
    atual = Val(m.calcAtual)
    resultado = atual
    if m.calcOperador = "+" then resultado = m.calcAnterior + atual
    if m.calcOperador = "-" then resultado = m.calcAnterior - atual
    if m.calcOperador = "*" then resultado = m.calcAnterior * atual
    if m.calcOperador = "/" and atual <> 0 then resultado = m.calcAnterior / atual
    m.calcAtual = Str(resultado).Trim()
end sub

' ---------- controle remoto ----------
function onKeyEvent(key as string, press as boolean) as boolean
    if not press then return false
    if key = "back" then
        voltar()
        return true
    end if
    if key = "up" or key = "down" or key = "left" or key = "right" then
        return moverFoco(key)
    end if
    return false
end function

function moverFoco(direcao as string) as boolean
    atual = invalid
    for each no in m.focaveis
        if no.hasFocus() then atual = no
    end for
    if atual = invalid then return false
    ' Listas/grades cuidam da propria navegacao interna.
    if atual.subtype() = "MarkupList" or atual.subtype() = "MarkupGrid" then return false
    melhor = invalid
    melhorDistancia = 999999
    for each no in m.focaveis
        if no.id <> atual.id then
            dx = no.translation[0] - atual.translation[0]
            dy = no.translation[1] - atual.translation[1]
            serve = false
            if direcao = "right" and dx > 10 then serve = true
            if direcao = "left" and dx < -10 then serve = true
            if direcao = "down" and dy > 10 then serve = true
            if direcao = "up" and dy < -10 then serve = true
            if serve then
                distancia = Abs(dx) + Abs(dy)
                if distancia < melhorDistancia then
                    melhorDistancia = distancia
                    melhor = no
                end if
            end if
        end if
    end for
    if melhor <> invalid then
        melhor.setFocus(true)
        return true
    end if
    return false
end function
