' Interpretador RokuApp (formato .rokuapp.json)
' Baixado do GitHub (ou copia embutida), o arquivo contem telas, elementos,
' acoes declarativas e assets em base64. Aqui ele vira nos SceneGraph de
' verdade em tempo real: CreateObject("roSGNode", ...) para cada elemento.
' Limite honesto: isto interpreta o subconjunto declarativo do formato,
' nao BrightScript arbitrario (a Roku nao tem eval de codigo baixado).
'
' i18n: campo de interface "idioma" ("en" padrao, "pt", "es"), passado
' pela loja. O app pode declarar "idiomas": {"padrao","suportados",
' "textos":{"chave":{"en","pt","es"}}} e qualquer campo de texto exibido
' pode ser string, objeto {"en","pt","es"} ou "@chave" (idiomas.textos).
' Fallback: idioma escolhido -> en -> pt -> es -> string original.
' Variaveis {idioma} e {lang} funcionam em textos e URLs (substituir).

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
    m.variaveis = {}
    m.jogo = invalid
    m.idioma = "en"
    m.textos = textosInternos()
end sub

' ---------- validacao (revisao Claude) ----------
function ehTexto(v as dynamic) as boolean
    return Type(v) = "String" or Type(v) = "roString"
end function
function ehObjeto(v as dynamic) as boolean
    return Type(v) = "roAssociativeArray"
end function
function ehLista(v as dynamic) as boolean
    return Type(v) = "roArray"
end function
function parseJsonSeguro(texto as dynamic) as object
    if not ehTexto(texto) then return invalid
    if Len(texto) = 0 or Len(texto) > 4194304 then return invalid
    dados = invalid
    try
        dados = parseJsonSeguro(texto)
    catch erro
        print "[RokuOpenStore] ERRO ParseJson: " + erro.message
        return invalid
    end try
    return dados
end function
function sanitizarSegmento(texto as dynamic, padrao as string) as string
    if not ehTexto(texto) then return padrao
    limpo = ""
    for i = 1 to Len(texto)
        c = Mid(texto, i, 1)
        if Instr(1, "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789._-", c) > 0 then limpo = limpo + c else limpo = limpo + "-"
    end for
    limpo = limpo.Trim()
    while Left(limpo, 1) = "." or Left(limpo, 1) = "-"
        limpo = Mid(limpo, 2)
    end while
    if limpo = "" or limpo = "." or limpo = ".." then return padrao
    if Len(limpo) > 80 then limpo = Left(limpo, 80)
    return limpo
end function
function sanitizarCaminho(caminho as dynamic) as string
    if not ehTexto(caminho) then return ""
    texto = caminho.Replace(Chr(92), "/").Trim()
    if texto = "" or Len(texto) > 200 then return ""
    if Left(texto, 1) = "/" or Instr(1, texto, ":") > 0 then return ""
    partes = texto.Split("/")
    if partes.Count() = 0 or partes.Count() > 6 then return ""
    limpas = []
    for each parte in partes
        if parte = "" or parte = "." or parte = ".." then return ""
        if Left(parte, 1) = "." then return ""
        for i = 1 to Len(parte)
            c = Mid(parte, i, 1)
            if Instr(1, "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789._-+=() ", c) = 0 then return ""
        end for
        limpas.Push(parte)
    end for
    return limpas.Join("/")
end function
function normalizarB64(bruto as dynamic) as string
    if not ehTexto(bruto) then return ""
    texto = bruto.Trim()
    if LCase(Left(texto, 5)) = "data:" then
        virgula = Instr(1, texto, ",")
        if virgula = 0 then return ""
        if Instr(1, LCase(Left(texto, virgula)), "base64") = 0 then return ""
        texto = Mid(texto, virgula + 1)
    end if
    texto = texto.Replace(Chr(13), "").Replace(Chr(10), "").Replace(Chr(9), "").Replace(" ", "").Trim()
    if Len(texto) = 0 or Len(texto) > 6291456 then return ""
    ' padding so no fim, no maximo 2
    corpo = texto
    while Right(corpo, 1) = "="
        corpo = Left(corpo, Len(corpo) - 1)
    end while
    if Len(texto) - Len(corpo) > 2 then return ""
    if Instr(1, corpo, "=") > 0 then return ""
    for i = 1 to Len(corpo)
        c = Mid(corpo, i, 1)
        if Instr(1, "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/", c) = 0 then return ""
    end for
    resto = Len(corpo) mod 4
    if resto = 1 then return ""
    if resto = 2 then corpo = corpo + "=="
    if resto = 3 then corpo = corpo + "="
    return corpo
end function
function validarApp(dados as dynamic) as boolean
    if not ehObjeto(dados) then return false
    if not ehLista(dados.telas) then return false
    if dados.telas.Count() = 0 or dados.telas.Count() > 64 then return false
    totalNos = 0
    for each tela in dados.telas
        if not ehObjeto(tela) then return false
        if tela.elementos <> invalid then
            if not ehLista(tela.elementos) then return false
            if tela.elementos.Count() > 300 then return false
            for each el in tela.elementos
                if not ehObjeto(el) then return false
                totalNos = totalNos + 1
                if el.itens <> invalid and ehLista(el.itens) then totalNos = totalNos + el.itens.Count()
                if totalNos > 2000 then return false
            end for
        end if
    end for
    if dados.assets <> invalid then
        if not ehObjeto(dados.assets) then return false
        totalAssets = 0
        totalBytes = 0
        for each caminho in dados.assets
            totalAssets = totalAssets + 1
            if totalAssets > 256 then return false
            info = dados.assets[caminho]
            if ehObjeto(info) then
                b = info.b64
                if b = invalid then b = info["base64"]
                if ehTexto(b) then totalBytes = totalBytes + Len(b)
            end if
            if totalBytes > 12582912 then return false
        end for
    end if
    return true
end function
function criarNo(tipoNo as string) as object
    permitidos = {Rectangle: true, Label: true, Poster: true, Button: true, MarkupGrid: true, MarkupList: true, ContentNode: true, Video: true, Timer: true, TextEditBox: true, MiniKeyboard: true, KeyboardDialog: true, FetchTask: true, Interpretador: true}
    if permitidos[tipoNo] <> true then
        print "[RokuOpenStore] ERRO tipo de no nao permitido: " + tipoNo
        return invalid
    end if
    if m.contagemNos = invalid then m.contagemNos = 0
    m.contagemNos = m.contagemNos + 1
    if m.contagemNos > 3000 then
        print "[RokuOpenStore] ERRO limite de nos excedido"
        return invalid
    end if
    no = invalid
    try
        no = CreateObject("roSGNode", tipoNo)
    catch erro
        print "[RokuOpenStore] ERRO CreateObject " + tipoNo + ": " + erro.message
        return invalid
    end try
    if no = invalid then print "[RokuOpenStore] ERRO no invalido: " + tipoNo
    return no
end function
sub anexar(pai as object, filho as object)
    if pai = invalid or filho = invalid then
        print "[RokuOpenStore] ERRO appendChild ignorado (no invalido)"
        return
    end if
    pai.AppendChild(filho)
end sub


sub idiomaMudou()
    novo = m.top.idioma
    if novo = "pt" or novo = "es" or novo = "en" then m.idioma = novo
    ' Se o app ja esta aberto, remonta a tela atual no novo idioma.
    if m.app <> invalid and m.pilha <> invalid and m.pilha.Count() > 0 then
        mostrarTela(m.pilha[m.pilha.Count() - 1])
    end if
end sub

