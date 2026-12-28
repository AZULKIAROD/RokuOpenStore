sub init()
    m.top.functionName = "buscar"
end sub
sub buscar()
    ' Timeout curto: nunca travar a loja esperando rede.
    http = CreateObject("roUrlTransfer")
    http.SetUrl(m.top.url)
    http.SetCertificatesFile("common:/certs/ca-bundle.crt")
    http.InitClientCertificates()
    http.AddHeader("User-Agent", "RokuOpenStore/1.0")
    porta = CreateObject("roMessagePort")
    http.SetPort(porta)
    resposta = ""
    if http.AsyncGetToString() then
        msg = wait(4000, porta)
        if msg <> invalid and type(msg) = "roUrlEvent" and msg.GetResponseCode() = 200 then
            resposta = msg.GetString()
        end if
    end if
    if resposta = invalid then resposta = ""
    m.top.resultado = resposta
end sub
