' Roku Open Store - loja (i18n: en padrao, pt/es escolhiveis)
' Idioma persistido em roRegistrySection("RokuOpenStore") chave "idioma".
' Valores internos do catalogo (categoria/status) continuam como estao;
' so o rotulo exibido e traduzido. Campos de texto do catalogo podem ser
' string ou objeto {en,pt,es} (nome/descricao/nota/licenca/status/...).

sub init()
    m.grade = m.top.findNode("grade")
    m.categorias = m.top.findNode("categorias")
    m.status = m.top.findNode("status")
    m.detalhe = m.top.findNode("detalhe")
    m.appHost = m.top.findNode("appHost")
    m.idiomaTela = m.top.findNode("idiomaTela")
    m.idiomaLista = m.top.findNode("idiomaLista")
    m.apps = []
    m.filtrados = []
    m.atual = invalid
    m.nomesCategorias = []
    m.categoriaAtual = "Destaques"
    m.modoBusca = false
    m.termoBusca = ""
    m.fonteCatalogo = ""
    m.montandoCategorias = false
    m.idiomasSuportados = ["en", "pt", "es"]
    m.nomesIdiomas = ["English", "Português", "Español"]
    m.idioma = lerIdiomaSalvo()
    m.textos = textosLoja()
    m.config = lerJson("pkg:/data/config.json")
    if m.config = invalid then m.config = {catalogo_url: "", base_url: ""}
    m.grade.observeField("itemSelected", "abrirDetalhe")
    m.categorias.observeField("itemSelected", "mudarCategoria")
    m.categorias.observeField("itemFocused", "categoriaFocada")
    m.top.findNode("btnBusca").observeField("buttonSelected", "abrirBusca")
    m.top.findNode("btnIdioma").observeField("buttonSelected", "abrirIdioma")
    m.idiomaLista.observeField("itemSelected", "escolheuIdioma")
    m.top.findNode("btnAbrir").observeField("buttonSelected", "abrirApp")
    m.top.findNode("btnVoltar").observeField("buttonSelected", "fecharDetalhe")
    aplicarTextosFixos()
    atualizarStatus()
    carregarEmbutido()
    buscarServidor()
    m.categorias.setFocus(true)
end sub

' ---------- i18n: idioma, textos da loja, resolver ----------
function lerIdiomaSalvo() as string
    secao = CreateObject("roRegistrySection", "RokuOpenStore")
    salvo = secao.Read("idioma")
    if salvo = "pt" or salvo = "es" or salvo = "en" then return salvo
    return "en"
end function

sub salvarIdioma()
    secao = CreateObject("roRegistrySection", "RokuOpenStore")
    secao.Write("idioma", m.idioma)
    secao.Flush()
end sub

