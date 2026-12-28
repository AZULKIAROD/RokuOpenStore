sub init()
    m.grade = m.top.findNode("grade")
    m.categorias = m.top.findNode("categorias")
    m.status = m.top.findNode("status")
    m.detalhe = m.top.findNode("detalhe")
    m.appHost = m.top.findNode("appHost")
    m.apps = []
    m.filtrados = []
    m.atual = invalid
    m.config = lerJson("pkg:/data/config.json")
    if m.config = invalid then m.config = {catalogo_url: "", base_url: ""}
    m.grade.observeField("itemSelected", "abrirDetalhe")
    m.categorias.observeField("itemSelected", "mudarCategoria")
    m.categorias.observeField("itemFocused", "categoriaFocada")
    m.top.findNode("btnBusca").observeField("buttonSelected", "abrirBusca")
    m.top.findNode("btnAbrir").observeField("buttonSelected", "abrirApp")
    m.top.findNode("btnVoltar").observeField("buttonSelected", "fecharDetalhe")
    carregarEmbutido()
    buscarServidor()
    m.categorias.setFocus(true)
end sub

function valorTexto(v as dynamic) as string
    if v = invalid then return ""
    return v
end function

function lerJson(caminho as string) as object
    print "[RokuOpenStore] lendo json: " + caminho
    texto = ReadAsciiFile(caminho)
    if texto = "" then return invalid
    return ParseJson(texto)
end function

sub carregarEmbutido()
    dados = lerJson("pkg:/data/catalogo.json")
    if dados <> invalid and dados.apps <> invalid then
        m.apps = dados.apps
        montarCategorias()
        filtrar("Destaques")
        m.status.text = Str(m.apps.Count()) + " apps (catálogo embutido) - buscando servidor..."
    end if
end sub

sub buscarServidor()
    if m.config.catalogo_url = invalid or m.config.catalogo_url = "" then return
    m.fetch = CreateObject("roSGNode", "FetchTask")
    m.fetch.url = m.config.catalogo_url
    m.fetch.observeField("resultado", "recebeuServidor")
    m.fetch.control = "RUN"
end sub

sub recebeuServidor()
    texto = m.fetch.resultado
    if texto = invalid or texto = "" then
        m.status.text = Str(m.apps.Count()) + " apps (servidor indisponível, usando embutido)"
        return
    end if
    dados = ParseJson(texto)
    if dados <> invalid and dados.apps <> invalid and dados.apps.Count() > 0 then
        ' Poster/prints: sempre os embutidos no zip (pkg:/). Os remotos do
        ' GitHub ainda nao foram subidos e dariam 404 (logo nao aparecia).
        embutidos = {}
        for each app in m.apps
            embutidos[app.slug] = app
        end for
        for each app in dados.apps
            local = embutidos[app.slug]
            if local <> invalid then
                if local.poster <> invalid and local.poster <> "" then app.poster = local.poster
                if local.prints <> invalid and local.prints.Count() > 0 then app.prints = local.prints
            end if
        end for
        m.apps = dados.apps
        montarCategorias()
        filtrar("Destaques")
        m.status.text = Str(m.apps.Count()) + " apps (catálogo do servidor/GitHub)"
    end if
end sub

sub montarCategorias()
    nomes = ["Destaques", "Todos"]
    vistos = {}
    for each app in m.apps
        if app.categoria <> invalid and vistos[app.categoria] = invalid then
            vistos[app.categoria] = true
            nomes.Push(app.categoria)
        end if
    end for
    raiz = CreateObject("roSGNode", "ContentNode")
    for each nome in nomes
        item = raiz.CreateChild("ContentNode")
        item.title = nome
    end for
    m.categorias.content = raiz
    m.nomesCategorias = nomes
end sub

sub categoriaFocada()
    ' Troca de secao automatica ao descer/subir no menu, sem OK.
    idx = m.categorias.itemFocused
    if idx >= 0 and m.nomesCategorias <> invalid and idx < m.nomesCategorias.Count() then filtrar(m.nomesCategorias[idx])
end sub

sub mudarCategoria()
    idx = m.categorias.itemSelected
    if idx >= 0 and idx < m.nomesCategorias.Count() then filtrar(m.nomesCategorias[idx])
end sub

