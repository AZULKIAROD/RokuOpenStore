sub init()
    m.top.functionName = "buscar"
end sub

' Rede endurecida (revisao Claude): HTTPS com certificados do sistema,
' timeout curto, status HTTP exposto e limite de tamanho da resposta.
' HTTP puro so para servidor local/LAN (Emby/Jellyfin na rede de casa),
' nunca para a internet.
sub buscar()
    m.top.status = 0
    m.top.erro = ""
    url = m.top.url
    if url = invalid or url = "" then
        m.top.erro = "url vazia"
        m.top.resultado = ""
        return
    end if
    urlLimpa = url.Trim()
    ehHttps = LCase(Left(urlLimpa, 8)) = "https://"
    ehHttp = LCase(Left(urlLimpa, 7)) = "http://"
    if not ehHttps and not ehHttp then
        m.top.erro = "esquema nao permitido"
        print "[RokuOpenStore] ERRO fetch esquema: " + urlLimpa
        m.top.resultado = ""
        return
    end if
    if ehHttp and not ehEnderecoLocal(urlLimpa) then
        m.top.erro = "http externo bloqueado, use https"
        print "[RokuOpenStore] ERRO fetch http externo bloqueado: " + urlLimpa
        m.top.resultado = ""
        return
    end if
    http = CreateObject("roUrlTransfer")
    if http = invalid then
        m.top.erro = "roUrlTransfer invalido"
        m.top.resultado = ""
        return
    end if
    http.SetUrl(urlLimpa)
    if ehHttps then
        http.SetCertificatesFile("common:/certs/ca-bundle.crt")
        http.InitClientCertificates()
    end if
    http.AddHeader("User-Agent", "RokuOpenStore/1.0")
    http.AddHeader("Accept", "application/json, text/plain, */*")
    porta = CreateObject("roMessagePort")
    http.SetPort(porta)
    resposta = ""
    try
        if http.AsyncGetToString() then
            msg = wait(6000, porta)
            if msg = invalid then
                m.top.erro = "timeout"
                print "[RokuOpenStore] ERRO fetch timeout: " + urlLimpa
            else if type(msg) = "roUrlEvent" then
                codigo = msg.GetResponseCode()
                m.top.status = codigo
                if codigo >= 200 and codigo < 300 then
                    resposta = msg.GetString()
                    if resposta <> invalid and Len(resposta) > 4194304 then
                        print "[RokuOpenStore] ERRO fetch resposta grande demais"
                        m.top.erro = "resposta grande demais"
                        resposta = ""
                    end if
                else
                    m.top.erro = "http " + Str(codigo).Trim()
                    print "[RokuOpenStore] ERRO fetch status " + Str(codigo).Trim() + ": " + urlLimpa
                end if
            end if
        else
            m.top.erro = "nao iniciou"
        end if
    catch erro
        m.top.erro = erro.message
        print "[RokuOpenStore] ERRO fetch: " + erro.message
        resposta = ""
    end try
    if resposta = invalid then resposta = ""
    m.top.resultado = resposta
end sub

function ehEnderecoLocal(url as string) as boolean
    resto = Mid(url, 8)
    barra = Instr(1, resto, "/")
    hostPorta = resto
    if barra > 0 then hostPorta = Left(resto, barra - 1)
    doisPontos = Instr(1, hostPorta, ":")
    host = hostPorta
    if doisPontos > 0 then host = Left(hostPorta, doisPontos - 1)
    host = LCase(host)
    if host = "localhost" then return true
    if Left(host, 8) = "192.168." then return true
    if Left(host, 3) = "10." then return true
    if Left(host, 7) = "127.0.0" then return true
    if Left(host, 4) = "172." then
        partes = host.Split(".")
        if partes.Count() >= 2 then
            segundo = Val(partes[1])
            if segundo >= 16 and segundo <= 31 then return true
        end if
    end if
    if Right(host, 6) = ".local" then return true
    return false
end function