function textosLoja() as object
    return {
        en: {
            carregando: "Loading catalog..."
            buscarServidor: "Search the server"
            idioma: "Language"
            escolhaIdioma: "Choose language"
            idiomaDica: "OK selects - Back returns"
            abrir: "Open"
            voltar: "Back"
            appsEmbutido: "apps (built-in catalog) - checking server..."
            appsServidorFora: "apps (server unavailable, using built-in catalog)"
            appsServidor: "apps (server/GitHub catalog)"
            buscaTitulo: "Search the server"
            buscaMensagem: "Type the name of the app, game or developer"
            buscar: "Search"
            cancelar: "Cancel"
            buscaResultado: "Search: {termo} - {n} result(s)"
            desenvolvedor: "Developer"
            creditos: "Credits"
            versao: "Version"
            licenca: "License"
            categoria: "Category"
            statusRotulo: "Status"
            naoConvertido: "This app has not been converted to the .rokuapp.json format yet (interpreted by the store, no package needed). The original code is on GitHub under apps-codigo/ waiting for conversion."
            abrindo: "Opening {nome}..."
            buscandoCodigo: "Fetching the app code from the server (GitHub)..."
            erroBaixar: "Could not download the app code or find the built-in copy."
            watchdog: "If the app did not open, press Back and try another one. Log: telnet <TV-IP> 8085"
            statusUsar: "OK to use"
            statusCuidado: "Use with care"
            statusTerceiros: "Third-party IP"
            licencaNaoDeclarada: "Not declared"
            semDescricao: "No description."
        }
        pt: {
            carregando: "Carregando catálogo..."
            buscarServidor: "Buscar no servidor"
            idioma: "Idioma"
            escolhaIdioma: "Escolha o idioma"
            idiomaDica: "OK seleciona - Voltar retorna"
            abrir: "Abrir"
            voltar: "Voltar"
            appsEmbutido: "apps (catálogo embutido) - buscando servidor..."
            appsServidorFora: "apps (servidor indisponível, usando embutido)"
            appsServidor: "apps (catálogo do servidor/GitHub)"
            buscaTitulo: "Buscar no servidor"
            buscaMensagem: "Digite o nome do app, jogo ou desenvolvedor"
            buscar: "Buscar"
            cancelar: "Cancelar"
            buscaResultado: "Busca: {termo} - {n} resultado(s)"
            desenvolvedor: "Desenvolvedor"
            creditos: "Créditos"
            versao: "Versão"
            licenca: "Licença"
            categoria: "Categoria"
            statusRotulo: "Status"
            naoConvertido: "Este app ainda nao foi convertido para o formato .rokuapp.json (interpretado pela loja, sem package). O codigo original esta no GitHub em apps-codigo/ aguardando conversao."
            abrindo: "Abrindo {nome}..."
            buscandoCodigo: "Buscando o codigo do app no servidor (GitHub)..."
            erroBaixar: "Nao consegui baixar o codigo do app nem achar a copia embutida."
            watchdog: "Se o app nao abriu, aperte Voltar e tente outro. Log: telnet <IP-da-TV> 8085"
            statusUsar: "Pode usar"
            statusCuidado: "Usar com cuidado"
            statusTerceiros: "IP de terceiros"
            licencaNaoDeclarada: "Não declarada"
            semDescricao: "Sem descrição."
        }
        es: {
            carregando: "Cargando catálogo..."
            buscarServidor: "Buscar en el servidor"
            idioma: "Idioma"
            escolhaIdioma: "Elige el idioma"
            idiomaDica: "OK selecciona - Atrás vuelve"
            abrir: "Abrir"
            voltar: "Atrás"
            appsEmbutido: "apps (catálogo integrado) - buscando servidor..."
            appsServidorFora: "apps (servidor no disponible, usando el integrado)"
            appsServidor: "apps (catálogo del servidor/GitHub)"
            buscaTitulo: "Buscar en el servidor"
            buscaMensagem: "Escribe el nombre de la app, juego o desarrollador"
            buscar: "Buscar"
            cancelar: "Cancelar"
            buscaResultado: "Búsqueda: {termo} - {n} resultado(s)"
            desenvolvedor: "Desarrollador"
            creditos: "Créditos"
            versao: "Versión"
            licenca: "Licencia"
            categoria: "Categoría"
            statusRotulo: "Estado"
            naoConvertido: "Esta app aún no fue convertida al formato .rokuapp.json (interpretado por la tienda, sin package). El código original está en GitHub en apps-codigo/ esperando conversión."
            abrindo: "Abriendo {nome}..."
            buscandoCodigo: "Buscando el código de la app en el servidor (GitHub)..."
            erroBaixar: "No pude descargar el código de la app ni encontrar la copia integrada."
            watchdog: "Si la app no abrió, pulsa Atrás y prueba otra. Log: telnet <IP-de-la-TV> 8085"
            statusUsar: "Se puede usar"
            statusCuidado: "Usar con cuidado"
            statusTerceiros: "IP de terceros"
            licencaNaoDeclarada: "No declarada"
            semDescricao: "Sin descripción."
        }
    }
end function

function t(chave as string) as string
    tabela = m.textos[m.idioma]
    if tabela <> invalid and tabela[chave] <> invalid then return tabela[chave]
    if m.textos.en[chave] <> invalid then return m.textos.en[chave]
    return chave
end function