sub iniciar()
    print "[RokuOpenStore] interpretador: iniciar"
    if m.top.idioma = "pt" or m.top.idioma = "es" or m.top.idioma = "en" then m.idioma = m.top.idioma
    m.app = m.top.appData
    if not validarApp(m.app) then
        print "[RokuOpenStore] ERRO: appData invalido ou fora dos limites"
        m.aviso.text = textoInterno("erroDados")
        return
    end if
    try
        print "[RokuOpenStore] app: " + valor(m.app.slug, "?")
        decodificarAssets()
        print "[RokuOpenStore] assets decodificados"
        tela = ""
        if ehTexto(m.app.telaInicial) then tela = m.app.telaInicial
        if tela = "" and m.app.telas.Count() > 0 and ehTexto(m.app.telas[0].id) then tela = m.app.telas[0].id
        if tela = "" then
            m.aviso.text = textoInterno("erroDados")
            return
        end if
        m.pilha = [tela]
        mostrarTela(tela)
    catch erro
        print "[RokuOpenStore] ERRO abrindo app: " + erro.message
        m.aviso.text = textoInterno("erroDados")
    end try
end sub

' ---------- assets base64 -> tmp:/ ----------
sub decodificarAssets()
    CreateDirectory("tmp:/rokuapp")
    slug = sanitizarSegmento(m.app.slug, "app")
    versao = sanitizarSegmento(m.app.versao, "semversao")
    ' Caminho unico por app+versao: nao mistura assets de versoes/apps.
    pasta = slug + "-" + versao
    m.baseTmp = "tmp:/rokuapp/" + pasta + "/"
    CreateDirectory("tmp:/rokuapp/" + pasta)
    if m.app.assets = invalid then return
    if not ehObjeto(m.app.assets) then return
    for each caminhoBruto in m.app.assets
        caminho = sanitizarCaminho(caminhoBruto)
        if caminho = "" then
            print "[RokuOpenStore] ERRO caminho de asset rejeitado: " + textoSimples(caminhoBruto)
        else
            info = m.app.assets[caminhoBruto]
            dadosBrutos = invalid
            if ehObjeto(info) then
                dadosBrutos = info.b64
                if dadosBrutos = invalid then dadosBrutos = info["base64"]
            end if
            dadosB64 = normalizarB64(dadosBrutos)
            if dadosB64 = "" then
                print "[RokuOpenStore] ERRO base64 invalido: " + caminho
            else
                destino = m.baseTmp + caminho
                criarPastas(destino)
                ba = CreateObject("roByteArray")
                if ba = invalid then
                    print "[RokuOpenStore] ERRO roByteArray invalido"
                else
                    ' FromBase64String retorna Void: statement + Count().
                    ba.FromBase64String(dadosB64)
                    if ba.Count() > 0 then
                        if not ba.WriteFile(destino) then print "[RokuOpenStore] ERRO gravando asset: " + destino
                    else
                        print "[RokuOpenStore] ERRO decodificando asset (0 bytes): " + caminho
                    end if
                end if
            end if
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

' ---------- i18n ----------
function textosInternos() as object
    return {
        en: {
            erroDados: "Error: invalid app data. Back returns to the store."
            erroTela: "Error: screen not found in the app file: {tela} (Back returns)"
            carregando: "Loading..."
            abrir: "Open"
            voltarFechaVideo: "Back closes the video and returns to the app."
            servidorNaoRespondeu: "The app server did not respond: {url}"
            clima: "Weather"
            vento: "wind"
            vezDo: "{jogador}'s turn"
            venceu: "{jogador} wins!"
            empate: "Draw!"
            reiniciar: "Restart"
            digiteConfirme: "Type and confirm:"
            continuar: "Continue"
            controlesJogo: "arrow keys move, OK action, Back exits"
            pontos: "Score"
            voltarSai: "Back exits"
            fimDeJogo: "Game over!"
            bateu: "Crashed!"
            bateuCano: "Hit the pipe!"
            chegouSaida: "Reached the exit!"
            explodiu: "It blew up on you!"
            invasores: "Invaders landed!"
            pegouTodas: "Got them all!"
            moedas: "Coins"
            atravessou: "You crossed!"
            atropelado: "Run over!"
            bateuParede: "Hit the wall!"
        }
        pt: {
            erroDados: "Erro: dados do app invalidos. Voltar retorna a loja."
            erroTela: "Erro: tela nao encontrada no arquivo do app: {tela} (Voltar retorna)"
            carregando: "Carregando..."
            abrir: "Abrir"
            voltarFechaVideo: "Voltar fecha o video e retorna ao app."
            servidorNaoRespondeu: "Servidor do app nao respondeu: {url}"
            clima: "Clima"
            vento: "vento"
            vezDo: "Vez do {jogador}"
            venceu: "{jogador} venceu!"
            empate: "Empate!"
            reiniciar: "Reiniciar"
            digiteConfirme: "Digite e confirme:"
            continuar: "Continuar"
            controlesJogo: "setas movem, OK acao, Voltar sai"
            pontos: "Pontos"
            voltarSai: "Voltar sai"
            fimDeJogo: "Fim de jogo!"
            bateu: "Bateu!"
            bateuCano: "Bateu no cano!"
            chegouSaida: "Chegou na saida!"
            explodiu: "Explodiu em voce!"
            invasores: "Invasores pousaram!"
            pegouTodas: "Pegou todas!"
            moedas: "Moedas"
            atravessou: "Atravessou!"
            atropelado: "Atropelado!"
            bateuParede: "Bateu na parede!"
        }
        es: {
            erroDados: "Error: datos de la app no válidos. Atrás vuelve a la tienda."
            erroTela: "Error: pantalla no encontrada en el archivo de la app: {tela} (Atrás vuelve)"
            carregando: "Cargando..."
            abrir: "Abrir"
            voltarFechaVideo: "Atrás cierra el video y vuelve a la app."
            servidorNaoRespondeu: "El servidor de la app no respondió: {url}"
            clima: "Clima"
            vento: "viento"
            vezDo: "Turno de {jogador}"
            venceu: "¡{jogador} ganó!"
            empate: "¡Empate!"
            reiniciar: "Reiniciar"
            digiteConfirme: "Escribe y confirma:"
            continuar: "Continuar"
            controlesJogo: "flechas mueven, OK acción, Atrás sale"
            pontos: "Puntos"
            voltarSai: "Atrás sale"
            fimDeJogo: "¡Fin del juego!"
            bateu: "¡Chocaste!"
            bateuCano: "¡Chocaste con el tubo!"
            chegouSaida: "¡Llegaste a la salida!"
            explodiu: "¡Explotó en ti!"
            invasores: "¡Los invasores aterrizaron!"
            pegouTodas: "¡Las agarraste todas!"
            moedas: "Monedas"
            atravessou: "¡Cruzaste!"
            atropelado: "¡Atropellado!"
            bateuParede: "¡Chocaste con la pared!"
        }
    }
end function

function textoInterno(chave as string) as string
    tabela = m.textos[m.idioma]
    if tabela <> invalid and tabela[chave] <> invalid then return tabela[chave]
    if m.textos.en[chave] <> invalid then return m.textos.en[chave]
    return chave
end function

function textoSimples(v as dynamic) as string
    if v = invalid then return ""
    tipoValor = Type(v)
    if tipoValor = "String" or tipoValor = "roString" then return v
    if tipoValor = "Boolean" or tipoValor = "roBoolean" then
        if v then return "true"
        return "false"
    end if
    if tipoValor = "roAssociativeArray" or tipoValor = "roArray" then return ""
    return Str(v).Trim()
end function

' Resolve texto exibido: string, {en,pt,es} ou "@chave" de
' idiomas.textos. Fallback: escolhido -> en -> pt -> es -> original.
function resolverTexto(v as dynamic) as string
    return resolverTextoNivel(v, 0)
end function