sub filtrar(categoria as string)
    m.filtrados = []
    for each app in m.apps
        mostrar = false
        if categoria = "Todos" then mostrar = true
        if categoria = "Destaques" and app.destaque = true then mostrar = true
        if app.categoria = categoria then mostrar = true
        if mostrar then m.filtrados.Push(app)
    end for
    if m.filtrados.Count() = 0 then m.filtrados = m.apps
    preencherGrade()
end sub

sub preencherGrade()
    raiz = CreateObject("roSGNode", "ContentNode")
    for each app in m.filtrados
        item = raiz.CreateChild("ContentNode")
        item.title = app.nome
        item.description = app.desenvolvedor
        if app.poster <> invalid then item.hdPosterUrl = resolver(app.poster)
    end for
    m.grade.content = raiz
end sub

function resolver(url as string) as string
    ' URL remota de imagem do repo -> copia embutida no zip
    posicao = Instr(1, url, "/images/")
    if posicao > 0 then return "pkg:" + Mid(url, posicao)
    if Left(url, 4) = "http" or Left(url, 4) = "pkg:" then return url
    if m.config.base_url <> invalid then return m.config.base_url + url
    return url
end function

sub abrirBusca()
    m.dialogo = CreateObject("roSGNode", "KeyboardDialog")
    m.dialogo.title = "Buscar no servidor"
    m.dialogo.message = ["Digite o nome do app, jogo ou desenvolvedor"]
    m.dialogo.buttons = ["Buscar", "Cancelar"]
    m.dialogo.observeField("buttonSelected", "fezBusca")
    m.top.dialog = m.dialogo
end sub

sub fezBusca()
    if m.dialogo.buttonSelected = 0 then
        termo = LCase(m.dialogo.text)
        m.filtrados = []
        for each app in m.apps
            texto = LCase(app.nome + " " + app.desenvolvedor + " " + app.categoria + " " + app.descricao)
            if Instr(1, texto, termo) > 0 then m.filtrados.Push(app)
        end for
        preencherGrade()
        m.status.text = "Busca: " + termo + " - " + Str(m.filtrados.Count()) + " resultado(s)"
    end if
    m.top.dialog = invalid
    m.grade.setFocus(true)
end sub

sub abrirDetalhe()
    idx = m.grade.itemSelected
    if idx < 0 or idx >= m.filtrados.Count() then return
    m.atual = m.filtrados[idx]
    m.top.findNode("dNome").text = m.atual.nome
    prints = m.atual.prints
    if prints <> invalid and prints.Count() > 0 then m.top.findNode("dPrint0").uri = resolver(prints[0])
    if prints <> invalid and prints.Count() > 1 then m.top.findNode("dPrint1").uri = resolver(prints[1])
    m.top.findNode("dDesc").text = m.atual.descricao
    meta = "Desenvolvedor: " + m.atual.desenvolvedor + Chr(10)
    meta = meta + "Créditos: " + m.atual.creditos + Chr(10)
    meta = meta + "Versão: " + m.atual.versao + "   Licença: " + m.atual.licenca + Chr(10)
    meta = meta + "Categoria: " + m.atual.categoria + "   Status: " + m.atual.status
    if m.atual.nota <> invalid and m.atual.nota <> "" then meta = meta + Chr(10) + m.atual.nota
    m.top.findNode("dMeta").text = meta
    m.top.findNode("dStatus").text = ""
    m.detalhe.visible = true
    m.top.findNode("btnAbrir").setFocus(true)
end sub

sub fecharDetalhe()
    m.detalhe.visible = false
    m.grade.setFocus(true)
end sub

