sub mostrar()
    item = m.top.itemContent
    m.top.findNode("poster").uri = item.hdPosterUrl
    m.top.findNode("nome").text = item.title
    m.top.findNode("dev").text = item.description
end sub