function resolverTextoNivel(v as dynamic, nivel as integer) as string
    if v = invalid then return ""
    if Type(v) = "roAssociativeArray" then
        for each lang in [m.idioma, "en", "pt", "es"]
            candidato = v[lang]
            if candidato <> invalid then
                texto = resolverTextoNivel(candidato, nivel + 1)
                if texto <> "" then return texto
            end if
        end for
        return ""
    end if
    if Type(v) = "roArray" then return ""
    texto = textoSimples(v)
    if nivel < 4 and Len(texto) > 1 and Left(texto, 1) = "@" then
        if m.app <> invalid and m.app.idiomas <> invalid and m.app.idiomas.textos <> invalid then
            entrada = m.app.idiomas.textos[Mid(texto, 2)]
            if entrada <> invalid then return resolverTextoNivel(entrada, nivel + 1)
        end if
    end if
    return substituir(texto)
end function

' resolverTexto com padrao (ja traduzido pelo chamador) se vier vazio.
function textoOu(v as dynamic, padrao as string) as string
    resolvido = resolverTexto(v)
    if resolvido = "" then return padrao
    return resolvido
end function

function substituir(texto as string) as string
    resultado = texto
    for each chave in m.variaveis
        resultado = resultado.Replace("{" + chave + "}", textoSimples(m.variaveis[chave]))
    end for
    resultado = resultado.Replace("{idioma}", m.idioma)
    resultado = resultado.Replace("{lang}", m.idioma)
    return resultado
end function

function resolverUri(uri as dynamic) as string
    if uri = invalid then return ""
    texto = resolverTexto(uri)
    if Left(texto, 6) = "asset:" then
        caminhoAsset = sanitizarCaminho(Mid(texto, 7))
        if caminhoAsset = "" then return ""
        return m.baseTmp + caminhoAsset
    end if
    return texto
end function

' ---------- montagem de tela ----------
function acharTela(idTela as string) as object
    if not ehLista(m.app.telas) then return invalid
    for each tela in m.app.telas
        if ehObjeto(tela) and tela.id = idTela then return tela
    end for
    return invalid
end function

sub mostrarTela(idTela as string)
    print "[RokuOpenStore] montando tela: " + idTela
    tela = acharTela(idTela)
    if tela = invalid then
        print "[RokuOpenStore] ERRO: tela nao encontrada: " + idTela
        m.aviso.text = textoInterno("erroTela").Replace("{tela}", idTela)
        return
    end if
    pararTimers()
    m.raiz.RemoveChildrenIndex(m.raiz.GetChildCount(), 0)
    m.focaveis = []
    m.porId = {}
    m.acoes = {}
    m.itensLista = {}
    fundo = criarNo("Rectangle")
    if fundo = invalid then return
    fundo.width = 1920
    fundo.height = 1080
    fundo.color = valor(tela.fundo, "#101028")
    anexar(m.raiz, fundo)
    if ehLista(tela.elementos) then
        for each el in tela.elementos
            if ehObjeto(el) then
                try
                    criarElemento(el)
                catch erro
                    print "[RokuOpenStore] ERRO elemento: " + erro.message
                end try
            end if
        end for
    end if
    foco = invalid
    if tela.foco <> invalid then foco = m.porId[tela.foco]
    if foco = invalid and m.focaveis.Count() > 0 then foco = m.focaveis[0]
    if foco <> invalid then foco.setFocus(true)
    print "[RokuOpenStore] tela pronta: " + idTela + " focaveis=" + Str(m.focaveis.Count()).Trim()
end sub

function valor(v as dynamic, padrao as string) as string
    if not ehTexto(v) or v = "" then return padrao
    return v
end function

function num(v as dynamic, padrao as float) as float
    tipoNum = Type(v)
    if tipoNum <> "Integer" and tipoNum <> "roInt" and tipoNum <> "Float" and tipoNum <> "roFloat" and tipoNum <> "Double" and tipoNum <> "roDouble" and tipoNum <> "LongInteger" then return padrao
    if v < -10000 or v > 10000 then return padrao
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
        no = criarNo("Label")
        if no = invalid then return
        no.id = valor(el.id, "")
        posicionar(no, el)
        no.width = num(el.w, 800)
        no.height = num(el.h, 60)
        no.text = resolverTexto(el.texto)
        no.font = "font:" + valor(el.fonte, "MediumSystemFont")
        no.color = valor(el.cor, "#FFFFFF")
        no.wrap = true
        if el.alinhamento <> invalid then no.horizAlign = el.alinhamento
        anexar(m.raiz, no)
        registrar(no, el, false)
    else if tipo = "rectangle" then
        no = criarNo("Rectangle")
        if no = invalid then return
        no.id = valor(el.id, "")
        posicionar(no, el)
        no.width = num(el.w, 200)
        no.height = num(el.h, 100)
        no.color = valor(el.cor, "#222244")
        anexar(m.raiz, no)
        registrar(no, el, false)
    else if tipo = "poster" then
        no = criarNo("Poster")
        if no = invalid then return
        no.id = valor(el.id, "")
        posicionar(no, el)
        no.width = num(el.w, 400)
        no.height = num(el.h, 300)
        no.loadDisplayMode = "scaleToFit"
        no.uri = resolverUri(el.uri)
        anexar(m.raiz, no)
        registrar(no, el, false)
    else if tipo = "button" then
        no = criarNo("Button")
        if no = invalid then return
        no.id = valor(el.id, "btn" + Str(m.focaveis.Count()))
        posicionar(no, el)
        no.minWidth = num(el.w, 320)
        no.text = textoOu(el.texto, textoInterno("abrir"))
        no.observeField("buttonSelected", "botaoApertado")
        anexar(m.raiz, no)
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
        no = criarNo("Label")
        if no = invalid then return
        no.id = valor(el.id, "fetchText")
        posicionar(no, el)
        no.width = num(el.w, 1200)
        no.height = num(el.h, 200)
        no.wrap = true
        no.font = "font:" + valor(el.fonte, "MediumSystemFont")
        no.color = valor(el.cor, "#FFFFFF")
        no.text = textoOu(el.texto, textoInterno("carregando"))
        anexar(m.raiz, no)
        registrar(no, el, false)
        buscarTexto(el, no)
    else if tipo = "video" then
        abrirVideo(el.uri, el.titulo)
    else if tipo = "tictactoe" then
        criarJogoVelha(el)
    else if tipo = "calculator" then
        criarCalculadora(el)
    else if tipo = "inputText" then
        criarInputText(el)
    else if tipo = "fetchXmlList" then
        criarLista(el, "list")
        buscarLista(el)
    else if tipo = "fetchJsonGrid" then
        criarLista(el, "grid")
        buscarLista(el)
    else if tipo = "slideshowUrl" then
        criarSlideshowUrl(el)
    else if tipo = "weather" then
        criarClima(el)
    else if tipo = "sudoku" or tipo = "tetris" or tipo = "flappy" or tipo = "bomber" or tipo = "shooter" or tipo = "platformer" or tipo = "crossy" or tipo = "snake" then
        criarJogo(el, tipo)
    end if
end sub

' ---------- listas ----------
sub criarLista(el as object, tipo as string)
    if tipo = "grid" then
        no = criarNo("MarkupGrid")
        no.numColumns = Int(num(el.colunas, 5))
        no.numRows = Int(num(el.linhas, 3))
        no.itemSize = [num(el.itemW, 280), num(el.itemH, 245)]
    else
        no = criarNo("MarkupList")
        no.numRows = Int(num(el.linhas, 8))
        no.itemSize = [num(el.itemW, 900), num(el.itemH, 90)]
    end if
    if no = invalid then return
    no.id = valor(el.id, "lista")
    posicionar(no, el)
    no.itemComponentName = "AppItem"
    no.itemSpacing = [16, 16]
    no.observeField("itemSelected", "itemEscolhido")
    anexar(m.raiz, no)
    registrar(no, el, true)
    if el.itens <> invalid then preencherLista(no, el.itens)
end sub