sub abrirApp()
    print "[RokuOpenStore] clique Abrir"
    if m.atual = invalid then return
    print "[RokuOpenStore] abrindo: " + m.atual.slug + " formato=" + valorTexto(m.atual.formato)
    if m.atual.formato <> "rokuapp" then
        m.top.findNode("dStatus").text = "Este app ainda nao foi convertido para o formato .rokuapp.json (interpretado pela loja, sem package). O codigo original esta no GitHub em apps-codigo/ aguardando conversao."
        return
    end if
    url = ""
    if m.atual.codigo_url <> invalid then url = m.atual.codigo_url
    if url = "" and m.config.base_url <> invalid then url = m.config.base_url + "apps-codigo/" + m.atual.slug + ".rokuapp.json"
    m.top.findNode("dStatus").text = "Abrindo " + m.atual.nome + "..."
    embutido = lerJson("pkg:/data/apps/" + m.atual.slug + ".rokuapp.json")
    if embutido <> invalid then
        print "[RokuOpenStore] usando copia embutida"
        abrirInterpretador(embutido)
        return
    end if
    print "[RokuOpenStore] sem copia embutida, buscando no GitHub: " + url
    m.top.findNode("dStatus").text = "Buscando o codigo do app no servidor (GitHub)..."
    m.fetchApp = CreateObject("roSGNode", "FetchTask")
    m.fetchApp.url = url
    m.fetchApp.observeField("resultado", "codigoChegou")
    m.fetchApp.control = "RUN"
end sub

sub codigoChegou()
    texto = m.fetchApp.resultado
    dados = invalid
    if texto <> invalid and texto <> "" then dados = ParseJson(texto)
    if dados = invalid then
        ' Servidor fora do ar: usa a copia embutida no zip da loja.
        dados = lerJson("pkg:/data/apps/" + m.atual.slug + ".rokuapp.json")
    end if
    if dados = invalid then
        m.top.findNode("dStatus").text = "Nao consegui baixar o codigo do app nem achar a copia embutida."
        return
    end if
    abrirInterpretador(dados)
end sub

sub abrirInterpretador(dados as object)
    print "[RokuOpenStore] criando interpretador"
    m.appHost.RemoveChildrenIndex(m.appHost.GetChildCount(), 0)
    interpretador = CreateObject("roSGNode", "Interpretador")
    interpretador.observeField("sair", "appFechou")
    m.appHost.AppendChild(interpretador)
    m.appHost.visible = true
    m.detalhe.visible = false
    interpretador.appData = dados
    print "[RokuOpenStore] appData entregue ao interpretador"
    ' Watchdog: se em 8s o app nao montar nada visivel, mostra erro
    ' em vez de travar silencioso (Voltar continua funcionando).
    m.watchdog = CreateObject("roSGNode", "Timer")
    m.watchdog.duration = 8
    m.watchdog.repeat = false
    m.watchdog.observeField("fire", "abrirTimeout")
    m.top.AppendChild(m.watchdog)
    m.watchdog.control = "start"
end sub

sub abrirTimeout()
    if m.appHost.visible and m.appHost.GetChildCount() > 0 then
        filho = m.appHost.GetChild(0)
        aviso = filho.findNode("aviso")
        if aviso <> invalid and aviso.text = "" then
            print "[RokuOpenStore] watchdog: app demorou, mostrando aviso"
            aviso.text = "Se o app nao abriu, aperte Voltar e tente outro. Log: telnet <IP-da-TV> 8085"
        end if
    end if
end sub

sub appFechou()
    m.appHost.visible = false
    m.appHost.RemoveChildrenIndex(m.appHost.GetChildCount(), 0)
    m.detalhe.visible = true
    m.top.findNode("btnAbrir").setFocus(true)
end sub

function onKeyEvent(key as string, press as boolean) as boolean
    if not press then return false
    if key = "back" then
        if m.appHost.visible then
            m.appHost.visible = false
            m.appHost.RemoveChildrenIndex(m.appHost.GetChildCount(), 0)
            m.detalhe.visible = true
            m.top.findNode("btnAbrir").setFocus(true)
            return true
        end if
        if m.detalhe.visible then
            fecharDetalhe()
            return true
        end if
    end if
    if m.detalhe.visible and not m.appHost.visible then
        if key = "down" and m.top.findNode("btnAbrir").hasFocus() then
            m.top.findNode("btnVoltar").setFocus(true)
            return true
        end if
        if key = "up" and m.top.findNode("btnVoltar").hasFocus() then
            m.top.findNode("btnAbrir").setFocus(true)
            return true
        end if
    end if
    if key = "right" and m.categorias.hasFocus() then
        m.grade.setFocus(true)
        return true
    end if
    if key = "left" and m.grade.hasFocus() then
        m.categorias.setFocus(true)
        return true
    end if
    if key = "options" then
        abrirBusca()
        return true
    end if
    return false
end function