' Resolve campo de texto do catalogo: string, ou {en,pt,es}.
' Fallback: idioma escolhido -> en -> pt -> es -> "".
function textoI18n(v as dynamic) as string
    if v = invalid then return ""
    if Type(v) = "roAssociativeArray" then
        for each lang in [m.idioma, "en", "pt", "es"]
            candidato = v[lang]
            if candidato <> invalid and Type(candidato) <> "roAssociativeArray" and Type(candidato) <> "roArray" then
                texto = textoSimples(candidato)
                if texto <> "" then return texto
            end if
        end for
        return ""
    end if
    if Type(v) = "roArray" then return ""
    return textoSimples(v)
end function

function textoSimples(v as dynamic) as string
    if v = invalid then return ""
    tipoValor = Type(v)
    if tipoValor = "String" or tipoValor = "roString" then return v
    if tipoValor = "Boolean" or tipoValor = "roBoolean" then
        if v then return "true"
        return "false"
    end if
    return Str(v).Trim()
end function

' Todos os valores de um campo (string ou {en,pt,es}) para a busca,
' assim a busca acha o app em qualquer idioma sem concatenar objeto.
function textoBusca(v as dynamic) as string
    if v = invalid then return ""
    if Type(v) = "roAssociativeArray" then
        partes = ""
        for each lang in ["en", "pt", "es"]
            if v[lang] <> invalid then partes = partes + " " + textoSimples(v[lang])
        end for
        ' Chaves extras fora de en/pt/es tambem entram na busca.
        for each chave in v
            if chave <> "en" and chave <> "pt" and chave <> "es" then
                if Type(v[chave]) <> "roAssociativeArray" and Type(v[chave]) <> "roArray" then partes = partes + " " + textoSimples(v[chave])
            end if
        end for
        return partes
    end if
    if Type(v) = "roArray" then return ""
    return textoSimples(v)
end function

' Rotulo exibido da categoria; a chave interna (filtrar) nao muda.
function traduzirCategoria(nomeInterno as string) as string
    mapa = {}
    if m.idioma = "pt" then return nomeInterno
    if m.idioma = "es" then
        mapa["Destaques"] = "Destacados"
        mapa["Todos"] = "Todos"
        mapa["Jogos"] = "Juegos"
        mapa["Música"] = "Música"
        mapa["Notícias"] = "Noticias"
        mapa["Rádio"] = "Radio"
        mapa["Filmes"] = "Películas"
        mapa["Terceiros"] = "Terceros"
        mapa["Utilidades"] = "Utilidades"
        mapa["Fotos"] = "Fotos"
        mapa["Streaming"] = "Streaming"
        mapa["TV"] = "TV"
        mapa["IPTV"] = "IPTV"
        mapa["Podcast"] = "Podcast"
        mapa["Screensaver"] = "Protector de pantalla"
    else
        mapa["Destaques"] = "Featured"
        mapa["Todos"] = "All"
        mapa["Jogos"] = "Games"
        mapa["Música"] = "Music"
        mapa["Notícias"] = "News"
        mapa["Rádio"] = "Radio"
        mapa["Filmes"] = "Movies"
        mapa["Terceiros"] = "Third-party"
        mapa["Utilidades"] = "Utilities"
        mapa["Fotos"] = "Photos"
        mapa["Streaming"] = "Streaming"
        mapa["TV"] = "TV"
        mapa["IPTV"] = "IPTV"
        mapa["Podcast"] = "Podcast"
        mapa["Screensaver"] = "Screensaver"
    end if
    if mapa[nomeInterno] <> invalid then return mapa[nomeInterno]
    return nomeInterno
end function

' Chave interna da categoria: sempre o valor PT (string ou objeto),
' para filtrar() nao depender do idioma escolhido.
function categoriaInterna(app as object) as string
    v = app.categoria
    if v = invalid then return ""
    if Type(v) = "roAssociativeArray" then
        for each lang in ["pt", "en", "es"]
            if v[lang] <> invalid and textoSimples(v[lang]) <> "" then return textoSimples(v[lang])
        end for
        return ""
    end if
    return textoSimples(v)
end function