sub preencherLista(no as object, itens as object)
    if no = invalid or not ehLista(itens) then return
    if itens.Count() > 1000 then
        print "[RokuOpenStore] ERRO lista excede limite de itens"
        return
    end if
    raiz = criarNo("ContentNode")
    if raiz = invalid then return
    acoes = []
    for each item in itens
        if not ehObjeto(item) then item = {}
        filho = raiz.CreateChild("ContentNode")
        if filho = invalid then return
        filho.title = resolverTexto(item.titulo)
        filho.description = resolverTexto(item.descricao)
        if item.poster <> invalid then filho.hdPosterUrl = resolverUri(item.poster)
        if item.acao <> invalid then
            acoes.Push(item.acao)
        else if item.url <> invalid then
            acoes.Push({tipo: "openVideo", url: item.url, titulo: item.titulo})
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


function montarTemplate(modelo as dynamic, registro as object) as string
    resultado = resolverTexto(modelo)
    for each chave in registro
        valorCampo = registro[chave]
        if valorCampo <> invalid and Type(valorCampo) <> "roArray" then
            ' resolverTexto: string como esta, numero vira texto e
            ' objeto {en,pt,es} resolve no idioma escolhido.
            resultado = resultado.Replace("{" + chave + "}", resolverTexto(valorCampo))
        end if
    end for
    return resultado
end function

function urlDoRegistro(el as object, registro as object) as object
    if el.urlTemplate <> invalid then return montarTemplate(el.urlTemplate, registro)
    urlFinal = resolverTexto(campoProfundo(registro, valor(el.campoUrl, "url")))
    if urlFinal <> "" and el.urlPrefixo <> invalid and Left(urlFinal, 4) <> "http" then urlFinal = resolverTexto(el.urlPrefixo) + urlFinal
    return urlFinal
end function

function posterDoRegistro(el as object, registro as object) as object
    if el.posterTemplate <> invalid then return montarTemplate(el.posterTemplate, registro)
    posterFinal = resolverTexto(campoProfundo(registro, valor(el.campoPoster, "poster")))
    if posterFinal <> "" and el.posterPrefixo <> invalid and Left(posterFinal, 4) <> "http" then posterFinal = resolverTexto(el.posterPrefixo) + posterFinal
    return posterFinal
end function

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
        abrirVideo(acao.url, acao.titulo)
    else if tipo = "alert" then
        m.aviso.text = resolverTexto(acao.texto)
    else if tipo = "setText" then
        alvo = m.porId[acao.id]
        if alvo <> invalid then alvo.text = resolverTexto(acao.texto)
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
sub abrirVideo(urlBruta as dynamic, tituloBruto as dynamic)
    url = resolverTexto(urlBruta)
    if url = "" then return
    fecharVideo()
    conteudo = criarNo("ContentNode")
    if conteudo = invalid then return
    conteudo.url = resolverUri(url)
    conteudo.title = resolverTexto(tituloBruto)
    if Instr(1, LCase(url), ".m3u8") > 0 then
        conteudo.streamFormat = "hls"
    else if Instr(1, LCase(url), ".mp3") > 0 then
        conteudo.streamFormat = "mp3"
    else
        conteudo.streamFormat = "mp4"
    end if
    m.video = criarNo("Video")
    if m.video = invalid then return
    m.video.width = 1920
    m.video.height = 1080
    m.video.content = conteudo
    anexar(m.videoHost, m.video)
    m.videoHost.visible = true
    m.video.control = "play"
    m.video.setFocus(true)
    m.aviso.text = textoInterno("voltarFechaVideo")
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
    tarefa = criarNo("FetchTask")
    tarefa.url = resolverTexto(el.url)
    m.fetchPendente = {tarefa: tarefa, elemento: el, no: no, modo: "texto"}
    tarefa.observeField("resultado", "fetchChegou")
    tarefa.control = "RUN"
end sub

sub buscarLista(el as object)
    tarefa = criarNo("FetchTask")
    tarefa.url = resolverTexto(el.url)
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
        m.aviso.text = textoInterno("servidorNaoRespondeu").Replace("{url}", resolverTexto(el.url))
        return
    end if
    if pendente.modo = "texto" then
        dados = parseJsonSeguro(texto)
        resultado = texto
        if dados <> invalid and el.caminho <> invalid then
            resultado = resolverTexto(extrairCaminho(dados, el.caminho))
        end if
        modelo = textoOu(el.modelo, "{valor}")
        pendente.no.text = modelo.Replace("{valor}", resultado)
    else if pendente.modo = "fetchList" then
        dados = parseJsonSeguro(texto)
        lista = extrairCaminho(dados, valor(el.caminho, ""))
        itens = []
        if ehLista(lista) then
            for each registro in lista
                itens.Push({
                    titulo: resolverTexto(campoProfundo(registro, valor(el.campoTitulo, "title"))),
                    descricao: resolverTexto(campoProfundo(registro, valor(el.campoDescricao, "description"))),
                    poster: posterDoRegistro(el, registro),
                    url: urlDoRegistro(el, registro)
                })
            end for
        end if
        alvo = m.porId[el.id]
        if alvo <> invalid then preencherLista(alvo, itens)
    else if pendente.modo = "fetchJsonGrid" then
        dados = parseJsonSeguro(texto)
        lista = extrairCaminho(dados, valor(el.caminho, ""))
        itens = []
        if ehLista(lista) then
            for each registro in lista
                itens.Push({
                    titulo: resolverTexto(campoProfundo(registro, valor(el.campoTitulo, "title"))),
                    descricao: resolverTexto(campoProfundo(registro, valor(el.campoDescricao, "description"))),
                    poster: posterDoRegistro(el, registro),
                    url: urlDoRegistro(el, registro)
                })
            end for
        end if
        alvo = m.porId[el.id]
        if alvo <> invalid then preencherLista(alvo, itens)
    else if pendente.modo = "fetchXmlList" then
        itens = []
        xml = CreateObject("roXMLElement")
        if xml.Parse(texto) then coletarItensXml(xml, itens)
        alvo = m.porId[el.id]
        if alvo <> invalid then preencherLista(alvo, itens)
    else if pendente.modo = "slideshowUrl" then
        dados = parseJsonSeguro(texto)
        lista = extrairCaminho(dados, valor(el.caminho, ""))
        imagens = []
        if ehLista(lista) then
            for each registro in lista
                img = registro[valor(el.campoImagem, "url")]
                if img <> invalid then imagens.Push(img)
            end for
        end if
        if imagens.Count() > 0 then
            m.slideImagens = imagens
            m.slideIdx = 0
            m.slideNo.uri = imagens[0]
        end if
    else if pendente.modo = "weather" then
        dados = parseJsonSeguro(texto)
        if dados <> invalid and dados.current_weather <> invalid then
            cw = dados.current_weather
            pendente.no.text = textoOu(el.cidade, textoInterno("clima")) + ": " + Str(cw.temperature).Trim() + " C, " + textoInterno("vento") + " " + Str(cw.windspeed).Trim() + " km/h"
        end if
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

function extrairCaminho(dados as dynamic, caminho as dynamic) as object
    if dados = invalid then return invalid
    if not ehTexto(caminho) or caminho = "" then return dados
    atual = dados
    for each parte in caminho.Split(".")
        if atual = invalid then return invalid
        if Type(atual) = "roArray" then
            atual = atual[Val(parte)]
        else
            atual = atual[parte]
        end if
    end for
    return atual
end function

function campoProfundo(registro as object, campo as string) as object
    if campo = invalid or campo = "" then return invalid
    valorCampo = extrairCaminho(registro, campo)
    if Type(valorCampo) = "roArray" and valorCampo.Count() > 0 then return valorCampo[valorCampo.Count() - 1]
    return valorCampo
end function

