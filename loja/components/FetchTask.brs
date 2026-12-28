sub init()
    m.top.functionName = "buscar"
end sub
sub buscar()
    http = CreateObject("roUrlTransfer")
    http.SetUrl(m.top.url)
    http.SetCertificatesFile("common:/certs/ca-bundle.crt")
    http.InitClientCertificates()
    http.AddHeader("User-Agent", "RokuOpenStore/1.0")
    resposta = http.GetToString()
    if resposta = invalid then resposta = ""
    m.top.resultado = resposta
end sub