function traduzirStatus(v as dynamic) as string
    resolvido = textoI18n(v)
    if resolvido = "usar" then return t("statusUsar")
    if resolvido = "cuidado" then return t("statusCuidado")
    if resolvido = "terceiros" then return t("statusTerceiros")
    return resolvido
end function

function traduzirLicenca(v as dynamic) as string
    resolvido = textoI18n(v)
    if resolvido = "Não declarada" or resolvido = "Nao declarada" then return t("licencaNaoDeclarada")
    return resolvido
end function

function traduzirDescricao(v as dynamic) as string
    resolvido = textoI18n(v)
    if resolvido = "Sem descrição." or resolvido = "Sem descricao." then return t("semDescricao")
    return resolvido
end function

function nomeIdiomaAtual() as string
    for i = 0 to m.idiomasSuportados.Count() - 1
        if m.idiomasSuportados[i] = m.idioma then return m.nomesIdiomas[i]
    end for
    return "English"
end function

sub aplicarTextosFixos()
    m.top.findNode("btnBusca").text = t("buscarServidor")
    m.top.findNode("btnIdioma").text = t("idioma") + ": " + nomeIdiomaAtual()
    m.top.findNode("btnAbrir").text = t("abrir")
    m.top.findNode("btnVoltar").text = t("voltar")
    m.top.findNode("idiomaTitulo").text = t("escolhaIdioma")
    m.top.findNode("idiomaDica").text = t("idiomaDica")
end sub

sub atualizarStatus()
    if m.modoBusca then
        m.status.text = t("buscaResultado").Replace("{termo}", m.termoBusca).Replace("{n}", Str(m.filtrados.Count()).Trim())
    else if m.fonteCatalogo = "embutido" then
        m.status.text = Str(m.apps.Count()).Trim() + " " + t("appsEmbutido")
    else if m.fonteCatalogo = "indisponivel" then
        m.status.text = Str(m.apps.Count()).Trim() + " " + t("appsServidorFora")
    else if m.fonteCatalogo = "servidor" then
        m.status.text = Str(m.apps.Count()).Trim() + " " + t("appsServidor")
    else
        m.status.text = t("carregando")
    end if
end sub

' ---------- tela de idioma ----------
sub abrirIdioma()
    raiz = CreateObject("roSGNode", "ContentNode")
    for i = 0 to m.nomesIdiomas.Count() - 1
        item = raiz.CreateChild("ContentNode")
        rotulo = m.nomesIdiomas[i]
        if m.idiomasSuportados[i] = m.idioma then rotulo = "> " + rotulo
        item.title = rotulo
    end for
    m.idiomaLista.content = raiz
    m.idiomaTela.visible = true
    for i = 0 to m.idiomasSuportados.Count() - 1
        if m.idiomasSuportados[i] = m.idioma then m.idiomaLista.jumpToItem = i
    end for
    m.idiomaLista.setFocus(true)
end sub

sub fecharIdioma()
    m.idiomaTela.visible = false
    m.top.findNode("btnIdioma").setFocus(true)
end sub

sub escolheuIdioma()
    idx = m.idiomaLista.itemSelected
    if idx < 0 or idx >= m.idiomasSuportados.Count() then return
    m.idioma = m.idiomasSuportados[idx]
    salvarIdioma()
    aplicarIdioma()
    fecharIdioma()
end sub

' Trocar idioma re-renderiza categorias, grade e detalhe na hora.
sub aplicarIdioma()
    aplicarTextosFixos()
    montarCategorias()
    if m.modoBusca then
        preencherGrade()
    else
        filtrar(m.categoriaAtual)
    end if
    atualizarStatus()
    if m.detalhe.visible and m.atual <> invalid then
        preencherDetalhe()
        m.top.findNode("dStatus").text = ""
    end if
end sub

function valorTexto(v as dynamic) as string
    if v = invalid then return ""
    return textoSimples(v)
end function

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
function catalogoValido(dados as dynamic) as boolean
    if not ehObjeto(dados) then return false
    if not ehLista(dados.apps) then return false
    if dados.apps.Count() = 0 or dados.apps.Count() > 500 then return false
    for each app in dados.apps
        if not ehObjeto(app) then return false
        if not ehTexto(app.slug) or app.slug = "" then return false
    end for
    return true