' ---------- slideshow / relogio ----------
sub criarSlideshow(el as object)
    no = criarNo("Poster")
    no.id = valor(el.id, "slideshow")
    posicionar(no, el)
    no.width = num(el.w, 1600)
    no.height = num(el.h, 900)
    no.loadDisplayMode = "scaleToFit"
    anexar(m.raiz, no)
    registrar(no, el, false)
    m.slideNo = no
    m.slideImagens = el.imagens
    m.slideIdx = 0
    if m.slideImagens <> invalid and m.slideImagens.Count() > 0 then
        no.uri = resolverUri(m.slideImagens[0])
        timer = criarNo("Timer")
        timer.duration = num(el.intervalo, 5)
        timer.repeat = true
        timer.observeField("fire", "proximoSlide")
        timer.control = "start"
        m.timers.Push(timer)
        anexar(m.raiz, timer)
    end if
end sub

sub proximoSlide()
    if m.slideImagens = invalid or m.slideImagens.Count() = 0 then return
    m.slideIdx = (m.slideIdx + 1) mod m.slideImagens.Count()
    m.slideNo.uri = resolverUri(m.slideImagens[m.slideIdx])
end sub

sub criarRelogio(el as object)
    no = criarNo("Label")
    no.id = valor(el.id, "relogio")
    posicionar(no, el)
    no.width = num(el.w, 1200)
    no.height = num(el.h, 120)
    no.font = "font:" + valor(el.fonte, "LargeBoldSystemFont")
    no.color = valor(el.cor, "#FFFFFF")
    anexar(m.raiz, no)
    registrar(no, el, false)
    m.relogioNo = no
    atualizarRelogio()
    timer = criarNo("Timer")
    timer.duration = 1
    timer.repeat = true
    timer.observeField("fire", "atualizarRelogio")
    timer.control = "start"
    m.timers.Push(timer)
    anexar(m.raiz, timer)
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
    status = criarNo("Label")
    status.id = "velhaStatus"
    status.translation = [num(el.x, 660), num(el.y, 120)]
    status.width = 700
    status.font = "font:MediumBoldSystemFont"
    status.text = textoInterno("vezDo").Replace("{jogador}", "X")
    anexar(m.raiz, status)
    m.velhaStatus = status
    for i = 0 to 8
        coluna = i mod 3
        linha = Int(i / 3)
        botao = criarNo("Button")
        botao.id = "velha" + Str(i).Trim()
        botao.translation = [num(el.x, 660) + coluna * 210, num(el.y, 120) + 90 + linha * 160]
        botao.minWidth = 190
        botao.text = "."
        botao.observeField("buttonSelected", "velhaJogada")
        anexar(m.raiz, botao)
        m.focaveis.Push(botao)
    end for
    reiniciar = criarNo("Button")
    reiniciar.id = "velhaReiniciar"
    reiniciar.translation = [num(el.x, 660), num(el.y, 120) + 600]
    reiniciar.minWidth = 400
    reiniciar.text = textoInterno("reiniciar")
    reiniciar.observeField("buttonSelected", "velhaReiniciar")
    anexar(m.raiz, reiniciar)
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
        m.velhaStatus.text = textoInterno("venceu").Replace("{jogador}", vencedor)
    else if velhaCheia() then
        m.velhaFim = true
        m.velhaStatus.text = textoInterno("empate")
    else
        if m.velhaVez = "X" then m.velhaVez = "O" else m.velhaVez = "X"
        m.velhaStatus.text = textoInterno("vezDo").Replace("{jogador}", m.velhaVez)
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
    visor = criarNo("Label")
    visor.id = "calcVisor"
    visor.translation = [num(el.x, 660), num(el.y, 100)]
    visor.width = 700
    visor.font = "font:LargeBoldSystemFont"
    visor.text = "0"
    anexar(m.raiz, visor)
    m.calcVisor = visor
    teclas = ["7","8","9","/","4","5","6","*","1","2","3","-","0",".","=","+","C"]
    for i = 0 to teclas.Count() - 1
        coluna = i mod 4
        linha = Int(i / 4)
        botao = criarNo("Button")
        botao.id = "calc" + Str(i).Trim()
        botao.translation = [num(el.x, 660) + coluna * 180, num(el.y, 100) + 110 + linha * 110]
        botao.minWidth = 160
        botao.text = teclas[i]
        botao.observeField("buttonSelected", "calcTecla")
        anexar(m.raiz, botao)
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
    if m.jogo <> invalid and jogoTecla(key) then return true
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

' ---------- input de texto (servidor, usuario, busca) ----------
sub criarInputText(el as object)
    rotulo = criarNo("Label")
    rotulo.translation = [num(el.x, 120), num(el.y, 200)]
    rotulo.width = 1400
    rotulo.font = "font:MediumBoldSystemFont"
    rotulo.text = textoOu(el.texto, textoInterno("digiteConfirme"))
    anexar(m.raiz, rotulo)
    caixa = criarNo("TextEditBox")
    caixa.id = valor(el.id, "inputText")
    caixa.translation = [num(el.x, 120), num(el.y, 200) + 70]
    caixa.width = num(el.w, 900)
    caixa.hintText = textoOu(el.exemplo, "http://192.168.0.10:8096")
    if el.valorInicial <> invalid then caixa.text = resolverTexto(el.valorInicial)
    anexar(m.raiz, caixa)
    teclado = criarNo("MiniKeyboard")
    teclado.translation = [num(el.x, 120), num(el.y, 200) + 150]
    teclado.textEditBox = caixa
    anexar(m.raiz, teclado)
    botao = criarNo("Button")
    botao.id = "inputConfirmar"
    botao.translation = [num(el.x, 120) + 760, num(el.y, 200) + 150]
    botao.minWidth = 360
    botao.text = textoOu(el.botao, textoInterno("continuar"))
    botao.observeField("buttonSelected", "inputConfirmado")
    anexar(m.raiz, botao)
    m.focaveis.Push(teclado)
    m.focaveis.Push(botao)
    m.inputEl = el
    m.inputCaixa = caixa
    registrar(caixa, el, false)
end sub

sub inputConfirmado()
    if m.inputEl = invalid then return
    variavel = valor(m.inputEl.variavel, "entrada")
    textoDigitado = m.inputCaixa.text
    if textoDigitado = invalid then textoDigitado = ""
    m.variaveis[variavel] = textoDigitado.Trim()
    if m.inputEl.acaoApos <> invalid then executarAcao(m.inputEl.acaoApos)
end sub

' ---------- XML generico (MRSS/RSS) ----------
sub coletarItensXml(noXml as object, itens as object)
    nomeNo = LCase(noXml.GetName())
    if nomeNo = "item" or nomeNo = "entry" then
        tituloItem = ""
        urlItem = ""
        posterItem = invalid
        for each campo in noXml.GetChildElements()
            nomeCampo = LCase(campo.GetName())
            if nomeCampo = "title" then tituloItem = campo.GetText()
            if nomeCampo = "enclosure" then urlItem = campo.GetAttributes().url
            if Instr(1, nomeCampo, "content") > 0 and campo.GetAttributes().url <> invalid then urlItem = campo.GetAttributes().url
            if Instr(1, nomeCampo, "thumbnail") > 0 then posterItem = campo.GetAttributes().url
        end for
        if urlItem <> invalid and urlItem <> "" then itens.Push({titulo: tituloItem, descricao: "", poster: posterItem, url: urlItem})
        return
    end if
    for each filho in noXml.GetChildElements()
        coletarItensXml(filho, itens)
    end for
end sub

' ---------- clima (Open-Meteo, sem chave) ----------
sub criarClima(el as object)
    no = criarNo("Label")
    no.id = valor(el.id, "clima")
    posicionar(no, el)
    no.width = 1400
    no.height = 120
    no.font = "font:MediumBoldSystemFont"
    no.text = textoOu(el.cidade, textoInterno("clima")) + ": " + textoInterno("carregando")
    anexar(m.raiz, no)
    registrar(no, el, false)
    tarefa = criarNo("FetchTask")
    tarefa.url = "https://api.open-meteo.com/v1/forecast?latitude=" + Str(num(el.lat, -23.55)).Trim() + "&longitude=" + Str(num(el.lon, -46.63)).Trim() + "&current_weather=true"
    m.fetchPendente = {tarefa: tarefa, elemento: el, no: no, modo: "weather"}
    tarefa.observeField("resultado", "fetchChegou")
    tarefa.control = "RUN"