end function
function slugSeguro(slug as dynamic) as string
    if not ehTexto(slug) then return ""
    for i = 1 to Len(slug)
        c = Mid(slug, i, 1)
        if Instr(1, "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789._-", c) = 0 then return ""
    end for
    if Instr(1, slug, "..") > 0 then return ""
    return slug
end function


function lerJson(caminho as string) as object
    print "[RokuOpenStore] lendo json: " + caminho
    texto = ReadAsciiFile(caminho)
    if texto = "" then return invalid
    return parseJsonSeguro(texto)
end function

sub carregarEmbutido()
    dados = lerJson("pkg:/data/catalogo.json")
    if catalogoValido(dados) then
        m.apps = dados.apps
        m.categoriaAtual = "Destaques"
        m.modoBusca = false
        montarCategorias()
        filtrar(m.categoriaAtual)
        m.fonteCatalogo = "embutido"
        atualizarStatus()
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
        m.fonteCatalogo = "indisponivel"
        atualizarStatus()
        return
    end if
    dados = parseJsonSeguro(texto)
    if catalogoValido(dados) then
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
        m.categoriaAtual = "Destaques"
        m.modoBusca = false
        montarCategorias()
        filtrar(m.categoriaAtual)
        m.fonteCatalogo = "servidor"
        atualizarStatus()
    end if
end sub

sub montarCategorias()
    nomes = ["Destaques", "Todos"]
    vistos = {}
    for each app in m.apps
        categoriaApp = categoriaInterna(app)
        if categoriaApp <> "" and vistos[categoriaApp] = invalid then
            vistos[categoriaApp] = true
            nomes.Push(categoriaApp)
        end if
    end for
    raiz = CreateObject("roSGNode", "ContentNode")
    for each nome in nomes
        item = raiz.CreateChild("ContentNode")
        item.title = traduzirCategoria(nome)
    end for
    ' Guard: trocar o content dispara itemFocused; sem isto, re-renderizar
    ' as categorias (ex.: troca de idioma) resetaria a secao/busca atual.
    m.montandoCategorias = true
    m.categorias.content = raiz
    m.nomesCategorias = nomes
    for i = 0 to nomes.Count() - 1
        if nomes[i] = m.categoriaAtual then m.categorias.jumpToItem = i
    end for
    m.montandoCategorias = false
end sub

sub categoriaFocada()
    ' Troca de secao automatica ao descer/subir no menu, sem OK.
    if m.montandoCategorias then return
    idx = m.categorias.itemFocused
    if idx >= 0 and m.nomesCategorias <> invalid and idx < m.nomesCategorias.Count() then
        m.categoriaAtual = m.nomesCategorias[idx]
        m.modoBusca = false
        filtrar(m.categoriaAtual)
        atualizarStatus()
    end if
end sub

sub mudarCategoria()
    idx = m.categorias.itemSelected
    if idx >= 0 and idx < m.nomesCategorias.Count() then
        m.categoriaAtual = m.nomesCategorias[idx]
        m.modoBusca = false
        filtrar(m.categoriaAtual)
        atualizarStatus()
    end if
end sub

sub filtrar(categoria as string)
    m.filtrados = []
    for each app in m.apps
        mostrar = false
        if categoria = "Todos" then mostrar = true
        if categoria = "Destaques" and app.destaque = true then mostrar = true
        if categoriaInterna(app) = categoria then mostrar = true
        if mostrar then m.filtrados.Push(app)
    end for
    if m.filtrados.Count() = 0 then m.filtrados = m.apps
    preencherGrade()
end sub

sub preencherGrade()
    raiz = CreateObject("roSGNode", "ContentNode")
    for each app in m.filtrados
        item = raiz.CreateChild("ContentNode")
        item.title = textoI18n(app.nome)
        item.description = textoI18n(app.desenvolvedor)
        if app.poster <> invalid then item.hdPosterUrl = resolver(textoSimples(app.poster))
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
    m.dialogo.title = t("buscaTitulo")
    m.dialogo.message = [t("buscaMensagem")]
    m.dialogo.buttons = [t("buscar"), t("cancelar")]
    m.dialogo.observeField("buttonSelected", "fezBusca")
    m.top.dialog = m.dialogo
end sub

sub fezBusca()
    if m.dialogo.buttonSelected = 0 then
        termoDigitado = m.dialogo.text
        if termoDigitado = invalid then termoDigitado = ""
        termo = LCase(termoDigitado)
        m.filtrados = []
        for each app in m.apps
            ' Busca em todos os idiomas dos campos (objeto {en,pt,es}
            ' entra com os 3 valores) + rotulos de categoria traduzidos.
            texto = textoBusca(app.nome) + " " + textoBusca(app.desenvolvedor) + " " + textoBusca(app.categoria) + " " + textoBusca(app.descricao) + " " + textoBusca(app.creditos) + " " + textoBusca(app.nota)
            categoriaApp = categoriaInterna(app)
            texto = texto + " " + categoriaApp
            idiomaGuardado = m.idioma
            for each lang in ["en", "pt", "es"]
                m.idioma = lang
                texto = texto + " " + traduzirCategoria(categoriaApp)
            end for
            m.idioma = idiomaGuardado
            if Instr(1, LCase(texto), termo) > 0 then m.filtrados.Push(app)
        end for
        m.modoBusca = true
        m.termoBusca = termo
        preencherGrade()
        atualizarStatus()
    end if
    m.top.dialog = invalid
    m.grade.setFocus(true)
end sub

sub abrirDetalhe()
    idx = m.grade.itemSelected
    if idx < 0 or idx >= m.filtrados.Count() then return
    m.atual = m.filtrados[idx]
    preencherDetalhe()
    m.top.findNode("dStatus").text = ""
    m.detalhe.visible = true
    m.top.findNode("btnAbrir").setFocus(true)
end sub

sub preencherDetalhe()
    m.top.findNode("dNome").text = textoI18n(m.atual.nome)
    prints = m.atual.prints
    if prints <> invalid and prints.Count() > 0 then m.top.findNode("dPrint0").uri = resolver(textoSimples(prints[0]))
    if prints <> invalid and prints.Count() > 1 then m.top.findNode("dPrint1").uri = resolver(textoSimples(prints[1]))
    m.top.findNode("dDesc").text = traduzirDescricao(m.atual.descricao)
    meta = t("desenvolvedor") + ": " + textoI18n(m.atual.desenvolvedor) + Chr(10)
    meta = meta + t("creditos") + ": " + textoI18n(m.atual.creditos) + Chr(10)
    meta = meta + t("versao") + ": " + textoI18n(m.atual.versao) + "   " + t("licenca") + ": " + traduzirLicenca(m.atual.licenca) + Chr(10)
    meta = meta + t("categoria") + ": " + traduzirCategoria(categoriaInterna(m.atual)) + "   " + t("statusRotulo") + ": " + traduzirStatus(m.atual.status)
    nota = textoI18n(m.atual.nota)
    if nota <> "" then meta = meta + Chr(10) + nota
    m.top.findNode("dMeta").text = meta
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
        m.top.findNode("dStatus").text = t("naoConvertido")
        return
    end if
    url = ""
    if m.atual.codigo_url <> invalid then url = m.atual.codigo_url
    if url = "" and m.config.base_url <> invalid then url = m.config.base_url + "apps-codigo/" + m.atual.slug + ".rokuapp.json"
    m.top.findNode("dStatus").text = t("abrindo").Replace("{nome}", textoI18n(m.atual.nome))
    slugAtual = slugSeguro(m.atual.slug)
    if slugAtual = "" then
        m.top.findNode("dStatus").text = t("erroBaixar")
        return
    end if
    embutido = lerJson("pkg:/data/apps/" + slugAtual + ".rokuapp.json")
    if embutido <> invalid then
        print "[RokuOpenStore] usando copia embutida"
        abrirInterpretador(embutido)
        return
    end if
    print "[RokuOpenStore] sem copia embutida, buscando no GitHub: " + url
    m.top.findNode("dStatus").text = t("buscandoCodigo")
    m.fetchApp = CreateObject("roSGNode", "FetchTask")
    m.fetchApp.url = url
    m.fetchApp.observeField("resultado", "codigoChegou")
    m.fetchApp.control = "RUN"