end sub

' ---------- jogos (recriacoes jogaveis dos legados) ----------
function retangulo(x as float, y as float, w as float, h as float, cor as string) as object
    no = criarNo("Rectangle")
    no.translation = [x, y]
    no.width = w
    no.height = h
    no.color = cor
    anexar(m.raiz, no)
    return no
end function

function rotuloJogo(texto as string, x as float, y as float) as object
    no = criarNo("Label")
    no.translation = [x, y]
    no.width = 1500
    no.font = "font:MediumBoldSystemFont"
    no.text = texto
    anexar(m.raiz, no)
    return no
end function

sub criarJogo(el as object, tipoJogo as string)
    m.jogo = {tipo: tipoJogo, pontos: 0, fim: false}
    m.jogoStatus = rotuloJogo(textoOu(el.titulo, tipoJogo) + " - " + textoInterno("controlesJogo"), 80, 40)
    if tipoJogo = "sudoku" then jogoSudoku()
    if tipoJogo = "tetris" then jogoTetris()
    if tipoJogo = "flappy" then jogoFlappy()
    if tipoJogo = "bomber" then jogoBomber()
    if tipoJogo = "shooter" then jogoShooter()
    if tipoJogo = "platformer" then jogoPlatformer()
    if tipoJogo = "crossy" then jogoCrossy()
    if tipoJogo = "snake" then jogoSnake()
    if tipoJogo <> "sudoku" then
        timer = criarNo("Timer")
        timer.duration = 0.12
        timer.repeat = true
        timer.observeField("fire", "jogoTick")
        timer.control = "start"
        m.timers.Push(timer)
        anexar(m.raiz, timer)
    end if
    focoJogo = retangulo(0, 0, 4, 4, "#101028")
    focoJogo.id = "focoJogo"
    m.focaveis.Push(focoJogo)
end sub

sub jogoFim(texto as string)
    m.jogo.fim = true
    m.jogoStatus.text = texto + " " + textoInterno("pontos") + ": " + Str(m.jogo.pontos).Trim() + " (" + textoInterno("voltarSai") + ")"
end sub

function jogoTecla(key as string) as boolean
    if m.jogo = invalid or m.jogo.fim then return false
    t = m.jogo.tipo
    if t = "sudoku" then return sudokuTecla(key)
    if t = "tetris" then return tetrisTecla(key)
    if t = "flappy" and key = "OK" then
        m.jogo.velY = -14
        return true
    end if
    if t = "bomber" then return bomberTecla(key)
    if t = "shooter" then return shooterTecla(key)
    if t = "platformer" then return platformerTecla(key)
    if t = "crossy" then return crossyTecla(key)
    if t = "snake" then return snakeTecla(key)
    return false
end function

sub jogoTick()
    if m.jogo = invalid or m.jogo.fim then return
    t = m.jogo.tipo
    if t = "tetris" then tetrisTick()
    if t = "flappy" then flappyTick()
    if t = "bomber" then bomberTick()
    if t = "shooter" then shooterTick()
    if t = "platformer" then platformerTick()
    if t = "crossy" then crossyTick()
    if t = "snake" then snakeTick()
end sub

' Sudoku: grade 9x9, cursor com setas, OK cicla numero
sub jogoSudoku()
    m.jogo.grade = [5,3,0,0,7,0,0,0,0, 6,0,0,1,9,5,0,0,0, 0,9,8,0,0,0,0,6,0, 8,0,0,0,6,0,0,0,3, 4,0,0,8,0,3,0,0,1, 7,0,0,0,2,0,0,0,6, 0,6,0,0,0,0,2,8,0, 0,0,0,4,1,9,0,0,5, 0,0,0,0,8,0,0,7,9]
    m.jogo.fixo = []
    for each v in m.jogo.grade
        m.jogo.fixo.Push(v <> 0)
    end for
    m.jogo.cx = 0
    m.jogo.cy = 0
    m.jogo.celulas = []
    for i = 0 to 80
        coluna = i mod 9
        linha = Int(i / 9)
        caixa = retangulo(560 + coluna * 88, 140 + linha * 88, 82, 82, "#222244")
        texto = rotuloJogo("", 585 + coluna * 88, 155 + linha * 88)
        m.jogo.celulas.Push({caixa: caixa, texto: texto})
    end for
    sudokuDesenhar()
end sub

sub sudokuDesenhar()
    for i = 0 to 80
        celula = m.jogo.celulas[i]
        v = m.jogo.grade[i]
        if v = 0 then celula.texto.text = "" else celula.texto.text = Str(v).Trim()
        if (i mod 9) = m.jogo.cx and Int(i / 9) = m.jogo.cy then
            celula.caixa.color = "#7B2FF7"
        else if m.jogo.fixo[i] then
            celula.caixa.color = "#333355"
        else
            celula.caixa.color = "#222244"
        end if
    end for
end sub

function sudokuTecla(key as string) as boolean
    if key = "left" and m.jogo.cx > 0 then m.jogo.cx = m.jogo.cx - 1
    if key = "right" and m.jogo.cx < 8 then m.jogo.cx = m.jogo.cx + 1
    if key = "up" and m.jogo.cy > 0 then m.jogo.cy = m.jogo.cy - 1
    if key = "down" and m.jogo.cy < 8 then m.jogo.cy = m.jogo.cy + 1
    if key = "OK" then
        idx = m.jogo.cy * 9 + m.jogo.cx
        if not m.jogo.fixo[idx] then m.jogo.grade[idx] = (m.jogo.grade[idx] + 1) mod 10
    end if
    sudokuDesenhar()
    return true
end function

' Tetris simplificado 10x18
sub jogoTetris()
    m.jogo.campo = []
    for i = 0 to 179
        m.jogo.campo.Push(0)
    end for
    m.jogo.celulas = []
    for i = 0 to 179
        m.jogo.celulas.Push(retangulo(660 + (i mod 10) * 44, 120 + Int(i / 10) * 44, 40, 40, "#181830"))
    end for
    m.jogo.pecaX = 4
    m.jogo.pecaY = 0
    m.jogo.forma = [[0,0],[1,0],[0,1],[1,1]]
    m.jogo.tique = 0
    tetrisDesenhar()
end sub

sub tetrisNovaPeca()
    formas = [[[0,0],[1,0],[2,0],[3,0]], [[0,0],[1,0],[0,1],[1,1]], [[0,0],[1,0],[2,0],[1,1]], [[0,0],[0,1],[1,1],[2,1]], [[1,0],[2,0],[0,1],[1,1]]]
    m.jogo.forma = formas[Rnd(5) - 1]
    m.jogo.pecaX = 4
    m.jogo.pecaY = 0
    if tetrisColide(0, 0) then jogoFim(textoInterno("fimDeJogo"))
end sub

function tetrisColide(dx as integer, dy as integer) as boolean
    for each bloco in m.jogo.forma
        x = m.jogo.pecaX + bloco[0] + dx
        y = m.jogo.pecaY + bloco[1] + dy
        if x < 0 or x > 9 or y > 17 then return true
        if y >= 0 and m.jogo.campo[y * 10 + x] = 1 then return true
    end for
    return false
end function

sub tetrisDesenhar()
    for i = 0 to 179
        if m.jogo.campo[i] = 1 then m.jogo.celulas[i].color = "#00C2FF" else m.jogo.celulas[i].color = "#181830"
    end for
    for each bloco in m.jogo.forma
        x = m.jogo.pecaX + bloco[0]
        y = m.jogo.pecaY + bloco[1]
        if y >= 0 and y < 18 then m.jogo.celulas[y * 10 + x].color = "#FFD166"
    end for