end sub

sub codigoChegou()
    texto = m.fetchApp.resultado
    dados = invalid
    if texto <> invalid and texto <> "" then dados = parseJsonSeguro(texto)
    if dados = invalid then
        ' Servidor fora do ar: usa a copia embutida no zip da loja.
        dados = lerJson("pkg:/data/apps/" + slugSeguro(m.atual.slug) + ".rokuapp.json")
    end if
    if dados = invalid then
        m.top.findNode("dStatus").text = t("erroBaixar")
        return
    end if
    abrirInterpretador(dados)
end sub

sub abrirInterpretador(dados as object)
    print "[RokuOpenStore] criando interpretador"
    if not ehObjeto(dados) or not ehLista(dados.telas) or dados.telas.Count() = 0 then
        m.top.findNode("dStatus").text = t("erroBaixar")
        return
    end if
    try
        abrirInterpretadorInterno(dados)
    catch erro
        print "[RokuOpenStore] ERRO abrindo app: " + erro.message
        m.appHost.visible = false
        m.detalhe.visible = true
        m.top.findNode("dStatus").text = t("erroBaixar")
        m.top.findNode("btnAbrir").setFocus(true)
    end try
end sub

sub abrirInterpretadorInterno(dados as object)
    m.appHost.RemoveChildrenIndex(m.appHost.GetChildCount(), 0)
    interpretador = CreateObject("roSGNode", "Interpretador")
    if interpretador = invalid then
        m.top.findNode("dStatus").text = t("erroBaixar")
        return
    end if
    interpretador.observeField("sair", "appFechou")
    m.appHost.AppendChild(interpretador)
    m.appHost.visible = true
    m.detalhe.visible = false
    ' Idioma ANTES do appData: appData dispara iniciar() no interpretador.
    interpretador.idioma = m.idioma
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
            aviso.text = t("watchdog")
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
    if m.idiomaTela.visible then
        if key = "back" then
            fecharIdioma()
            return true
        end if
        ' Lista cuida de cima/baixo/OK; o resto nao vaza para a loja.
        if key = "options" or key = "left" or key = "right" then return true
        return false
    end if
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
    ' Botoes do topo (Idioma/Busca): cima a partir do menu/grade,
    ' esquerda/direita entre eles, baixo volta para o menu.
    if not m.detalhe.visible and not m.appHost.visible then
        if key = "up" and m.categorias.hasFocus() and m.categorias.itemFocused <= 0 then
            m.top.findNode("btnIdioma").setFocus(true)
            return true
        end if
        if key = "up" and m.grade.hasFocus() and m.grade.itemFocused < 5 then
            m.top.findNode("btnBusca").setFocus(true)
            return true
        end if
        if key = "right" and m.top.findNode("btnIdioma").hasFocus() then
            m.top.findNode("btnBusca").setFocus(true)
            return true
        end if
        if key = "left" and m.top.findNode("btnBusca").hasFocus() then
            m.top.findNode("btnIdioma").setFocus(true)
            return true
        end if
        if key = "down" and (m.top.findNode("btnIdioma").hasFocus() or m.top.findNode("btnBusca").hasFocus()) then
            m.categorias.setFocus(true)
            return true
        end if
    end if
    if key = "right" and m.categorias.hasFocus() then
        m.grade.setFocus(true)
        return true
    end if
    if key = "left" and m.grade.hasFocus() then
        ' So volta ao menu na primeira coluna; nas outras a grade anda.
        if m.grade.itemFocused mod 5 = 0 then
            m.categorias.setFocus(true)
            return true
        end if
        return false
    end if
    if key = "options" and not m.appHost.visible then
        abrirBusca()
        return true
    end if
    if key = "info" and not m.appHost.visible and not m.detalhe.visible then
        abrirIdioma()
        return true
    end if
    return false
end function