end sub

function tetrisTecla(key as string) as boolean
    if key = "left" and not tetrisColide(-1, 0) then m.jogo.pecaX = m.jogo.pecaX - 1
    if key = "right" and not tetrisColide(1, 0) then m.jogo.pecaX = m.jogo.pecaX + 1
    if key = "down" and not tetrisColide(0, 1) then m.jogo.pecaY = m.jogo.pecaY + 1
    if key = "OK" then
        nova = []
        for each bloco in m.jogo.forma
            nova.Push([-bloco[1], bloco[0]])
        end for
        antiga = m.jogo.forma
        m.jogo.forma = nova
        if tetrisColide(0, 0) then m.jogo.forma = antiga
    end if
    tetrisDesenhar()
    return true
end function

sub tetrisTick()
    m.jogo.tique = m.jogo.tique + 1
    if m.jogo.tique < 4 then return
    m.jogo.tique = 0
    if tetrisColide(0, 1) then
        for each bloco in m.jogo.forma
            x = m.jogo.pecaX + bloco[0]
            y = m.jogo.pecaY + bloco[1]
            if y >= 0 then m.jogo.campo[y * 10 + x] = 1
        end for
        tetrisLimparLinhas()
        tetrisNovaPeca()
    else
        m.jogo.pecaY = m.jogo.pecaY + 1
    end if
    tetrisDesenhar()
end sub

sub tetrisLimparLinhas()
    y = 17
    while y >= 0
        cheia = true
        for x = 0 to 9
            if m.jogo.campo[y * 10 + x] = 0 then cheia = false
        end for
        if cheia then
            m.jogo.pontos = m.jogo.pontos + 100
            m.jogoStatus.text = "Tetris - " + textoInterno("pontos") + ": " + Str(m.jogo.pontos).Trim()
            yy = y
            while yy > 0
                for x = 0 to 9
                    m.jogo.campo[yy * 10 + x] = m.jogo.campo[(yy - 1) * 10 + x]
                end for
                yy = yy - 1
            end while
        else
            y = y - 1
        end if
    end while
end sub

' Flappy: OK bate asa
sub jogoFlappy()
    m.jogo.passaro = retangulo(400, 500, 64, 48, "#FFD166")
    m.jogo.y = 500.0
    m.jogo.velY = 0.0
    m.jogo.canos = []
    for i = 0 to 2
        topo = retangulo(1200 + i * 550, 0, 110, 350, "#2ECC71")
        baixo = retangulo(1200 + i * 550, 650, 110, 430, "#2ECC71")
        m.jogo.canos.Push({x: 1200 + i * 550, vao: 350, topo: topo, baixo: baixo})
    end for
end sub

sub flappyTick()
    m.jogo.velY = m.jogo.velY + 1.6
    m.jogo.y = m.jogo.y + m.jogo.velY
    if m.jogo.y < 0 or m.jogo.y > 1000 then
        jogoFim(textoInterno("bateu"))
        return
    end if
    m.jogo.passaro.translation = [400, m.jogo.y]
    for each cano in m.jogo.canos
        cano.x = cano.x - 14
        if cano.x < -120 then
            cano.x = 1920
            cano.vao = 180 + Rnd(420)
            m.jogo.pontos = m.jogo.pontos + 1
            m.jogoStatus.text = "Flappy - " + textoInterno("pontos") + ": " + Str(m.jogo.pontos).Trim()
        end if
        cano.topo.translation = [cano.x, 0]
        cano.topo.height = cano.vao
        cano.baixo.translation = [cano.x, cano.vao + 300]
        cano.baixo.height = 1080 - cano.vao - 300
        if cano.x < 464 and cano.x + 110 > 400 and (m.jogo.y < cano.vao or m.jogo.y + 48 > cano.vao + 300) then jogoFim(textoInterno("bateuCano"))
    end for
end sub

' Bomber: grade, OK solta bomba
sub jogoBomber()
    m.jogo.cx = 1
    m.jogo.cy = 1
    m.jogo.bomba = invalid
    m.jogo.blocos = {}
    for x = 0 to 12
        for y = 0 to 8
            if x = 0 or y = 0 or x = 12 or y = 8 or (x mod 2 = 0 and y mod 2 = 0) then
                retangulo(420 + x * 84, 150 + y * 84, 80, 80, "#444466")
                m.jogo.blocos[Str(x).Trim() + "," + Str(y).Trim()] = true
            end if
        end for
    end for
    m.jogo.heroi = retangulo(420 + 84, 150 + 84, 70, 70, "#FF6B6B")
    m.jogo.alvo = retangulo(420 + 11 * 84, 150 + 7 * 84, 70, 70, "#FFD166")
end sub

function bomberTecla(key as string) as boolean
    nx = m.jogo.cx
    ny = m.jogo.cy
    if key = "left" then nx = nx - 1
    if key = "right" then nx = nx + 1
    if key = "up" then ny = ny - 1
    if key = "down" then ny = ny + 1
    if key = "OK" and m.jogo.bomba = invalid then
        m.jogo.bomba = {x: m.jogo.cx, y: m.jogo.cy, tempo: 14, no: retangulo(420 + m.jogo.cx * 84 + 15, 150 + m.jogo.cy * 84 + 15, 50, 50, "#111111")}
        return true
    end if
    if m.jogo.blocos[Str(nx).Trim() + "," + Str(ny).Trim()] = invalid then
        m.jogo.cx = nx
        m.jogo.cy = ny
        m.jogo.heroi.translation = [420 + nx * 84, 150 + ny * 84]
        if nx = 11 and ny = 7 then jogoFim(textoInterno("chegouSaida"))
    end if
    return true
end function

sub bomberTick()
    if m.jogo.bomba = invalid then return
    m.jogo.bomba.tempo = m.jogo.bomba.tempo - 1
    if m.jogo.bomba.tempo <= 0 then
        if Abs(m.jogo.cx - m.jogo.bomba.x) + Abs(m.jogo.cy - m.jogo.bomba.y) <= 1 then jogoFim(textoInterno("explodiu"))
        m.raiz.RemoveChild(m.jogo.bomba.no)
        m.jogo.bomba = invalid
        m.jogo.pontos = m.jogo.pontos + 10
    end if
end sub

' Shooter: setas movem, OK atira
sub jogoShooter()
    m.jogo.x = 900.0
    m.jogo.nave = retangulo(900, 920, 90, 60, "#00C2FF")
    m.jogo.inimigos = []
    m.jogo.tiros = []
    m.jogo.tique = 0
end sub

function shooterTecla(key as string) as boolean
    if key = "left" and m.jogo.x > 60 then m.jogo.x = m.jogo.x - 60
    if key = "right" and m.jogo.x < 1770 then m.jogo.x = m.jogo.x + 60
    if key = "OK" then m.jogo.tiros.Push({x: m.jogo.x + 40, y: 900.0, no: retangulo(m.jogo.x + 40, 900, 10, 34, "#FFD166")})
    m.jogo.nave.translation = [m.jogo.x, 920]
    return true
end function

sub shooterTick()
    m.jogo.tique = m.jogo.tique + 1
    if m.jogo.tique mod 10 = 0 then
        ex = 100 + Rnd(1700)
        m.jogo.inimigos.Push({x: ex, y: 80.0, no: retangulo(ex, 80, 70, 50, "#FF6B6B")})
    end if
    for each inimigo in m.jogo.inimigos
        inimigo.y = inimigo.y + 9
        inimigo.no.translation = [inimigo.x, inimigo.y]
        if inimigo.y > 900 then jogoFim(textoInterno("invasores"))
    end for
    for each tiro in m.jogo.tiros
        tiro.y = tiro.y - 34
        tiro.no.translation = [tiro.x, tiro.y]
        for each inimigo in m.jogo.inimigos
            if tiro.x > inimigo.x and tiro.x < inimigo.x + 70 and tiro.y < inimigo.y + 50 and tiro.y > inimigo.y - 40 then
                inimigo.y = 2000
                inimigo.no.visible = false
                tiro.y = -100
                m.jogo.pontos = m.jogo.pontos + 50
                m.jogoStatus.text = "Shooter - " + textoInterno("pontos") + ": " + Str(m.jogo.pontos).Trim()
            end if
        end for
    end for
end sub

' Platformer: setas andam, OK pula, pegue as moedas
sub jogoPlatformer()
    retangulo(0, 980, 1920, 100, "#2ECC71")
    retangulo(300, 780, 420, 36, "#8B5E3C")
    retangulo(900, 600, 420, 36, "#8B5E3C")
    retangulo(1400, 420, 420, 36, "#8B5E3C")
    m.jogo.moedas = []
    for each mx in [480, 1080, 1580]
        m.jogo.moedas.Push({x: mx, y: 700, no: retangulo(mx, 700, 36, 36, "#FFD166")})
    end for
    m.jogo.moedas[1].y = 520
    m.jogo.moedas[1].no.translation = [1080, 520]
    m.jogo.moedas[2].y = 340
    m.jogo.moedas[2].no.translation = [1580, 340]
    m.jogo.x = 120.0
    m.jogo.y = 900.0
    m.jogo.velY = 0.0
    m.jogo.heroi = retangulo(120, 900, 56, 80, "#FF6B6B")
end sub

function platformerTecla(key as string) as boolean
    if key = "left" and m.jogo.x > 20 then m.jogo.x = m.jogo.x - 44
    if key = "right" and m.jogo.x < 1840 then m.jogo.x = m.jogo.x + 44
    if key = "OK" and m.jogo.velY = 0 then m.jogo.velY = -30
    return true
end function

sub platformerTick()
    m.jogo.velY = m.jogo.velY + 3
    m.jogo.y = m.jogo.y + m.jogo.velY
    chao = 900.0
    if m.jogo.x > 300 and m.jogo.x < 720 then chao = 700.0
    if m.jogo.x > 900 and m.jogo.x < 1320 then chao = 520.0
    if m.jogo.x > 1400 and m.jogo.x < 1820 then chao = 340.0
    if m.jogo.y >= chao then
        m.jogo.y = chao
        m.jogo.velY = 0
    end if
    m.jogo.heroi.translation = [m.jogo.x, m.jogo.y]
    for each moeda in m.jogo.moedas
        if moeda.no.visible and Abs(m.jogo.x - moeda.x) < 60 and Abs(m.jogo.y - moeda.y) < 90 then
            moeda.no.visible = false
            m.jogo.pontos = m.jogo.pontos + 100
            m.jogoStatus.text = textoInterno("moedas") + "! " + textoInterno("pontos") + ": " + Str(m.jogo.pontos).Trim()
            if m.jogo.pontos >= 300 then jogoFim(textoInterno("pegouTodas"))
        end if
    end for
end sub

' Crossy: atravesse as pistas
sub jogoCrossy()
    m.jogo.cx = 6
    m.jogo.cy = 8
    m.jogo.carros = []
    for pista = 1 to 7
        retangulo(0, 140 + pista * 100, 1920, 92, "#333344")
        for c = 0 to 2
            carroX = (c * 650 + pista * 170) mod 1920
            m.jogo.carros.Push({x: carroX, pista: pista, vel: 10 + pista * 3, no: retangulo(carroX, 150 + pista * 100, 150, 70, "#FF6B6B")})
        end for
    end for
    m.jogo.heroi = retangulo(420 + 6 * 90, 140 + 8 * 100, 64, 64, "#FFD166")
end sub

function crossyTecla(key as string) as boolean
    if key = "up" and m.jogo.cy > 0 then m.jogo.cy = m.jogo.cy - 1
    if key = "down" and m.jogo.cy < 8 then m.jogo.cy = m.jogo.cy + 1
    if key = "left" and m.jogo.cx > 0 then m.jogo.cx = m.jogo.cx - 1
    if key = "right" and m.jogo.cx < 12 then m.jogo.cx = m.jogo.cx + 1
    m.jogo.heroi.translation = [420 + m.jogo.cx * 90, 140 + m.jogo.cy * 100]
    if m.jogo.cy = 0 then jogoFim(textoInterno("atravessou"))
    return true
end function

sub crossyTick()
    for each carro in m.jogo.carros
        carro.x = carro.x + carro.vel
        if carro.x > 1950 then carro.x = -180
        carro.no.translation = [carro.x, 150 + carro.pista * 100]
        heroiX = 420 + m.jogo.cx * 90
        if carro.pista = m.jogo.cy and heroiX > carro.x - 60 and heroiX < carro.x + 150 then jogoFim(textoInterno("atropelado"))
    end for
end sub

sub criarSlideshowUrl(el as object)
    criarSlideshow({id: valor(el.id, "slideshowUrl"), x: num(el.x, 160), y: num(el.y, 90), w: num(el.w, 1600), h: num(el.h, 900), intervalo: num(el.intervalo, 6), imagens: [""]})
    tarefa = criarNo("FetchTask")
    tarefa.url = resolverTexto(el.url)
    m.fetchPendente = {tarefa: tarefa, elemento: el, modo: "slideshowUrl"}
    tarefa.observeField("resultado", "fetchChegou")
    tarefa.control = "RUN"
end sub

' Snake
sub jogoSnake()
    m.jogo.corpo = [[8,6],[7,6],[6,6]]
    m.jogo.dx = 1
    m.jogo.dy = 0
    m.jogo.comida = [14,6]
    m.jogo.nos = []
    m.jogo.comidaNo = retangulo(460 + 14 * 52, 160 + 6 * 52, 46, 46, "#FF6B6B")
    snakeDesenhar()
end sub
sub snakeDesenhar()
    for each no in m.jogo.nos
        m.raiz.RemoveChild(no)
    end for
    m.jogo.nos = []
    for each parte in m.jogo.corpo
        m.jogo.nos.Push(retangulo(460 + parte[0] * 52, 160 + parte[1] * 52, 46, 46, "#2ECC71"))
    end for
end sub
function snakeTecla(key as string) as boolean
    if key = "left" and m.jogo.dx = 0 then m.jogo.dx = -1 : m.jogo.dy = 0
    if key = "right" and m.jogo.dx = 0 then m.jogo.dx = 1 : m.jogo.dy = 0
    if key = "up" and m.jogo.dy = 0 then m.jogo.dy = -1 : m.jogo.dx = 0
    if key = "down" and m.jogo.dy = 0 then m.jogo.dy = 1 : m.jogo.dx = 0
    return true
end function
sub snakeTick()
    cabeca = [m.jogo.corpo[0][0] + m.jogo.dx, m.jogo.corpo[0][1] + m.jogo.dy]
    if cabeca[0] < 0 or cabeca[0] > 19 or cabeca[1] < 0 or cabeca[1] > 13 then
        jogoFim(textoInterno("bateuParede"))
        return
    end if
    m.jogo.corpo.Unshift(cabeca)
    if cabeca[0] = m.jogo.comida[0] and cabeca[1] = m.jogo.comida[1] then
        m.jogo.pontos = m.jogo.pontos + 10
        m.jogoStatus.text = "Snake - " + textoInterno("pontos") + ": " + Str(m.jogo.pontos).Trim()
        m.jogo.comida = [Rnd(20) - 1, Rnd(14) - 1]
        m.jogo.comidaNo.translation = [460 + m.jogo.comida[0] * 52, 160 + m.jogo.comida[1] * 52]
    else
        m.jogo.corpo.Pop()
    end if
    snakeDesenhar()
end sub
